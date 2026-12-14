class_name Settings
extends RefCounted
## Player settings, saved to `user://settings.cfg`. One shared instance:
##   Settings.shared().get_value(&"gore")
##   Settings.shared().settings_changed.connect(func(key: StringName) -> void: ...)
## The first `shared()` call loads the file and applies it (Tune look/FOV, InputMap rebinds).

## `key` is one of DEFAULTS' keys, or `&"bindings"` after any rebind or reset.
signal settings_changed(key: StringName)

const PATH := "user://settings.cfg"
const HEADLESS_PATH := "user://settings_headless.cfg"
const BINDINGS_KEY := &"bindings"
const AutoQualityScript := preload("res://ui/options/auto_quality.gd")
## Our sections are prefixed: the file may hold other sections, which save() keeps.
const SECTION_PREFIX := "options."
const KBM := &"kbm"
const PAD := &"pad"

## key -> [section, default]. A null default is read from `Tune.data` (TUNE_FIELDS).
const DEFAULTS: Dictionary = {
	&"mouse_sensitivity": ["controls", null],
	&"invert_y": ["controls", false],
	&"stick_look_speed": ["controls", null],
	&"response_curve": ["controls", "exponential"],
	&"deadzone_inner": ["controls", 0.15],
	&"deadzone_outer": ["controls", 0.05],
	&"aim_assist": ["controls", 50],
	&"vibration": ["controls", true],
	&"gore": ["gameplay", true],
	&"damage_numbers": ["gameplay", true],
	&"damage_number_size": ["gameplay", "m"],
	&"story_captions": ["gameplay", true],
	&"enemy_intros": ["gameplay", true],
	&"lessons": ["gameplay", true],
	&"speedrun_timer_enabled": ["gameplay", false],
	&"reduce_flashing": ["gameplay", false],
	&"impact_feel": ["gameplay", null],
	&"fov": ["video", null],
	&"window_mode": ["video", "windowed"],
	&"render_scale": ["video", 100],
	&"vsync": ["video", true],
	&"max_fps": ["video", 0],
	&"brightness": ["video", 1.0],
	&"quality": ["video", "high"],
	&"master_volume": ["audio", 100],
	&"music_volume": ["audio", 100],
	&"sfx_volume": ["audio", 100],
	&"ui_volume": ["audio", 100],
}
## Volume setting -> audio bus (names from `AudioBuses`).
const VOLUME_BUSES: Dictionary = {
	&"master_volume": &"Master",
	&"music_volume": &"Music",
	&"sfx_volume": &"SFX",
	&"ui_volume": &"UI",
}
const TUNE_FIELDS: Dictionary = {
	&"mouse_sensitivity": &"player_mouse_sensitivity_deg",
	&"stick_look_speed": &"player_stick_look_speed_deg",
	&"fov": &"player_fov_deg",
	&"impact_feel": &"impact_feel_intensity",
}
## Menu units per Tune unit, where they differ (camera shake and hit-stop: 100 % = 1.0).
const TUNE_SCALES: Dictionary = {&"impact_feel": 100.0}
## Controls keys that write a Tune field through `_apply_controls`.
const CONTROL_KEYS: Array[StringName] = [
	&"invert_y", &"deadzone_inner", &"deadzone_outer", &"aim_assist", &"vibration", &"response_curve",
]
const RANGES: Dictionary = {
	&"mouse_sensitivity": [0.01, 1.0],
	&"stick_look_speed": [30.0, 720.0],
	&"deadzone_inner": [0.0, 0.5],
	&"deadzone_outer": [0.0, 0.3],
	&"aim_assist": [0, 100],
	&"impact_feel": [0, 100],
	&"fov": [40.0, 100.0],
	&"render_scale": [50, 100],
	&"brightness": [0.8, 1.2],
	&"master_volume": [0, 100],
	&"music_volume": [0, 100],
	&"sfx_volume": [0, 100],
	&"ui_volume": [0, 100],
}
## Damage number size choice -> `Tune.data.damage_numbers_scale`.
const DAMAGE_NUMBER_SCALES: Dictionary = {"s": 0.75, "m": 1.0, "l": 1.4}
const CHOICES: Dictionary = {
	&"response_curve": ["linear", "exponential"],
	&"damage_number_size": ["s", "m", "l"],
	&"window_mode": ["windowed", "borderless", "fullscreen"],
	&"max_fps": [30, 60, 120, 144, 0],
	&"quality": ["low", "high"],
}
## Video rows with no effect in a browser build.
const WEB_HIDDEN_KEYS: Array[StringName] = [&"window_mode", &"vsync", &"max_fps"]
## Window mode choice -> `DisplayServer.WindowMode`.
const WINDOW_MODES: Dictionary = {
	"windowed": DisplayServer.WINDOW_MODE_WINDOWED,
	"borderless": DisplayServer.WINDOW_MODE_FULLSCREEN,
	"fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,
}
const META_SHADOW := &"_quality_shadow"
const META_BRIGHTNESS := &"_brightness_base"
const META_LOW_QUALITY := &"_quality_low_base"
const META_COMIC := &"_quality_comic_base"
const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right",
	&"look_up", &"look_down", &"look_left", &"look_right",
	&"jump", &"fire", &"reload", &"mode_next", &"mode_prev",
	&"mode_pistol", &"mode_rifle", &"mode_volley",
	&"parry", &"grapple", &"interact", &"satchel", &"rage", &"dash", &"pause",
]

