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
## Our sections are prefixed: the file may hold other sections, which save() keeps.
const SECTION_PREFIX := "options."
const KBM := &"kbm"
const PAD := &"pad"

## key -> [section, default]. A null default is read from `Tune.data` (TUNE_FIELDS).
const DEFAULTS: Dictionary = {
	&"mouse_sensitivity": ["controls", null],
	&"invert_y": ["controls", false],
	&"stick_look_speed": ["controls", null],
	&"response_curve": ["controls", "linear"],
	&"deadzone_inner": ["controls", 0.15],
	&"deadzone_outer": ["controls", 0.05],
	&"aim_assist": ["controls", 50],
	&"vibration": ["controls", true],
	&"gore": ["gameplay", true],
	&"damage_numbers": ["gameplay", true],
	&"damage_number_size": ["gameplay", "m"],
	&"story_captions": ["gameplay", true],
	&"speedrun_timer_enabled": ["gameplay", false],
	&"reduce_flashing": ["gameplay", false],
	&"impact_feel": ["gameplay", null],
	&"fov": ["video", null],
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
}
const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right",
	&"look_up", &"look_down", &"look_left", &"look_right",
	&"jump", &"fire", &"reload", &"mode_next", &"mode_prev",
	&"mode_pistol", &"mode_rifle", &"mode_volley",
	&"parry", &"grapple", &"satchel", &"rage", &"dash", &"pause",
]

static var _shared: Settings

var path: String
var _values: Dictionary = {}
var _tune_defaults: Dictionary = {}


static func shared() -> Settings:
	if _shared == null:
		var headless: bool = DisplayServer.get_name() == "headless"
		# Headless runs (tests) must never touch the player's own file.
		if headless and FileAccess.file_exists(HEADLESS_PATH):
			DirAccess.remove_absolute(HEADLESS_PATH)
		_shared = Settings.new(HEADLESS_PATH if headless else PATH)
		_shared.load_and_apply()
	return _shared


func _init(file_path: String = PATH) -> void:
	path = file_path
	for key: StringName in TUNE_FIELDS:
		_tune_defaults[key] = Tune.data.get(TUNE_FIELDS[key])


func get_default(key: StringName) -> Variant:
	if TUNE_FIELDS.has(key):
		return _from_tune(key, _tune_defaults[key])
	return DEFAULTS[key][1]


func get_value(key: StringName) -> Variant:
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
	_values[key] = _sanitize(key, value)
	_apply(key)
	save()
	settings_changed.emit(key)


func reset_section(section: String) -> void:
	for key: StringName in DEFAULTS:
		if DEFAULTS[key][0] != section:
			continue
		_values.erase(key)
		if VOLUME_BUSES.has(key):
			_apply_volume(key, DEFAULTS[key][1])
		if TUNE_FIELDS.has(key):
			Tune.data.set(TUNE_FIELDS[key], _tune_defaults[key])
			_apply_camera(key)
		_apply_gameplay(key, DEFAULTS[key][1])
		if CONTROL_KEYS.has(key):
			_apply_controls(key, DEFAULTS[key][1])
		settings_changed.emit(key)
	save()


func load_and_apply() -> void:
	# At game start only Master exists; saved volumes need their buses first.
	AudioBuses.ensure_loaded()
	_values.clear()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for key: StringName in DEFAULTS:
		var section: String = SECTION_PREFIX + DEFAULTS[key][0]
		if cfg.has_section_key(section, key):
			_values[key] = _sanitize(key, cfg.get_value(section, key))
			_apply(key)
	for action: StringName in ACTIONS:
		for device: StringName in [KBM, PAD]:
			var entry := "%s/%s" % [action, device]
			if cfg.has_section_key(SECTION_PREFIX + "bindings", entry):
				var events: Array[InputEvent] = []
				for code: String in cfg.get_value(SECTION_PREFIX + "bindings", entry):
					var ev: InputEvent = decode_event(code)
					if ev != null:
						events.append(ev)
				_set_events(action, device, events)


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
	# Only bindings that differ from the project defaults, so new defaults reach players.
	for action: StringName in ACTIONS:
		for device: StringName in [KBM, PAD]:
			var now: PackedStringArray = _encode_all(get_events(action, device))
			if now != _encode_all(default_events(action, device)):
				cfg.set_value(SECTION_PREFIX + "bindings", "%s/%s" % [action, device], now)
	return cfg.save(path)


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


## Other actions already using this input.
func find_conflicts(action: StringName, event: InputEvent) -> Array[StringName]:
	var code: String = encode_event(event)
	var clashes: Array[StringName] = []
	for other: StringName in ACTIONS:
		if other != action and _encode_all(get_events(other, device_of(event))).has(code):
			clashes.append(other)
	return clashes


## Binds `event` to `action` (replacing that device's bindings). Actions that already
## used it get `action`'s old bindings in its place, so nothing is left unbound.
func rebind(action: StringName, event: InputEvent) -> void:
	var device: StringName = device_of(event)
	var clean: InputEvent = decode_event(encode_event(event))
	if clean == null:
		return
	var old: Array[InputEvent] = get_events(action, device)
	var code: String = encode_event(clean)
	for other: StringName in find_conflicts(action, clean):
		var kept: Array[InputEvent] = []
		for ev: InputEvent in get_events(other, device):
			if encode_event(ev) != code:
				kept.append(ev)
		if kept.is_empty():
			kept = old
		_set_events(other, device, kept)
	_set_events(action, device, [clean])
	save()
	settings_changed.emit(BINDINGS_KEY)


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
		return roundi(clamped) if key in [&"aim_assist", &"impact_feel"] or VOLUME_BUSES.has(key) else clamped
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
