extends Control
## The Codex's GEAR page (#2299): the grapple, Volley gun, satchel and Rage, each with the live demo
## and text that used to stop the game on pickup. The rows go in `rows`, a column of the Codex's list
## side; this control is the demo and words. A tool not met yet is shut.

const Catalog := preload("res://ui/tutorials/demo_catalog.gd")
const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const ProgressScript := preload("res://player/progress.gd")
## Loaded when the page is built: a preload would loop back through the player into the HUD.
const DEMO_PATH := "res://ui/tutorials/demo_player.tscn"
const Theme_ := preload("res://ui/kit/deadpump_theme.tres")

const ITEMS: Array[StringName] = [&"grapple", &"volley", &"satchel", &"rage"]
const NOT_MET := "NOT FOUND YET"
const DEMO_AT := Rect2(372.0, 100.0, 704.0, 396.0)

## Replaceable for tests; defaults to the shared save.
var progress: ProgressScript
## The column of row buttons; the Codex puts it in its list side.
var rows := VBoxContainer.new()

var _shown: StringName = &""
var _demo: DemoPlayer
var _name: PlateLabel
var _text: Label
var _keys: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override(&"separation", 10)
	for i: int in ITEMS.size():
		var row := MetalPlate.new()
		row.name = String(ITEMS[i])
		row.custom_minimum_size = Vector2(0, 58)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override(&"font_size", 22)
		row.seed = 60 + i
		row.slant_deg = [-1.0, 0.8, -0.6, 1.2][i]
		row.focus_entered.connect(select.bind(ITEMS[i]))
		row.pressed.connect(select.bind(ITEMS[i]))
		rows.add_child(row)
	_demo = (load(DEMO_PATH) as PackedScene).instantiate()
	_demo.position = DEMO_AT.position
	_demo.size = DEMO_AT.size
	_demo.custom_minimum_size = DEMO_AT.size
	add_child(_demo)
	_name = PlateLabel.new()
	_name.position = Vector2(DEMO_AT.position.x, DEMO_AT.end.y + 14.0)
	_name.kind = "enamel"
	_name.seed = 4
	_name.add_theme_font_size_override(&"font_size", 32)
	add_child(_name)
	_text = _line(DEMO_AT.end.y + 92.0, 20, &"Body")
	_keys = _line(DEMO_AT.end.y + 154.0, 22, &"Heading")


## Names and shuts the rows, and shows the first one found. The rows take the focus.
func refresh() -> void:
	for i: int in ITEMS.size():
		var met: bool = has_met(ITEMS[i])
		var row: MetalPlate = rows.get_child(i)
		row.text = String(Catalog.entry(ITEMS[i])["title"]).to_upper() if met else NOT_MET
		row.kind = "steel" if met else "shut"
	_shown = &""
	var first: int = 0
	for i: int in ITEMS.size():
		if has_met(ITEMS[i]):
			first = i
			break
	(rows.get_child(first) as Button).grab_focus()
	select(ITEMS[first])


func has_met(item: StringName) -> bool:
	var save: ProgressScript = progress if progress != null else ProgressScript.shared()
	if save.has_shown_tool(item) or ToolUnlocks.earned_tools(save as Progress).has(item):
		return true
	return item == &"rage" and (save.has_shown_hint(&"rage_used") or save.is_completed(&"level_1"))


func select(id: StringName) -> void:
	if id == _shown:
		return
	_shown = id
	var met: bool = has_met(id)
	var entry: Dictionary = Catalog.entry(id)
	_name.text = String(entry["title"]).to_upper() if met else "???"
	_name.reset_size()
	_text.text = String(entry["text"]) if met else "Not found yet."
	var parts: PackedStringArray = []
	var pad: bool = InputGlyphsScript.using_gamepad(get_tree())
	for key: Array in entry["keys"]:
		parts.append("[%s] %s" % [InputGlyphsScript.get_action_label(key[0], pad), key[1]])
	_keys.text = "   ".join(parts) if met else ""
	if met:
		_demo.play(id)
	else:
		_demo.stop()


func stop() -> void:
	_demo.stop()
	_shown = &""


func selected() -> StringName:
	return _shown


func demo() -> DemoPlayer:
	return _demo


func body_text() -> String:
	return _text.text


func keys_text() -> String:
	return _keys.text


func _line(y: float, font_size: int, variation: StringName) -> Label:
	var label := Label.new()
	label.theme = Theme_
	label.theme_type_variation = variation
	label.add_theme_font_size_override(&"font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = Vector2(DEMO_AT.position.x, y)
	label.size = Vector2(DEMO_AT.size.x, 0.0)
	label.custom_minimum_size = Vector2(DEMO_AT.size.x, 0.0)
	add_child(label)
	return label
