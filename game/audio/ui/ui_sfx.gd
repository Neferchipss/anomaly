class_name UiSfx
extends Node
## Recorded UI sounds (#889): menus, pause, death and level-clear cards, Upgrades, Ledger page, captions
## and the low-ammo tick. One player per sound id on the `UI` bus that keeps playing while the tree is
## paused. A screen calls `UiSfx.play(&"back")`, or `UiSfx.hook(self)` once to give its buttons and
## sliders focus, press and slider ticks (a `MetalPlate` hooks itself, #2066). A button that needs another sound (or none, `&""`) carries it
## in meta `ui_sfx`. The node is made on first use and lives on the root, so a click survives the scene
## change it causes (no autoload: `project.godot` belongs to `lane:core`).

## Emitted whenever a sound starts.
signal sound_played(sound_id: StringName, player: AudioStreamPlayer)

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const TakesScript := preload("res://audio/enemy_sfx_takes.gd")

const DIR := "res://audio/sfx/ui"
const META := &"ui_sfx"
const HOOKED := &"ui_sfx_hooked"
const SLIDER_GAP_MS := 40
## One weld per purchase: the seams that fill right after it stay silent (#2066).
const WELD_GAP_MS := 1000
## The old menu sounds screens may still ask for by name.
const ALIASES: Dictionary[StringName, StringName] = {&"hover": &"plate_focus", &"click": &"plate_press"}
## Level of each sound. The files are all about -16 LUFS; these keep ticks under stings, and all of it
## under the guns.
const VOLUME_DB: Dictionary[StringName, float] = {
	&"plate_focus": -14.0, &"plate_press": -6.0, &"weld": -6.0, &"name_slam": -3.0, &"back": -6.0, &"start_game": -3.0, &"slider_tick": -14.0,
	&"toggle_on": -8.0, &"toggle_off": -8.0, &"pause_open": -6.0, &"pause_close": -7.0,
	&"death_screen": -3.0, &"level_clear_sting": -3.0, &"tally_tick": -14.0, &"new_best": -4.0,
	&"skill_buy": -4.0, &"skill_refund": -5.0, &"skill_denied": -6.0, &"skill_point_earned": -5.0,
	&"upgrades_open": -8.0, &"ledger_page": -7.0, &"story_caption": -12.0, &"hud_ammo_low": -7.0,
}

static var _shared: UiSfx

var play_counts: Dictionary = {}

var _players: Dictionary = {}
var _takes: Dictionary = {}
var _picker := TakesScript.new()
## Process frame of the last sound that was not a hover: a screen that opens with a sound and grabs
## focus must not tick on top of it.
var _sounded_frame: int = -1
var _hover_queued := false
var _slider_ms: int = -SLIDER_GAP_MS
var _weld_ms: int = -WELD_GAP_MS


static func shared() -> UiSfx:
	if not is_instance_valid(_shared) or _shared.is_queued_for_deletion():
		_shared = UiSfx.new()
		# the root may be busy adding the screen that asked
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_shared)
	return _shared


static func play(sound_id: StringName, pitch_mult: float = 1.0) -> void:
	shared()._play(sound_id, pitch_mult)


## The hero moment's name lands. `EnemyIntro` still plays its stand-in (`pause_open`) just before the
## hit, in the same frame: cut it, so only the slam is heard.
static func name_slam() -> void:
	var ui: UiSfx = shared()
	var stand_in: AudioStreamPlayer = ui.get_player(&"pause_open")
	if stand_in.is_inside_tree():
		stand_in.stop()
	else:
		stand_in.stop.call_deferred()
	ui._play(&"name_slam")


## Another player is sounding the weld: the next `WELD_GAP_MS` of bars filling stay silent.
static func hold_weld() -> void:
	shared()._weld_ms = Time.get_ticks_msec()


## No focus tick this frame (a screen is about to take focus without any other sound).
static func hush() -> void:
	shared()._sounded_frame = Engine.get_process_frames()


