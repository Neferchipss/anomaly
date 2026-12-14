class_name FilmPlayer
extends CanvasLayer
## Plays a `FilmScript` full screen: 3D shots in 2.39:1 with black bars, subtitles in the lower bar.
##
##   var player: FilmPlayer = preload("res://ui/film/film_player.tscn").instantiate()
##   player.finished.connect(start_the_game)
##   add_child(player)
##   player.play(film)  # a FilmScript resource
##
## Every shot is loaded and drawn once behind black before the film starts. From then on one clock, the music's
## playback position, drives cuts, shot animations, fades, voice and subtitles. Holding a key skips.
## Runs while the tree is paused.

## Once, when the film ran out or was skipped. The owner frees the player.
signal finished
signal shot_started(index: int)
## Just before `finished` when the film ran out with `keep_last_camera` on: the last camera's place, and the
## vertical fov a full-screen game camera needs to show the same picture between the bars.
signal handover(camera_transform: Transform3D, full_screen_fov: float)

const ASPECT := 2.39
const SKIP_HOLD_S := 0.6
const MAX_STEP_S := 0.1
## A music position that stops moving for this long (ended, looped, no device) no longer holds the film.
const STALL_S := 1.0
const ANIMATION := &"shot"
const COMPOSITOR := preload("res://shaders/comic/comic_compositor.tres")

@export var film: FilmScript
@export var autoplay: bool = false
## Off: only `advance()` moves the clock (tests, proofs).
@export var auto_advance: bool = true
## On: when the film runs out, the last shot stays live (and the music plays on) until the player is freed.
@export var keep_last_camera: bool = false

## Player settings; subtitles follow `story_captions`. Tests may set their own before adding.
var settings: Settings
## Returns the music's position in seconds, or a negative number when there is no music to follow.
var clock_source: Callable = _music_position
var time: float = 0.0
var index: int = -1
var playing: bool = false
## On: once every shot is loaded the film waits, black, until this goes off (a level loading behind it).
var hold_start: bool = false
## One entry per missing shot or sound.
var warnings: PackedStringArray = PackedStringArray()

## One per shot; null when it could not be loaded. Only the one on screen is in the tree.
var _shots: Array[Node] = []
## The next shot to load, or -1 once the film runs.
var _preparing: int = -1
var _warm: Node
var _waiting: bool = false
var _on_screen: Node
var _anim: AnimationPlayer
var _anim_at: float = 0.0
var _anim_start: float = 0.0
var _music: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _pending: Array[FilmLine] = []
var _held: Dictionary = {}
var _hold_time: float = 0.0
var _stale: float = 0.0

@onready var _viewport: SubViewport = %Viewport
@onready var _screen: ColorRect = %Screen
@onready var _picture: TextureRect = %Picture
@onready var _fade: ColorRect = %Fade
@onready var _subtitle: Label = %Subtitle
@onready var _ring: ComicSkipRing = %SkipRing


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if settings == null:
		settings = Settings.shared()
	_screen.visible = false
	_ring.progress = 0.0
	_picture.texture = _viewport.get_texture()
	get_viewport().size_changed.connect(_fit)
	_fit()
	if autoplay and film != null:
		play(film)


func play(script: FilmScript) -> void:
	assert(is_node_ready(), "add the FilmPlayer to the tree before play()")
	AudioBuses.ensure_loaded()
	_reset()
	film = script
	playing = true
	_screen.visible = true
	_picture.visible = false
	var main: Viewport = get_viewport()
	_viewport.msaa_3d = main.msaa_3d
	_viewport.screen_space_aa = main.screen_space_aa
	_viewport.scaling_3d_scale = main.scaling_3d_scale
	_shots.resize(film.shots.size())
	_preparing = 0


func is_preparing() -> bool:
	return _preparing >= 0


## The shots are loaded and `hold_start` keeps the film from starting.
func is_waiting() -> bool:
	return _waiting


## 0 to 1: how many of the shots are loaded.
func prepared_share() -> float:
	if film == null or film.shots.is_empty() or not is_preparing():
		return 1.0
	return float(_preparing) / film.shots.size()


## Ends the film now. `finished` comes out once, however often this is called.
func skip() -> void:
	if playing:
		_finish(false)


