class_name ComicPlayer
extends CanvasLayer
## Plays a `ComicScript`: real 3D scenes framed as panels on comic pages, with voice and captions.
##
##   var player: ComicPlayer = preload("res://ui/cinematic/comic_player.tscn").instantiate()
##   player.finished.connect(start_the_game)
##   add_child(player)
##   player.play(opening)  # a ComicScript resource
##
## At most two panels hold a live 3D scene: the one playing and the next, built early and held still.
## Finished panels stay on the page as still pictures. Runs while the tree is paused.
## Connect a music beat signal to `on_beat()` to pulse the panels marked `pulse_on_beat`.

## Once, when the comic ends or is skipped. The owner frees the player.
signal finished
## Just before `finished`, when the last panel pushed in to fill the screen (not on a skip):
## the game camera can take over from this view.
signal handover(camera_transform: Transform3D)
signal panel_started(index: int)

const PAGE := Vector2(1920, 1080)
const SKIP_HOLD_S := 0.6
const PUSH_S := 0.9
const PAGE_TURN_S := 0.6
const MATCH_S := 0.15
const POP_S := 0.2
const FLASH_S := 0.12
## WHITE_OUT: the fade to white at the end of the panel, and from white on the next one.
const WHITE_IN_S := 0.5
const WHITE_OUT_S := 0.3
## The next panel is built this far into the current one, so it never costs a frame at the cut.
const PREPARE_AFTER_S := 0.3
## A longer frame (window dragged, alt-tab) moves the comic on by this much only.
const MAX_STEP_S := 0.1

@export var comic: ComicScript
@export var autoplay: bool = false
## Off: only `advance()` moves the clock (tests, proofs).
@export var auto_advance: bool = true

## Player settings; captions follow `story_captions`. Tests may set their own before adding.
var settings: Settings
var time: float = 0.0
var index: int = -1
var playing: bool = false

var _panels: Array[ComicPanel] = []
var _elapsed: float = 0.0
var _scenes: Dictionary = {}
## Panel scenes still to load, in playing order. One loads at a time: scenes that share a script, loaded on two
## threads at once, can fail to compile it ("Could not resolve class") and come up empty.
var _queue: Array[String] = []
var _loading: String = ""
var _current: ComicPanelView
var _next: ComicPanelView
var _page: Control
var _page_index: int = -1
var _old_page: Control
var _old_page_age: float = 0.0
var _old_page_s: float = 0.0
var _cues: Array[Dictionary] = []
var _voices: Array[AudioStreamPlayer] = []
var _held: Dictionary = {}
var _hold_time: float = 0.0
## How the current panel was entered, for the eyes opening or the white clearing.
var _entered_by: int = -1
var _entry_blink_s: float = 0.0
var _lids: float = 0.0

@onready var _screen: ColorRect = %Screen
@onready var _stage: Control = %Stage
@onready var _flash: ColorRect = %Flash
@onready var _lid_top: ColorRect = %LidTop
@onready var _lid_bottom: ColorRect = %LidBottom
@onready var _white: ColorRect = %White
@onready var _ring: ComicSkipRing = %SkipRing


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if settings == null:
		settings = Settings.shared()
	_screen.visible = false
	_ring.progress = 0.0
	get_viewport().size_changed.connect(_fit)
	_fit()
	if autoplay and comic != null:
		play(comic)


func play(script: ComicScript) -> void:
	assert(is_node_ready(), "add the ComicPlayer to the tree before play()")
	AudioBuses.ensure_loaded()
	_reset()
	comic = script
	_panels = script.panels()
	time = 0.0
	playing = true
	_screen.visible = true
	for panel: ComicPanel in _panels:
		var path: String = panel.scene_path
		if path.is_empty() or path == _loading or _queue.has(path) or _scenes.has(path):
			continue
		if ResourceLoader.exists(path):
			_queue.append(path)
		else:
			push_warning("ComicPlayer: cannot load %s" % path)
	_pump_loads()
	if _panels.is_empty():
		_finish(false)


## Ends the comic now. `finished` comes out once, however often this is called.
func skip() -> void:
	if playing:
		_finish(false)