static var _shared: Settings

var path: String
## True when `load_and_apply` found no file: the very first launch (#2140).
var first_run: bool = false
## Keys whose saved value the game picked, not the player.
var _auto := PackedStringArray()
## Render scale lowered during play, for this session only; 0 = not lowered.
var _session_scale: int = 0
var _values: Dictionary = {}
var _tune_defaults: Dictionary = {}
## Last values handed to the engine (tests read these where headless ignores the call).
var applied_window_mode: int = -1
var applied_vsync_mode: int = -1
var _tree_hooked: bool = false


static func shared() -> Settings:
	if _shared == null:
		var headless: bool = DisplayServer.get_name() == "headless"
		# Headless runs (tests) must never touch the player's own file.
		if headless and FileAccess.file_exists(HEADLESS_PATH):
			DirAccess.remove_absolute(HEADLESS_PATH)
		_shared = Settings.new(HEADLESS_PATH if headless else PATH)
		_shared.load_and_apply()
		if not headless:
			AutoQualityScript.attach(_shared)
	return _shared


func _init(file_path: String = PATH) -> void:
	path = file_path
	for key: StringName in TUNE_FIELDS:
		_tune_defaults[key] = Tune.data.get(TUNE_FIELDS[key])


## "68° V (103° H)": vertical FOV in degrees plus the horizontal one at `aspect` (width / height).
## Without an aspect it uses the main viewport, and 16:9 when there is none.
static func fov_text(vfov_deg: float, aspect: float = 0.0) -> String:
	if aspect <= 0.0:
		aspect = 16.0 / 9.0
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.root != null:
			var size: Vector2 = tree.root.get_visible_rect().size
			if size.y > 0.0:
				aspect = size.x / size.y
	var hfov: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(vfov_deg) * 0.5) * aspect))
	return "%d° V (%d° H)" % [roundi(vfov_deg), roundi(hfov)]


## Rows of the Video tab that exist on this platform.
static func video_key_visible(key: StringName, web: bool = OS.has_feature("web")) -> bool:
	return not (web and WEB_HIDDEN_KEYS.has(key))


func get_default(key: StringName) -> Variant:
	if TUNE_FIELDS.has(key):
		return _from_tune(key, _tune_defaults[key])
	return DEFAULTS[key][1]


func get_value(key: StringName) -> Variant:
	if key == &"render_scale" and _session_scale > 0:
		return _session_scale
	if _values.has(key):
		return _values[key]
	# Unsaved look/FOV values follow Tune, which stays the source gameplay reads.
	if TUNE_FIELDS.has(key):
		return _from_tune(key, Tune.data.get(TUNE_FIELDS[key]))
	return DEFAULTS[key][1]


func set_value(key: StringName, value: Variant) -> void:
	if not DEFAULTS.has(key):
		push_error("Settings: unknown key %s" % key)
		return
	_forget_auto(key)
	_values[key] = _sanitize(key, value)
	_apply(key)
	save()
	settings_changed.emit(key)