## Moves the film on. `delta` counts only while the music gives no new position.
func advance(delta: float) -> void:
	if not playing or is_preparing() or _waiting:
		return
	var at: float = float(clock_source.call())
	if at > time:
		time = at
		_stale = 0.0
	elif at < 0.0:
		time += delta
	else:
		_stale += delta
		if _stale > STALL_S:
			time += delta
	var total: float = film.total_duration()
	# The tolerance keeps summed frame times from landing a hair short of the end.
	var over: bool = time >= total - 0.0001
	if over:
		time = total
	_update()
	if over:
		_finish(true)


func hold_progress() -> float:
	return clampf(_hold_time / SKIP_HOLD_S, 0.0, 1.0)


func fade_amount() -> float:
	return _fade.color.a


func fade_color() -> Color:
	return _fade.color


func subtitle_text() -> String:
	return _subtitle.text if _subtitle.visible else ""


func subtitle_font_size() -> int:
	return _subtitle.label_settings.font_size


func picture_rect() -> Rect2:
	return Rect2(_picture.position, _picture.size)


func subtitle_rect() -> Rect2:
	return Rect2(_subtitle.position, _subtitle.size)


func music_player() -> AudioStreamPlayer:
	return _music


func sfx_player() -> AudioStreamPlayer:
	return _sfx


func voice_players() -> Array[AudioStreamPlayer]:
	return _voices


## The root of the shot on screen.
func shot_node() -> Node:
	return _on_screen


func last_camera() -> Camera3D:
	return _camera_of(_on_screen) if _on_screen != null else null


## Places the picture, the bars and the subtitle for a screen of `view` pixels.
func layout(view: Vector2) -> void:
	var height: float = minf(view.y, roundf(view.x / ASPECT))
	_picture.position = Vector2(0.0, floorf((view.y - height) * 0.5))
	_picture.size = Vector2(view.x, height)
	_fade.position = _picture.position
	_fade.size = _picture.size
	var text_px: int = maxi(24, roundi(view.y * 0.039))
	_subtitle.label_settings.font_size = text_px
	_subtitle.label_settings.outline_size = maxi(4, roundi(text_px * 0.2))
	# The lower bar; over the picture's foot when the screen is so wide that the bar is too thin.
	var bar: float = maxf(view.y - _picture.position.y - height, text_px * 3.0)
	_subtitle.position = Vector2(view.x * 0.08, view.y - bar)
	_subtitle.size = Vector2(view.x * 0.84, bar)
	_viewport.size = Vector2i(_picture.size.max(Vector2(8, 8)))


func _fit() -> void:
	layout(get_viewport().get_visible_rect().size)


func _process(delta: float) -> void:
	if not playing:
		return
	if is_preparing():
		_prepare_step()
		return
	if _waiting:
		if not hold_start:
			_waiting = false
			_begin()
		return
	var step: float = minf(delta, MAX_STEP_S)
	_update_hold(step)
	if playing and auto_advance:
		advance(step)


## One shot a frame: load it, draw it once so its shaders are warm, take it out again.
func _prepare_step() -> void:
	if _warm != null:
		_viewport.remove_child(_warm)
		_warm = null
	if _preparing >= film.shots.size():
		_preparing = -1
		if hold_start:
			_waiting = true
		else:
			_begin()
		return
	var shot: Node = _load_shot(film.shots[_preparing].scene_path)
	_shots[_preparing] = shot
	_preparing += 1
	if shot != null:
		_warm = shot
		_viewport.add_child(shot)
		_camera_of(shot).make_current()
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _load_shot(path: String) -> Node:
	var packed: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
	if packed == null:
		_warn(path, "cannot load shot")
		return null
	var shot: Node = packed.instantiate()
	var camera: Camera3D = _camera_of(shot)
	if camera == null:
		_warn(path, "no Camera3D in shot")
		shot.free()
		return null
	var worlds: Array[Node] = shot.find_children("*", "WorldEnvironment", true, false)
	if camera.compositor == null and not worlds.any(
			func(w: Node) -> bool: return (w as WorldEnvironment).compositor != null):
		camera.compositor = COMPOSITOR
	return shot