## Panels with a live 3D scene right now.
func live_panels() -> int:
	var count: int = 0
	for view: ComicPanelView in [_current, _next]:
		if view != null and view.is_live():
			count += 1
	return count


## Panels on the page now, the frozen ones included.
func page_views() -> Array[ComicPanelView]:
	var views: Array[ComicPanelView] = []
	if _page != null:
		for child: Node in _page.get_children():
			if child is ComicPanelView:
				views.append(child as ComicPanelView)
	return views


func current_view() -> ComicPanelView:
	return _current


func hold_progress() -> float:
	return clampf(_hold_time / SKIP_HOLD_S, 0.0, 1.0)


## 0 = eyes open, 1 = the screen is black.
func lids_closed() -> float:
	return _lids


func white_amount() -> float:
	return _white.color.a


func on_beat(strength: float = 1.0) -> void:
	if _current != null and _current.panel.pulse_on_beat:
		var reduced: bool = bool(settings.get_value(&"reduce_flashing"))
		_current.beat = minf(strength, 0.4 if reduced else 1.0)


## Moves the comic on by `delta` seconds. Waits (without counting) while a scene is still loading.
func advance(delta: float) -> void:
	if not playing:
		return
	_pump_loads()
	if index < 0:
		if not _loaded(0):
			return
		_start_panel(0)
	_elapsed += delta
	time += delta
	_current.step(delta)
	_fire_cues()
	_animate_page(delta)
	_update_eyes()
	var panel: ComicPanel = _current.panel
	var length: float = panel.duration()
	if panel.transition == ComicPanel.Transition.PUSH_IN:
		var push_s: float = minf(PUSH_S, length)
		_current.push = smoothstep(0.0, 1.0, clampf((_elapsed - (length - push_s)) / push_s, 0.0, 1.0))
	_show_captions()
	if _next == null and index + 1 < _panels.size() \
			and _elapsed >= minf(PREPARE_AFTER_S, length * 0.5) and _loaded(index + 1):
		_next = _build_view(index + 1)
	# The tolerance keeps summed frame times from landing a hair short of the cut.
	if _elapsed < length - 0.0001:
		return
	var over: float = maxf(0.0, _elapsed - length)
	if index + 1 >= _panels.size():
		time -= over
		_finish(true)
	elif _loaded(index + 1):
		_start_panel(index + 1)
		_elapsed = over
		_update_eyes()
	else:
		time -= over
		_elapsed = length


func _process(delta: float) -> void:
	_pump_loads()
	if not playing:
		return
	var step: float = minf(delta, MAX_STEP_S)
	_update_hold(step)
	if playing and auto_advance:
		advance(step)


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
	# The game under the comic must not act on the key (Escape would open the pause card).
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# A release that happens in another window never arrives.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_held.clear()


func _exit_tree() -> void:
	# A request left unfinished would outlive the player.
	_queue.clear()
	if not _loading.is_empty():
		ResourceLoader.load_threaded_get(_loading)
		_loading = ""


func _update_hold(delta: float) -> void:
	if _held.is_empty():
		_hold_time = 0.0
	else:
		_hold_time += delta
	_ring.progress = hold_progress()
	if _hold_time >= SKIP_HOLD_S - 0.0001:
		skip()


func _loaded(panel_index: int) -> bool:
	var path: String = _panels[panel_index].scene_path
	return path != _loading and not _queue.has(path)


## True while panel scenes are loading. Start no other big load until this is false.
func is_loading() -> bool:
	return not _loading.is_empty() or not _queue.is_empty()


## Takes the scene that finished loading, then starts the next one.
func _pump_loads() -> void:
	if not _loading.is_empty():
		if ResourceLoader.load_threaded_get_status(_loading) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		_scenes[_loading] = ResourceLoader.load_threaded_get(_loading) as PackedScene
		_loading = ""
	while _loading.is_empty() and not _queue.is_empty():
		var path: String = _queue.pop_front()
		if ResourceLoader.load_threaded_request(path) == OK:
			_loading = path
		else:
			push_warning("ComicPlayer: cannot load %s" % path)