## True when the player chose this value themselves (#2140).
func is_manual(key: StringName) -> bool:
	return _values.has(key) and not _auto.has(String(key))


## Saves a value the game picked. Refused (false) when the player has chosen this setting by hand.
func set_auto(key: StringName, value: Variant) -> bool:
	if is_manual(key):
		return false
	set_value(key, value)
	_auto.append(String(key))
	save()
	return true


## Lowers the render scale for this session, unsaved. A hand-picked preset or scale is left alone.
func lower_render_scale(percent: int) -> void:
	if is_manual(&"render_scale") or is_manual(&"quality"):
		return
	_session_scale = percent
	_apply_video(&"render_scale", percent)
	settings_changed.emit(&"render_scale")


func _forget_auto(key: StringName) -> void:
	var at: int = _auto.find(String(key))
	if at >= 0:
		_auto.remove_at(at)
	if key == &"render_scale":
		_session_scale = 0


func reset_section(section: String) -> void:
	for key: StringName in DEFAULTS:
		if DEFAULTS[key][0] != section:
			continue
		_forget_auto(key)
		_values.erase(key)
		if VOLUME_BUSES.has(key):
			_apply_volume(key, DEFAULTS[key][1])
		if TUNE_FIELDS.has(key):
			Tune.data.set(TUNE_FIELDS[key], _tune_defaults[key])
			_apply_camera(key)
		_apply_gameplay(key, DEFAULTS[key][1])
		_apply_video(key, DEFAULTS[key][1])
		if CONTROL_KEYS.has(key):
			_apply_controls(key, DEFAULTS[key][1])
		settings_changed.emit(key)
	save()


## Loads the file, then applies it. A missing, empty or unparseable file leaves every setting at its
## default. A value of the wrong type or outside its range gets the default for that one setting only.
func load_and_apply() -> void:
	# At game start only Master exists; saved volumes need their buses first.
	AudioBuses.ensure_loaded()
	_values.clear()
	_auto.clear()
	_session_scale = 0
	first_run = not FileAccess.file_exists(path)
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for key: StringName in DEFAULTS:
		var section: String = SECTION_PREFIX + DEFAULTS[key][0]
		if cfg.has_section_key(section, key):
			var raw: Variant = cfg.get_value(section, key)
			_values[key] = _sanitize(key, raw) if _is_valid(key, raw) else get_default(key)
			_apply(key)
	var auto: Variant = cfg.get_value(SECTION_PREFIX + "auto", "keys", PackedStringArray())
	if auto is PackedStringArray:
		_auto = auto
	for action: StringName in ACTIONS:
		for device: StringName in [KBM, PAD]:
			var entry := "%s/%s" % [action, device]
			if cfg.has_section_key(SECTION_PREFIX + "bindings", entry):
				_load_binding(cfg.get_value(SECTION_PREFIX + "bindings", entry), action, device)


## Writes `<path>.tmp` first and renames it over the file only when the write worked, so a failed
## or interrupted save never leaves the real file half-written.
func save() -> Error:
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(path)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		return err  # unreadable file: leave it alone rather than overwrite it
	for section: String in cfg.get_sections():
		if section.begins_with(SECTION_PREFIX):
			cfg.erase_section(section)
	for key: StringName in _values:
		cfg.set_value(SECTION_PREFIX + DEFAULTS[key][0], key, _values[key])
	if not _auto.is_empty():
		cfg.set_value(SECTION_PREFIX + "auto", "keys", _auto)
	# Only bindings that differ from the project defaults, so new defaults reach players.
	for action: StringName in ACTIONS:
		for device: StringName in [KBM, PAD]:
			var now: PackedStringArray = _encode_all(get_events(action, device))
			if now != _encode_all(default_events(action, device)):
				cfg.set_value(SECTION_PREFIX + "bindings", "%s/%s" % [action, device], now)
	var tmp: String = path + ".tmp"
	var write_err: Error = cfg.save(tmp)
	if write_err != OK:
		_remove_if_exists(tmp)
		return write_err
	var swap_err: Error = DirAccess.rename_absolute(tmp, path)
	if swap_err != OK and FileAccess.file_exists(path):
		# Some platforms refuse to rename over an existing file: remove the old one and try again.
		DirAccess.remove_absolute(path)
		swap_err = DirAccess.rename_absolute(tmp, path)
	if swap_err != OK:
		_remove_if_exists(tmp)
	return swap_err