func _begin() -> void:
	_picture.visible = true
	_pending = film.lines.duplicate()
	var stream: AudioStream = _load_sound(film.music_path)
	if stream != null:
		_music = _sound_player(stream, AudioBuses.resolve_bus_name(AudioBuses.BUS_MUSIC))
		_music.play()
	var effects: AudioStream = _load_sound(film.sfx_path)
	if effects != null:
		_sfx = _sound_player(effects, AudioBuses.resolve_bus_name(AudioBuses.BUS_SFX))
		_sfx.play()
	_update()
	if film.shots.is_empty():
		_finish(true)


## Everything on screen and in the speakers, from `time`.
func _update() -> void:
	var current: int = -1
	for i: int in film.shots.size():
		if film.shots[i].start <= time + 0.0001:
			current = i
	if current != index and current >= 0:
		_show_shot(current)
	if _anim != null:
		var target: float = maxf(0.0, time - _anim_start)
		if _anim.is_playing():
			_anim.advance(target - _anim_at)
		_anim_at = target
	_update_fade()
	_start_voices()
	_update_subtitle()


func _show_shot(to: int) -> void:
	index = to
	var shot: Node = _shots[to]
	# A missing shot leaves the picture before it up; the music does not wait.
	if shot != null:
		if _on_screen != null:
			_viewport.remove_child(_on_screen)
		_on_screen = shot
		_viewport.add_child(shot)
		_camera_of(shot).make_current()
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_anim = _animation_of(shot)
		_anim_start = film.shots[to].start
		_anim_at = 0.0
		if _anim == null:
			_warn(film.shots[to].scene_path, "no animation 'shot' in shot")
		else:
			_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			_anim.stop()
			_anim.play(ANIMATION)
			_anim.advance(0.0)
	shot_started.emit(to)


func _update_fade() -> void:
	var amount: float = 0.0
	var white: bool = false
	for shot: FilmShot in film.shots:
		if shot.cut == FilmShot.Cut.HARD:
			continue
		var here: float = 1.0 - absf(time - shot.start) / maxf(shot.fade_s * 0.5, 0.001)
		if here > amount:
			amount = here
			white = shot.cut == FilmShot.Cut.FADE_WHITE
	if film.end_cut != FilmShot.Cut.HARD:
		var out: float = 1.0 - (film.total_duration() - time) / maxf(film.end_fade_s, 0.001)
		if out > amount:
			amount = out
			white = film.end_cut == FilmShot.Cut.FADE_WHITE
	if white and bool(settings.get_value(&"reduce_flashing")):
		amount *= 0.5
	_fade.color = Color(1, 1, 1, amount) if white else Color(0, 0, 0, amount)


func _start_voices() -> void:
	for i: int in range(_pending.size() - 1, -1, -1):
		var line: FilmLine = _pending[i]
		if time < line.start - 0.0001:
			continue
		_pending.remove_at(i)
		var stream: AudioStream = _load_sound(line.voice_path)
		if stream == null:
			continue
		# A slow frame starts the line part way in, so it still ends on time.
		var from: float = maxf(0.0, time - line.start)
		if stream.get_length() > 0.0 and from >= stream.get_length():
			continue
		var voice: AudioStreamPlayer = _sound_player(stream, AudioBuses.BUS_MASTER)
		voice.finished.connect(_drop_voice.bind(voice))
		_voices.append(voice)
		voice.play(from)


func _update_subtitle() -> void:
	var text: String = ""
	if bool(settings.get_value(&"story_captions")):
		for sub: FilmSubtitle in film.subtitles:
			if time >= sub.start - 0.0001 and time < sub.start + sub.length:
				text = sub.text
	_subtitle.text = text
	_subtitle.visible = not text.is_empty()


func _load_sound(path: String) -> AudioStream:
	if path.is_empty():
		return null
	var stream: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null
	if stream == null:
		_warn(path, "cannot load sound")
	return stream


func _sound_player(stream: AudioStream, bus: StringName) -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	sound.stream = stream
	sound.bus = bus
	add_child(sound)
	return sound


func _music_position() -> float:
	if _music == null or not _music.playing:
		return -1.0
	return maxf(0.0, _music.get_playback_position() + AudioServer.get_time_since_last_mix() \
			- AudioServer.get_output_latency())


