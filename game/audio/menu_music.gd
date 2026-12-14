class_name MenuMusic
extends Node
## #2139: title, credits and level clear music on the `Music` bus. One node under the tree root, made on first
## use (no autoload), so a track plays on across screens and pauses. A file that is not there plays nothing:
## dropping `title.ogg` / `credits.ogg` / `level_clear.ogg` into `folder` is the whole swap.

const TITLE := &"title"
const CREDITS := &"credits"
const LEVEL_CLEAR := &"level_clear"
const FADE_S := 0.8

static var folder: String = "res://audio/music/menu/"
## Track -> stream used instead of the file (tests).
static var overrides: Dictionary = {}
## Times a track was started from its beginning.
static var starts: int = 0

static var _shared: MenuMusic

var _player: AudioStreamPlayer
var _track: StringName = &""
## Seconds left of the fade out, or -1 when not fading.
var _fade_left: float = -1.0


static func title() -> void:
	_instance()._play(TITLE, true)


static func credits() -> void:
	_instance()._play(CREDITS, true)


static func level_clear() -> void:
	_instance()._play(LEVEL_CLEAR, false)


## Fades whatever plays to silence over `FADE_S`.
static func fade_out() -> void:
	var music: MenuMusic = _instance()
	if music._track != &"" and music._fade_left < 0.0:
		music._fade_left = FADE_S


static func stop() -> void:
	_instance()._stop()


## Stops only if `track` is the one playing.
static func stop_track(track: StringName) -> void:
	if current_track() == track:
		stop()


static func current_track() -> StringName:
	return _shared._track if is_instance_valid(_shared) else &""


## Playing and not on its way out.
static func is_audible() -> bool:
	return current_track() != &"" and _instance()._fade_left < 0.0


static func player() -> AudioStreamPlayer:
	return _instance()._player


## Advances a fade by `delta` seconds (`_process` calls it; tests may too).
static func step(delta: float) -> void:
	_instance()._step(delta)


## Silence and no overrides (tests).
static func reset() -> void:
	overrides = {}
	stop()


static func _instance() -> MenuMusic:
	if not is_instance_valid(_shared):
		_shared = MenuMusic.new()
		_shared.name = "MenuMusic"
		# Deferred: the first call comes from a screen's `_ready`, while the root is busy.
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_shared)
	return _shared


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioBuses.ensure_loaded()
	_player = AudioStreamPlayer.new()
	_player.bus = AudioBuses.BUS_MUSIC
	add_child(_player)


func _ready() -> void:
	if _track != &"":
		_player.play()


func _process(delta: float) -> void:
	_step(delta)


func _step(delta: float) -> void:
	if _fade_left < 0.0:
		return
	_fade_left -= delta
	if _fade_left <= 0.0:
		_stop()
	else:
		_player.volume_db = linear_to_db(_fade_left / FADE_S)


func _play(track: StringName, looping: bool) -> void:
	if _track == track and looping:
		_fade_left = -1.0
		_player.volume_db = 0.0
		return
	_stop()
	var stream: AudioStream = _stream(track, looping)
	if stream == null:
		return
	_track = track
	_player.stream = stream
	starts += 1
	if _player.is_inside_tree():
		_player.play()


func _stop() -> void:
	_track = &""
	_fade_left = -1.0
	_player.stop()
	_player.stream = null
	_player.volume_db = 0.0


func _stream(track: StringName, looping: bool) -> AudioStream:
	var stream: AudioStream = overrides.get(track)
	if stream == null:
		var path: String = folder.path_join("%s.ogg" % track)
		if not ResourceLoader.exists(path):
			return null
		stream = load(path) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = looping
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if looping else AudioStreamWAV.LOOP_DISABLED
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return stream