static func _remove_if_exists(file_path: String) -> void:
	if FileAccess.file_exists(file_path):
		DirAccess.remove_absolute(file_path)


## True when a value read from the file has the right type and sits inside the setting's
## range (`RANGES`) or choices (`CHOICES`). Anything else is a bool setting with a non-bool value.
func _is_valid(key: StringName, value: Variant) -> bool:
	if CHOICES.has(key):
		return CHOICES[key].has(value)
	if RANGES.has(key):
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
			return false
		var number: float = float(value)
		return number >= RANGES[key][0] and number <= RANGES[key][1]
	return typeof(value) == TYPE_BOOL


## One action's saved codes for one device. Codes that name no real key or button, codes for the
## other device and repeats are dropped. A non-empty list with nothing usable left gives the default.
func _load_binding(raw: Variant, action: StringName, device: StringName) -> void:
	if typeof(raw) != TYPE_PACKED_STRING_ARRAY and typeof(raw) != TYPE_ARRAY:
		_set_events(action, device, default_events(action, device))
		return
	var events: Array[InputEvent] = []
	var seen := PackedStringArray()
	var listed: int = 0
	for code: Variant in raw:
		listed += 1
		if typeof(code) != TYPE_STRING:
			continue
		var ev: InputEvent = decode_event(code)
		if ev == null or device_of(ev) != device or not _is_real_event(ev):
			continue
		var clean_code: String = encode_event(ev)
		if seen.has(clean_code):
			continue
		seen.append(clean_code)
		events.append(ev)
	if events.is_empty() and listed > 0:
		events = default_events(action, device)
	_set_events(action, device, events)


## True for a key, mouse button, joypad button or stick direction the engine knows.
static func _is_real_event(ev: InputEvent) -> bool:
	if ev is InputEventKey:
		var key_code: int = (ev as InputEventKey).physical_keycode
		# Unicode characters (below 0x110000) or special keys (1 << 22 up to 1 << 23); anything else names no key.
		if key_code <= 0 or (key_code >= 0x110000 and (key_code < (1 << 22) or key_code >= (1 << 23))):
			return false
		var key_name: String = OS.get_keycode_string(key_code as Key)
		return key_name != "" and OS.find_keycode_from_string(key_name) == key_code
	if ev is InputEventMouseButton:
		var mouse_button: int = (ev as InputEventMouseButton).button_index
		return mouse_button >= MOUSE_BUTTON_LEFT and mouse_button <= MOUSE_BUTTON_XBUTTON2
	if ev is InputEventJoypadButton:
		var pad_button: int = (ev as InputEventJoypadButton).button_index
		return pad_button >= JOY_BUTTON_A and pad_button < JOY_BUTTON_MAX
	if ev is InputEventJoypadMotion:
		var axis: int = (ev as InputEventJoypadMotion).axis
		return axis >= JOY_AXIS_LEFT_X and axis < JOY_AXIS_MAX
	return false


# --- Bindings ---------------------------------------------------------------

static func device_of(event: InputEvent) -> StringName:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return PAD
	return KBM


static func get_events(action: StringName, device: StringName) -> Array[InputEvent]:
	var found: Array[InputEvent] = []
	if InputMap.has_action(action):
		for ev: InputEvent in InputMap.action_get_events(action):
			if device_of(ev) == device:
				found.append(ev)
	return found


static func default_events(action: StringName, device: StringName) -> Array[InputEvent]:
	var found: Array[InputEvent] = []
	var setting: Dictionary = ProjectSettings.get_setting("input/%s" % action, {})
	for ev: InputEvent in setting.get("events", []):
		if device_of(ev) == device:
			found.append(ev)
	return found


## `interact` shares E / pad X with Grapple and Reload on purpose (#1483): not a conflict.
static func _shares_on_purpose(a: StringName, b: StringName) -> bool:
	var pair: Array[StringName] = [a, b]
	return pair.has(&"interact") and (pair.has(&"grapple") or pair.has(&"reload"))