## Gives every button and slider under `root` its sounds. Safe to call again after adding buttons.
static func hook(root: Node) -> void:
	shared()._hook(root)


func _init() -> void:
	name = "UiSfx"
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioBusesScript.ensure_loaded()
	var bus: StringName = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_UI)
	for sound_id: StringName in VOLUME_DB:
		var player := AudioStreamPlayer.new()
		player.name = String(sound_id)
		player.bus = bus
		player.volume_db = VOLUME_DB[sound_id]
		add_child(player)
		_players[sound_id] = player
		_takes[sound_id] = load_takes(sound_id)
		play_counts[sound_id] = 0


## Every take of a sound, `sfx_ui_<id>_NN.ogg`.
static func load_takes(sound_id: StringName) -> Array:
	var takes: Array = []
	for n: int in range(1, TakesScript.MAX_TAKES + 1):
		var path := "%s/sfx_ui_%s_%02d.ogg" % [DIR, sound_id, n]
		# a fresh checkout may not have imported the file yet
		if ResourceLoader.exists(path):
			takes.append(load(path))
		elif FileAccess.file_exists(path):
			takes.append(AudioStreamOggVorbis.load_from_file(path))
	return takes


func get_takes(sound_id: StringName) -> Array:
	return _takes.get(sound_id, [])


func get_player(sound_id: StringName) -> AudioStreamPlayer:
	return _players.get(sound_id) as AudioStreamPlayer


func _play(sound_id: StringName, pitch_mult: float = 1.0) -> void:
	sound_id = ALIASES.get(sound_id, sound_id)
	if sound_id == &"weld":
		var now: int = Time.get_ticks_msec()
		if now - _weld_ms < WELD_GAP_MS:
			return
		_weld_ms = now
	var player: AudioStreamPlayer = _players.get(sound_id) as AudioStreamPlayer
	if player == null or get_takes(sound_id).is_empty():
		return
	if sound_id != &"plate_focus":
		_sounded_frame = Engine.get_process_frames()
	player.stream = _picker.pick(sound_id, get_takes(sound_id))
	player.pitch_scale = _picker.pitch() * pitch_mult
	play_counts[sound_id] += 1
	if player.is_inside_tree():
		player.play()
	else:
		player.play.call_deferred() # first use: queued behind our own add_child
	sound_played.emit(sound_id, player)


func _hook(node: Node) -> void:
	if (node is BaseButton or node is Slider) and not node.has_meta(HOOKED):
		var control := node as Control
		node.set_meta(HOOKED, true)
		control.focus_entered.connect(_hover.bind(control))
		control.mouse_entered.connect(_hover.bind(control))
		if node is BaseButton:
			(node as BaseButton).pressed.connect(_on_pressed.bind(node))
		else:
			(node as Slider).value_changed.connect(_on_slid.bind(node))
	for child: Node in node.get_children():
		_hook(child)


## Mouse-over and focus arrive together and a screen may open later in the same frame, so the tick is
## decided at the end of the frame.
func _hover(control: Control) -> void:
	if _hover_queued or not control.is_visible_in_tree():
		return
	if control is BaseButton and (control as BaseButton).disabled:
		return
	_hover_queued = true
	_flush_hover.call_deferred(Engine.get_process_frames())


func _flush_hover(frame: int) -> void:
	_hover_queued = false
	if _sounded_frame != frame:
		_play(&"plate_focus")


func _on_pressed(button: BaseButton) -> void:
	var sound_id: StringName = button.get_meta(META, &"plate_press")
	if sound_id != &"":
		_play(sound_id)


## The tick rises with the value.
func _on_slid(value: float, slider: Slider) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _slider_ms < SLIDER_GAP_MS:
		return
	_slider_ms = now
	_play(&"slider_tick", lerpf(0.9, 1.15, inverse_lerp(slider.min_value, slider.max_value, value)))
