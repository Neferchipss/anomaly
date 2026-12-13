class_name SkillPointPrompt
extends CanvasLayer
## "+2 skill points: Upgrades in the pause menu" toast. Hears `Events.skill_point_awarded`,
## sits top-centre under the boss pips (clear of the crosshair, health, ammo and Rage), lasts ~3 s,
## stacks.
## A point earned mid-fight (a feat, a first Ledger Mark) waits until the tree opens again, so the
## prompt lands on the clear (DESIGN.md Progression, #1702).
## Nothing opens by itself.

const DESIGN_SIZE := Vector2(1280.0, 720.0)
const SHOW_S := 3.0
const FADE_S := 0.35
## Three rows under the boss pips end above the screen's middle third; a fourth would not.
const MAX_STACK := 3
const TOP_Y := 84.0
const INK := Color(0.078, 0.063, 0.071, 1)
const CREAM := Color(0.957, 0.925, 0.875, 1)
const MAGENTA := Color(0.722, 0.149, 0.353, 1)

var _root: Control
var _stack: VBoxContainer
## Amounts awarded while the tree was locked, shown in order when it opens.
var _held: Array[int] = []


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_child(_root)
	_stack = VBoxContainer.new()
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_theme_constant_override(&"separation", 8)
	_stack.alignment = BoxContainer.ALIGNMENT_BEGIN
	_stack.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(_stack)
	Events.skill_point_awarded.connect(_on_awarded)
	Events.skills_open_changed.connect(_on_skills_open_changed)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func active_count() -> int:
	return _stack.get_child_count() if _stack != null else 0


## Shows one prompt; it frees itself after `SHOW_S`.
func show_prompt(amount: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.149, 0.118, 0.137, 0.94)
	style.border_color = MAGENTA
	style.set_border_width_all(3)
	style.skew = Vector2(0.08, 0)
	style.shadow_color = INK
	style.shadow_offset = Vector2(4, 4)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override(&"panel", style)
	var label := Label.new()
	label.name = &"Text"
	label.text = prompt_text(amount)
	label.add_theme_font_size_override(&"font_size", 20)
	label.add_theme_color_override(&"font_color", CREAM)
	label.add_theme_color_override(&"font_outline_color", INK)
	label.add_theme_constant_override(&"outline_size", 5)
	panel.add_child(label)
	_stack.add_child(panel)
	while _stack.get_child_count() > MAX_STACK:
		var oldest: Node = _stack.get_child(0)
		_stack.remove_child(oldest)
		oldest.queue_free()
	var tween: Tween = panel.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_interval(SHOW_S - FADE_S)
	tween.tween_property(panel, ^"modulate:a", 0.0, FADE_S)
	tween.tween_callback(panel.queue_free)
	return panel


static func prompt_text(amount: int) -> String:
	return "+%d skill point%s: Upgrades in the pause menu" % [amount, "" if amount == 1 else "s"]


func _on_awarded(_source_id: StringName, amount: int) -> void:
	if amount <= 0:
		return
	UiSfx.play(&"skill_point_earned")
	if Skills.is_open():
		show_prompt(amount)
	else:
		_held.append(amount)


func _on_skills_open_changed(open: bool) -> void:
	if not open:
		return
	var held: Array[int] = _held.duplicate()
	_held.clear()
	for amount: int in held:
		show_prompt(amount)


func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor
	_stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_stack.position.y = TOP_Y