## Other actions already using this input.
func find_conflicts(action: StringName, event: InputEvent) -> Array[StringName]:
	var code: String = encode_event(event)
	var clashes: Array[StringName] = []
	for other: StringName in ACTIONS:
		if other != action and not _shares_on_purpose(action, other) and _encode_all(get_events(other, device_of(event))).has(code):
			clashes.append(other)
	return clashes


## Binds `event` to `action` (replacing that device's bindings). Actions that already
## used it get `action`'s old bindings in its place, so nothing is left unbound. When that happens,
## a sharing partner still on an old binding moves to `event` too, so the key does not do two things.
func rebind(action: StringName, event: InputEvent) -> void:
	var device: StringName = device_of(event)
	var clean: InputEvent = decode_event(encode_event(event))
	if clean == null:
		return
	var old: Array[InputEvent] = get_events(action, device)
	var code: String = encode_event(clean)
	var given_away: bool = false
	for other: StringName in find_conflicts(action, clean):
		var kept: Array[InputEvent] = []
		for ev: InputEvent in get_events(other, device):
			if encode_event(ev) != code:
				kept.append(ev)
		# Rage's L3 + R3 chord is one binding: losing either stick loses the chord (#1701).
		if other == &"rage" and _is_stick_button(clean) and _is_stick_chord(kept + [clean]):
			kept = []
		if kept.is_empty():
			kept = old
			given_away = not old.is_empty()
		_set_events(other, device, kept)
	if given_away:
		_move_partners(action, device, _encode_all(old), clean)
	_set_events(action, device, [clean])
	save()
	settings_changed.emit(BINDINGS_KEY)


## Sharing partners of `action` still on one of `old_codes` trade it for `event`.
func _move_partners(action: StringName, device: StringName, old_codes: PackedStringArray, event: InputEvent) -> void:
	for partner: StringName in ACTIONS:
		if not _shares_on_purpose(action, partner):
			continue
		var kept: Array[InputEvent] = []
		var was_on_old: bool = false
		for ev: InputEvent in get_events(partner, device):
			if old_codes.has(encode_event(ev)):
				was_on_old = true
			elif encode_event(ev) != encode_event(event):
				kept.append(ev)
		if was_on_old:
			kept.append(event)
			_set_events(partner, device, kept)


static func _is_stick_button(event: InputEvent) -> bool:
	if not event is InputEventJoypadButton:
		return false
	var index: JoyButton = (event as InputEventJoypadButton).button_index
	return index == JOY_BUTTON_LEFT_STICK or index == JOY_BUTTON_RIGHT_STICK


## True when `events` are exactly the two stick buttons (in any order).
static func _is_stick_chord(events: Array) -> bool:
	if events.size() != 2:
		return false
	var codes: Array[String] = []
	for ev: InputEvent in events:
		codes.append(encode_event(ev))
	codes.sort()
	var want: Array[String] = ["joy:%d" % JOY_BUTTON_LEFT_STICK, "joy:%d" % JOY_BUTTON_RIGHT_STICK]
	want.sort()
	return codes == want


func reset_bindings() -> void:
	for action: StringName in ACTIONS:
		for device: StringName in [KBM, PAD]:
			_set_events(action, device, default_events(action, device))
	save()
	settings_changed.emit(BINDINGS_KEY)


