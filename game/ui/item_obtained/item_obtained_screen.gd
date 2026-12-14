class_name ItemObtainedScreen
extends CanvasLayer
## A new tool arrives without stopping the game (#2299). On the first grapple, Volley gun or satchel
## of a save (`Progress.tools_shown`) time slows for about a second and a small scrap-metal plate
## slides in at the right with the name, the button and one line. The plate stays until the tool has
## been used once. Rage gets no plate: the Rage bar itself announces it, and while its prompt is up
## the lesson line stays quiet. The longer text and the demo live in the Codex (GEAR). Child of the
## HUD, which hides it under menus.

const Catalog := preload("res://ui/tutorials/demo_catalog.gd")
const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const InputDeviceScript := preload("res://ui/hud/input_device.gd")
const ProgressScript := preload("res://player/progress.gd")

const ITEMS: Array[StringName] = [&"grapple", &"volley", &"satchel"]
## One line each; the Codex has the full text.
const LINES: Dictionary[StringName, String] = {
	&"grapple": "Look at a ring and pull yourself in.",
	&"volley": "A wide blast, brutal up close.",
	&"satchel": "Throw it, then press again to blow it.",
}
const VERBS: Dictionary[StringName, String] = {
	&"grapple": "HOOK", &"volley": "SWITCH", &"satchel": "THROW",
}
const SLOW_SCALE := 0.35
const SLOW_S := 1.0
const SLIDE_S := 0.25
const PLATE_W := 272.0
const PLATE_X := 1280.0 - PLATE_W - 20.0
## Below the enemy counter, well above the satchel counter, far right of the crosshair.
const PLATE_Y := 196.0
const DESIGN_SIZE := Vector2(1280.0, 720.0)

## Replaceable for tests; defaults to the shared save.
var progress: ProgressScript
## The HUD's lesson prompt, which waits while `is_showing()`.
var lessons: Node

var _plates: Dictionary[StringName, PanelContainer] = {}
var _key_labels: Dictionary[StringName, Label] = {}
var _leaving: Array[PanelContainer] = []
var _gamepad: bool = false
var _slow_left: float = 0.0
## A satchel was thrown since its plate came up; the next blast is its use.
var _threw: bool = false
var _satchels: int = -1

@onready var _root: Control = %Root
@onready var _list: Control = %Plates


func _ready() -> void:
	Events.tool_unlocked.connect(_on_tool_unlocked)
	Events.grapple_started.connect(_on_grapple_started)
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.satchels_changed.connect(_on_satchels_changed)
	Events.explosion.connect(_on_explosion)
	Events.rage_changed.connect(_on_rage_changed)
	Events.player_died.connect(_end_slow)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func _exit_tree() -> void:
	_end_slow()


func _process(delta: float) -> void:
	step(delta / maxf(Engine.time_scale, 0.001))


## Advances the slow and the slides by `delta` real seconds; tests call it directly.
func step(delta: float) -> void:
	if _slow_left > 0.0:
		_slow_left -= delta
		if _slow_left <= 0.0:
			_end_slow()
	var move: float = delta / SLIDE_S * (PLATE_W + 40.0)
	var y: float = PLATE_Y
	for id: StringName in _plates:
		var plate: PanelContainer = _plates[id]
		plate.position = Vector2(move_toward(plate.position.x, PLATE_X, move), y)
		y += plate.size.y + 10.0
	for plate: PanelContainer in _leaving.duplicate():
		plate.position.x += move
		if plate.position.x >= DESIGN_SIZE.x:
			_leaving.erase(plate)
			plate.queue_free()


## True while the lesson line must stay quiet: a plate is up, or the Rage bar is asking.
func is_showing() -> bool:
	if not _plates.is_empty():
		return true
	return lessons != null and is_instance_valid(lessons) \
			and lessons.call(&"current_id") == &"rage"


## True while the lesson `lesson_id` must stay quiet (#2333): its own tool's plate is up, or it is the
## Rage lesson, which the Rage bar says itself. Other lessons (the dash) show beside an unused plate.
func covers(lesson_id: StringName) -> bool:
	return _plates.has(lesson_id) or lesson_id == &"rage"


## Tools whose plate is up.
func shown_items() -> Array[StringName]:
	return _plates.keys()