func _drop_voice(voice: AudioStreamPlayer) -> void:
	_voices.erase(voice)
	voice.queue_free()


func _warn(path: String, what: String) -> void:
	var line: String = "FilmPlayer: %s %s" % [what, path]
	if not warnings.has(line):
		warnings.append(line)
		push_warning(line)


func _input(event: InputEvent) -> void:
	if not playing:
		return
	var id: String = ""
	if event is InputEventKey:
		var key := event as InputEventKey
		id = "key%d" % (key.physical_keycode if key.physical_keycode != 0 else key.keycode)
	elif event is InputEventMouseButton:
		var button: int = (event as InputEventMouseButton).button_index
		if button >= MOUSE_BUTTON_WHEEL_UP and button <= MOUSE_BUTTON_WHEEL_RIGHT:
			return
		id = "mouse%d" % button
	elif event is InputEventJoypadButton:
		id = "pad%d_%d" % [event.device, (event as InputEventJoypadButton).button_index]
	else:
		return
	if not event.is_pressed():
		_held.erase(id)
	elif not event.is_echo():
		_held[id] = true
	# The game under the film must not act on the key (Escape would open the pause card).
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# A release that happens in another window never arrives.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_held.clear()


func _update_hold(delta: float) -> void:
	_hold_time = 0.0 if _held.is_empty() else _hold_time + delta
	_ring.progress = hold_progress()
	if _hold_time >= SKIP_HOLD_S - 0.0001:
		skip()


func _finish(played_out: bool) -> void:
	playing = false
	_preparing = -1
	_waiting = false
	_held.clear()
	_pending.clear()
	_ring.progress = 0.0
	_subtitle.visible = false
	for voice: AudioStreamPlayer in _voices.duplicate():
		voice.stop()
		_drop_voice(voice)
	var keep: bool = played_out and keep_last_camera and _on_screen != null
	# A skip clears a half-done fade; played out, the film may end on black or white.
	if not played_out:
		_fade.color.a = 0.0
	if not keep:
		if _music != null:
			_music.stop()
		if _sfx != null:
			_sfx.stop()
		# The last picture stays up, frozen, until the owner frees the player.
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	else:
		var camera: Camera3D = last_camera()
		handover.emit(camera.global_transform, _full_screen_fov(camera))
	finished.emit()


func _full_screen_fov(camera: Camera3D) -> float:
	var half: float = tan(deg_to_rad(camera.fov) * 0.5)
	var band: Vector2 = _picture.size
	if camera.keep_aspect == Camera3D.KEEP_WIDTH:
		half *= band.y / band.x
	var screen_height: float = get_viewport().get_visible_rect().size.y
	return rad_to_deg(atan(half * screen_height / band.y)) * 2.0


func _reset() -> void:
	if _warm != null:
		_viewport.remove_child(_warm)
		_warm = null
	if _on_screen != null:
		_viewport.remove_child(_on_screen)
		_on_screen = null
	_free_shots()
	for voice: AudioStreamPlayer in _voices.duplicate():
		_drop_voice(voice)
	if _music != null:
		_music.stop()
		_music.queue_free()
		_music = null
	if _sfx != null:
		_sfx.stop()
		_sfx.queue_free()
		_sfx = null
	_anim = null
	index = -1
	time = 0.0
	_stale = 0.0
	_hold_time = 0.0
	_held.clear()
	_fade.color = Color(0, 0, 0, 0)
	_subtitle.visible = false
	warnings.clear()


## Shots out of the tree are not freed with the player.
func _free_shots() -> void:
	for shot: Node in _shots:
		if shot != null and not shot.is_inside_tree():
			shot.free()
	_shots.clear()


func _exit_tree() -> void:
	_free_shots()


static func _camera_of(shot: Node) -> Camera3D:
	var cameras: Array[Node] = shot.find_children("*", "Camera3D", true, false)
	for node: Node in cameras:
		if (node as Camera3D).current:
			return node as Camera3D
	return cameras[0] as Camera3D if not cameras.is_empty() else null


static func _animation_of(shot: Node) -> AnimationPlayer:
	for node: Node in shot.find_children("*", "AnimationPlayer", true, false):
		if (node as AnimationPlayer).has_animation(ANIMATION):
			return node as AnimationPlayer
	return null