static func encode_event(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		return "key:%d" % (key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	if event is InputEventMouseButton:
		return "mouse:%d" % (event as InputEventMouseButton).button_index
	if event is InputEventJoypadButton:
		return "joy:%d" % (event as InputEventJoypadButton).button_index
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		return "axis:%d:%d" % [motion.axis, 1 if motion.axis_value > 0.0 else -1]
	return ""


static func decode_event(code: String) -> InputEvent:
	var parts: PackedStringArray = code.split(":")
	if parts.size() < 2:
		return null
	var number: int = parts[1].to_int()
	var event: InputEvent = null
	match parts[0]:
		"key":
			var key := InputEventKey.new()
			key.physical_keycode = number as Key
			event = key
		"mouse":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = number as MouseButton
			event = mouse
		"joy":
			var button := InputEventJoypadButton.new()
			button.button_index = number as JoyButton
			event = button
		"axis":
			if parts.size() == 3:
				var motion := InputEventJoypadMotion.new()
				motion.axis = number as JoyAxis
				motion.axis_value = float(parts[2].to_int())
				event = motion
	if event != null:
		event.device = -1
	return event


static func _encode_all(events: Array[InputEvent]) -> PackedStringArray:
	var codes := PackedStringArray()
	for ev: InputEvent in events:
		codes.append(encode_event(ev))
	return codes


static func _set_events(action: StringName, device: StringName, events: Array[InputEvent]) -> void:
	if not InputMap.has_action(action):
		return
	for ev: InputEvent in get_events(action, device):
		InputMap.action_erase_event(action, ev)
	for ev: InputEvent in events:
		InputMap.action_add_event(action, ev)


# --- Applying ---------------------------------------------------------------

func _sanitize(key: StringName, value: Variant) -> Variant:
	if CHOICES.has(key):
		return value if CHOICES[key].has(value) else DEFAULTS[key][1]
	if RANGES.has(key):
		var clamped: float = clampf(float(value), RANGES[key][0], RANGES[key][1])
		return roundi(clamped) if key in [&"aim_assist", &"impact_feel", &"render_scale"] or VOLUME_BUSES.has(key) else clamped
	return bool(value)


func _apply(key: StringName) -> void:
	if CONTROL_KEYS.has(key):
		_apply_controls(key, _values[key])
	if VOLUME_BUSES.has(key):
		_apply_volume(key, _values[key])
	if TUNE_FIELDS.has(key):
		var scale: float = TUNE_SCALES.get(key, 1.0)
		Tune.data.set(TUNE_FIELDS[key], _values[key] / scale)
		_apply_camera(key)
	_apply_gameplay(key, _values[key])
	_apply_video(key, _values[key])


## Gameplay toggles that the gore and damage number code reads from `Tune.data`.
func _apply_gameplay(key: StringName, value: Variant) -> void:
	match key:
		&"gore":
			Tune.data.gore_enabled = bool(value)
		&"damage_numbers":
			Tune.data.damage_numbers_enabled = bool(value)
		&"damage_number_size":
			Tune.data.damage_numbers_scale = DAMAGE_NUMBER_SCALES.get(value, 1.0)


func _apply_controls(key: StringName, value: Variant) -> void:
	var tune := Tune.data
	match key:
		&"invert_y":
			tune.look_invert_y = bool(value)
		&"deadzone_inner":
			tune.look_stick_deadzone_inner = float(value)
		&"deadzone_outer":
			tune.look_stick_deadzone_outer = float(value)
		&"aim_assist":
			tune.aim_assist_strength = float(value) / 100.0
		&"vibration":
			tune.vibration_strength = 1.0 if bool(value) else 0.0
		&"response_curve":
			tune.look_stick_curve = CHOICES[key].find(value)


func _from_tune(key: StringName, value: float) -> Variant:
	return roundi(value * TUNE_SCALES[key]) if TUNE_SCALES.has(key) else value


func _apply_camera(key: StringName) -> void:
	if key != &"fov":
		return
	var tree := Engine.get_main_loop() as SceneTree
	var camera: Camera3D = tree.root.get_camera_3d() if tree != null else null
	if camera != null:
		camera.fov = Tune.data.player_fov_deg


## Sets the bus for a volume key (0-100). A missing bus is skipped; 0 mutes.
func _apply_volume(key: StringName, percent: Variant) -> void:
	var bus: int = AudioServer.get_bus_index(VOLUME_BUSES[key])
	if bus == -1:
		return
	var linear: float = float(percent) / 100.0
	AudioServer.set_bus_mute(bus, linear <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(linear))


# --- Video ------------------------------------------------------------------

func _apply_video(key: StringName, value: Variant) -> void:
	match key:
		&"window_mode":
			applied_window_mode = WINDOW_MODES.get(value, DisplayServer.WINDOW_MODE_WINDOWED)
			if not OS.has_feature("web"):
				DisplayServer.window_set_mode(applied_window_mode)
		&"render_scale":
			var tree := Engine.get_main_loop() as SceneTree
			if tree != null and tree.root != null:
				tree.root.scaling_3d_scale = float(value) / 100.0
				# FSR keeps the ink lines crisp when upscaling; bilinear smears them (#2140).
				if RenderingServer.get_current_rendering_method() != "gl_compatibility":
					tree.root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if float(value) < 100.0 \
							else Viewport.SCALING_3D_MODE_BILINEAR
		&"vsync":
			applied_vsync_mode = DisplayServer.VSYNC_ENABLED if bool(value) else DisplayServer.VSYNC_DISABLED
			if not OS.has_feature("web"):
				DisplayServer.window_set_vsync_mode(applied_vsync_mode)
		&"max_fps":
			Engine.max_fps = int(value)
		&"brightness", &"quality":
			_hook_tree()
			_apply_scene_video()


## Applies brightness and quality to everything in the running scene.
func _apply_scene_video() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	_apply_scene_node(tree.root)


func _apply_scene_node(node: Node) -> void:
	if node is WorldEnvironment:
		apply_brightness_to(node as WorldEnvironment)
		apply_quality_to_compositor((node as WorldEnvironment).compositor)
	elif node is Light3D:
		apply_quality_to(node as Light3D)
	elif node is Camera3D:
		apply_quality_to_compositor((node as Camera3D).compositor)
	else:
		apply_quality_to_vfx(node)
	for child: Node in node.get_children():
		_apply_scene_node(child)


## Scales the environment's own brightness by the setting; 1.0 gives the scene back untouched.
func apply_brightness_to(world: WorldEnvironment) -> void:
	var env: Environment = world.environment
	if env == null:
		return
	if not env.has_meta(META_BRIGHTNESS):
		env.set_meta(META_BRIGHTNESS, [env.adjustment_enabled, env.adjustment_brightness])
	var base: Array = env.get_meta(META_BRIGHTNESS)
	var factor: float = float(get_value(&"brightness"))
	if is_equal_approx(factor, 1.0):
		env.adjustment_enabled = base[0]
		env.adjustment_brightness = base[1]
	else:
		env.adjustment_enabled = true
		env.adjustment_brightness = base[1] * factor


## Low quality turns the light's shadows off; high gives back what the scene had.
func apply_quality_to(light: Light3D) -> void:
	if not light.has_meta(META_SHADOW):
		light.set_meta(META_SHADOW, light.shadow_enabled)
	light.shadow_enabled = bool(light.get_meta(META_SHADOW)) and get_value(&"quality") != "low"


## Low quality cheapens an explosion, gore or gunfire effect; high gives back what it had.
func apply_quality_to_vfx(node: Node) -> void:
	if not (node is ExplosionVfx or node is GoreVfx or node is GunfireVfx):
		return
	if not node.has_meta(META_LOW_QUALITY):
		node.set_meta(META_LOW_QUALITY, node.get(&"low_quality"))
	node.set(&"low_quality", bool(node.get_meta(META_LOW_QUALITY)) or get_value(&"quality") == "low")


## Low quality switches the comic grain pass off and the outline to its cheap preset (the outline
## stays on, so the comic look reads); high gives the compositor back as the scene had it.
func apply_quality_to_compositor(compositor: Compositor) -> void:
	if compositor == null:
		return
	var low: bool = get_value(&"quality") == "low"
	for effect: CompositorEffect in compositor.compositor_effects:
		if effect == null:
			continue
		if effect is CompositorComicGrain:
			var grain := effect as CompositorComicGrain
			if not grain.has_meta(META_COMIC):
				grain.set_meta(META_COMIC, grain.grain_enabled)
			grain.grain_enabled = bool(grain.get_meta(META_COMIC)) and not low
		elif effect is CompositorComicOutline:
			var outline := effect as CompositorComicOutline
			if not outline.has_meta(META_COMIC):
				outline.set_meta(META_COMIC, outline.quality_preset)
			outline.quality_preset = CompositorComicOutline.QualityPreset.LOW_ROBERTS_CROSS if low \
					else int(outline.get_meta(META_COMIC))


func _hook_tree() -> void:
	if _tree_hooked:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_tree_hooked = true
	tree.node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		# The environment resource may be assigned after the node enters the tree.
		(func() -> void:
			if is_instance_valid(node):
				apply_brightness_to(node as WorldEnvironment)
				apply_quality_to_compositor((node as WorldEnvironment).compositor)).call_deferred()
	elif node is Light3D:
		apply_quality_to(node as Light3D)
	elif node is Camera3D:
		apply_quality_to_compositor((node as Camera3D).compositor)
	else:
		apply_quality_to_vfx(node)