func _build_view(panel_index: int) -> ComicPanelView:
	var panel: ComicPanel = _panels[panel_index]
	var view := ComicPanelView.new()
	view.hide()
	# Kept outside the page until it starts: the page it belongs to may not exist yet.
	_stage.add_child(view)
	view.setup(panel, _scenes.get(panel.scene_path) as PackedScene, _stage.scale.x)
	return view


func _start_panel(panel_index: int) -> void:
	var previous: ComicPanelView = _current
	var view: ComicPanelView = _next
	_next = null
	var leads: int = -1
	if previous != null:
		previous.freeze()
		leads = previous.panel.transition
	_entered_by = leads
	_entry_blink_s = previous.panel.blink_s if previous != null else 0.0
	if view == null:
		view = _build_view(panel_index)
	var page_index: int = comic.page_of(panel_index)
	var new_page: bool = page_index != _page_index \
			or leads == ComicPanel.Transition.PAGE_TURN or leads == ComicPanel.Transition.PUSH_IN
	if new_page:
		_change_page(page_index, leads)
	view.reparent(_page, false)
	view.border_color = ComicPanelView.PAPER \
			if comic.pages[page_index].background == ComicPage.Background.BLACK else ComicPanelView.INK
	view.start()
	_current = view
	index = panel_index
	_elapsed = 0.0
	if leads == ComicPanel.Transition.PANEL_BREAK and not new_page:
		view.pivot_offset = view.panel.bounds().get_center()
		view.scale = Vector2.ONE * 0.94
		view.modulate.a = 0.0
	if leads == ComicPanel.Transition.SMASH_CUT and not bool(settings.get_value(&"reduce_flashing")):
		_flash.color.a = 0.8
	_queue_cues(view.panel)
	panel_started.emit(panel_index)


func _change_page(page_index: int, leads: int) -> void:
	_drop_old_page()
	var black: bool = comic.pages[page_index].background == ComicPage.Background.BLACK
	var background := ColorRect.new()
	background.size = PAGE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.color = Color.BLACK if black else ComicPanelView.PAPER
	var page := Control.new()
	page.size = PAGE
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(background)
	_stage.add_child(page)
	if _page != null:
		_old_page = _page
		_old_page_age = 0.0
		match leads:
			# Under shut eyes or full white the page is simply swapped.
			ComicPanel.Transition.SMASH_CUT, ComicPanel.Transition.BLINK, ComicPanel.Transition.WHITE_OUT:
				_old_page_s = 0.0
			ComicPanel.Transition.MATCH_CUT:
				_old_page_s = MATCH_S
			ComicPanel.Transition.PUSH_IN:
				_old_page_s = POP_S
			_:
				_old_page_s = PAGE_TURN_S
		_stage.move_child(_old_page, -1)
	_page = page
	_page_index = page_index
	if _old_page != null and _old_page_s <= 0.0:
		_drop_old_page()


func _animate_page(delta: float) -> void:
	_flash.color.a = maxf(0.0, _flash.color.a - delta / FLASH_S)
	if _current.modulate.a < 1.0:
		var k: float = clampf(_elapsed / POP_S, 0.0, 1.0)
		_current.modulate.a = k
		_current.scale = Vector2.ONE * lerpf(0.94, 1.0, k)
	if _old_page == null:
		return
	_old_page_age += delta
	var t: float = clampf(_old_page_age / _old_page_s, 0.0, 1.0)
	if _old_page_s == PAGE_TURN_S:
		# The leaf lifts off towards the spine on the left.
		_old_page.scale.x = maxf(0.001, 1.0 - t * t)
		_old_page.modulate = Color.WHITE.darkened(t * 0.5)
	else:
		_old_page.modulate.a = 1.0 - t
	if t >= 1.0:
		_drop_old_page()