func is_slowing() -> bool:
	return _slow_left > 0.0


func plate_of(item: StringName) -> Control:
	return _plates.get(item)


## The name, key and line on `item`'s plate, joined; empty without a plate.
func plate_text(item: StringName) -> String:
	if not _plates.has(item):
		return ""
	var parts: PackedStringArray = []
	for label: Node in _plates[item].find_children("*", "Label", true, false):
		parts.append((label as Label).text)
	return " ".join(parts)


func set_gamepad(gamepad: bool) -> void:
	_gamepad = gamepad
	for id: StringName in _key_labels:
		_key_labels[id].text = _key_text(id)


func _on_tool_unlocked(tool: StringName) -> void:
	if tool == &"rage":
		_save().mark_tool_shown(tool)
		return
	if not ITEMS.has(tool) or _save().has_shown_tool(tool):
		return
	_save().mark_tool_shown(tool)
	if tool == &"satchel":
		_threw = false
	var device: Node = get_tree().get_first_node_in_group(InputDeviceScript.GROUP)
	if device != null:
		_gamepad = device.get(&"using_gamepad")
	_add_plate(tool)
	_begin_slow()


## The Rage bar's first full counts as meeting Rage (levels that start with it unlock nothing).
func _on_rage_changed(value: float) -> void:
	if value >= Tune.data.rage_max - 0.001:
		_save().mark_tool_shown(&"rage")


func _on_grapple_started(_point: Node3D) -> void:
	_used(&"grapple")


func _on_weapon_fired(mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	if mode == &"volley":
		_used(&"volley")


func _on_satchels_changed(count: int) -> void:
	if _plates.has(&"satchel") and _satchels > count:
		_threw = true
	_satchels = count


func _on_explosion(_origin: Vector3, _radius: float, _force: float, _source: Node) -> void:
	if _threw:
		_used(&"satchel")


func _used(item: StringName) -> void:
	if not _plates.has(item):
		return
	_leaving.append(_plates[item])
	_plates.erase(item)
	_key_labels.erase(item)


## Base scale, not the hit-stop stack: a hit-stop landing inside this second must not inherit it.
func _begin_slow() -> void:
	if Tune.data.impact_feel_intensity <= 0.0 or not is_equal_approx(Hurtbox.base_time_scale(), 1.0):
		return
	_slow_left = SLOW_S
	Hurtbox.set_base_scale(SLOW_SCALE)


func _end_slow() -> void:
	_slow_left = 0.0
	if is_equal_approx(Hurtbox.base_time_scale(), SLOW_SCALE):
		Hurtbox.set_base_scale(1.0)


func _add_plate(item: StringName) -> void:
	var plate := PanelContainer.new()
	plate.name = String(item)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.custom_minimum_size = Vector2(PLATE_W, 0)
	_list.add_child(plate)
	# a dark window behind the words: cream on bare enamel could not be read (#2299)
	HudPlate.behind(plate, &"steel", Vector4(22, 14, 20, 16), true, 6)
	var body := VBoxContainer.new()
	body.add_theme_constant_override(&"separation", 2)
	plate.add_child(body)
	body.add_child(_label(String(Catalog.entry(item)["title"]).to_upper(), PlateArt.STENCIL, 22))
	var key: Label = _label("", PlateArt.STENCIL, 17)
	_key_labels[item] = key
	_plates[item] = plate
	key.text = _key_text(item)
	body.add_child(key)
	var line: Label = _label(LINES[item], HudPlate.reading_font(), 14)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(PLATE_W - 44.0, 0)
	body.add_child(line)
	plate.size = plate.get_combined_minimum_size()
	plate.position = Vector2(DESIGN_SIZE.x, PLATE_Y)


func _label(text: String, font: Font, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", PlateArt.CREAM)
	return label


func _key_text(item: StringName) -> String:
	var action: StringName = Catalog.entry(item)["keys"][0][0]
	return "[%s] %s" % [InputGlyphsScript.get_action_label(action, _gamepad), VERBS[item]]


func _save() -> ProgressScript:
	return progress if progress != null else ProgressScript.shared()


func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	# The plates hug the window's right edge whatever its shape.
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor
	_list.position.x = view.x / factor - DESIGN_SIZE.x