## Eyelids and white-out, from how this panel was entered and how it leads on.
func _update_eyes() -> void:
	var panel: ComicPanel = _current.panel
	var lids: float = 0.0
	var white: float = 0.0
	if _entered_by == ComicPanel.Transition.BLINK:
		lids = 1.0 - clampf(_elapsed / maxf(_entry_blink_s * 0.5, 0.001), 0.0, 1.0)
	elif _entered_by == ComicPanel.Transition.WHITE_OUT:
		white = 1.0 - clampf(_elapsed / WHITE_OUT_S, 0.0, 1.0)
	var left: float = panel.duration() - _elapsed
	if panel.transition == ComicPanel.Transition.BLINK:
		var half: float = maxf(panel.blink_s * 0.5, 0.001)
		lids = maxf(lids, clampf((half + panel.black_hold - left) / half, 0.0, 1.0))
	elif panel.transition == ComicPanel.Transition.WHITE_OUT:
		white = maxf(white, clampf((WHITE_IN_S - left) / WHITE_IN_S, 0.0, 1.0))
	if bool(settings.get_value(&"reduce_flashing")):
		white *= 0.5
	_set_eyes(lids, white)


func _set_eyes(lids: float, white: float) -> void:
	_lids = lids
	_lid_top.anchor_bottom = lids * 0.5
	_lid_bottom.anchor_top = 1.0 - lids * 0.5
	_white.color.a = white


func _drop_old_page() -> void:
	if _old_page != null:
		_stage.remove_child(_old_page)
		_old_page.queue_free()
		_old_page = null


func _queue_cues(panel: ComicPanel) -> void:
	_cues.clear()
	if panel.voice != null:
		_cues.append({"stream": panel.voice, "at": panel.voice_start, "bus": &"Master"})
	for sound: ComicSound in panel.sounds:
		if sound != null and sound.stream != null:
			_cues.append({"stream": sound.stream, "at": sound.start, "bus": &"SFX"})
	_fire_cues()


func _fire_cues() -> void:
	for i: int in range(_cues.size() - 1, -1, -1):
		if _elapsed < float(_cues[i]["at"]):
			continue
		var voice := AudioStreamPlayer.new()
		voice.stream = _cues[i]["stream"]
		voice.bus = _cues[i]["bus"]
		add_child(voice)
		voice.finished.connect(_drop_voice.bind(voice))
		_voices.append(voice)
		voice.play()
		_cues.remove_at(i)


func _drop_voice(voice: AudioStreamPlayer) -> void:
	_voices.erase(voice)
	voice.queue_free()


func _show_captions() -> void:
	var panel: ComicPanel = _current.panel
	var voice_length: float = panel.voice.get_length() if panel.voice != null else 0.0
	_current.show_caption(_elapsed, voice_length, bool(settings.get_value(&"story_captions")))


func _finish(played_out: bool) -> void:
	playing = false
	_queue.clear()
	for voice: AudioStreamPlayer in _voices.duplicate():
		voice.stop()
		_drop_voice(voice)
	_cues.clear()
	_held.clear()
	_ring.progress = 0.0
	_flash.color.a = 0.0
	# Played out, the comic may end on black or white; a skip clears both.
	if not played_out:
		_set_eyes(0.0, 0.0)
	var camera_view: Variant = null
	if played_out and _current != null and _current.panel.transition == ComicPanel.Transition.PUSH_IN \
			and _current.camera != null:
		camera_view = _current.camera.global_transform
	# The last picture stays up (frozen) until the owner frees the player.
	if _current != null:
		_current.freeze()
	if _next != null:
		_next.get_parent().remove_child(_next)
		_next.queue_free()
		_next = null
	if camera_view != null:
		handover.emit(camera_view)
	finished.emit()


func _reset() -> void:
	_drop_old_page()
	for node: Node in [_page, _next]:
		if node != null:
			node.get_parent().remove_child(node)
			node.queue_free()
	_page = null
	_next = null
	_current = null
	_page_index = -1
	index = -1
	_entered_by = -1
	_set_eyes(0.0, 0.0)
	_elapsed = 0.0
	_hold_time = 0.0
	_held.clear()
	_cues.clear()


func _fit() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / PAGE.x, view.y / PAGE.y)
	_stage.scale = Vector2.ONE * factor
	_stage.position = (view - PAGE * factor) * 0.5
