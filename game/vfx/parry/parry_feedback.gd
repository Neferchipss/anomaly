class_name ParryFeedback
extends CanvasLayer
## A parry feels big (#746): a 2-frame bone-white screen-edge flash, a "CLANG!" comic word at the
## attacker, a "+FULL" pop by the ammo count when the parry refilled the magazine, and camera trauma.
## Listens only to `Events.parry_succeeded` and `Events.ammo_changed`. Bone-white, never cyan
## (cyan is reserved for parryable attacks).

const SettingsScript := preload("res://ui/options/settings.gd")
const BONE := Color("f4efe2")
const INK := Color("141012")
const FLASH_FRAMES := 2
const CLANG_S := 0.4
const FULL_S := 0.6
const EDGE_FRACTION := 0.12

var _flash: Control
var _words: Control
var _full: Label
var _flash_frames_left: int = 0
var _full_left: float = 0.0
var _clang_labels: Array[Label] = []
var _clang_lives: Array[float] = []
var _mags: Dictionary = {}
var _mag_rose_frame: int = -1


func _ready() -> void:
	layer = 5
	_flash = Control.new()
	_flash.name = "Flash"
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.visible = false
	_flash.draw.connect(_draw_flash)
	add_child(_flash)
	_words = Control.new()
	_words.name = "Words"
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_words)
	_full = _make_label("+FULL", 40)
	_full.name = "PlusFull"
	_full.visible = false
	_full.anchor_left = 1.0
	_full.anchor_right = 1.0
	_full.anchor_top = 1.0
	_full.anchor_bottom = 1.0
	_full.offset_left = -276.0
	_full.offset_right = -36.0
	_full.offset_top = -190.0
	_full.offset_bottom = -138.0
	_full.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_full)
	set_process(false)
	Events.ammo_changed.connect(_on_ammo_changed)
	Events.parry_succeeded.connect(_on_parry_succeeded)


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", BONE)
	label.add_theme_color_override(&"font_outline_color", INK)
	label.add_theme_constant_override(&"outline_size", maxi(4, font_size / 6))
	return label


func flash_visible() -> bool:
	return _flash.visible


func clang_count() -> int:
	return _clang_labels.size()


func clang_label(index: int) -> Label:
	return _clang_labels[index]


func full_visible() -> bool:
	return _full.visible


func flash_enabled() -> bool:
	return Tune.data.parry_flash_enabled and SettingsScript.shared().get_value(&"reduce_flashing") != true


func _on_ammo_changed(mode: StringName, in_mag: int, _reserve: int) -> void:
	if in_mag > int(_mags.get(mode, in_mag)):
		_mag_rose_frame = Engine.get_process_frames()
	_mags[mode] = in_mag


func _on_parry_succeeded(attacker: Node) -> void:
	if flash_enabled():
		_flash_frames_left = FLASH_FRAMES
		_flash.visible = true
		_flash.queue_redraw()
	_spawn_clang(attacker)
	if _mag_rose_frame == Engine.get_process_frames():
		_full.visible = true
		_full_left = FULL_S
	for node: Node in get_tree().get_nodes_in_group(&"camera_feel"):
		if node.has_method(&"add_trauma"):
			node.call(&"add_trauma", Tune.data.parry_trauma)
	set_process(true)


func _spawn_clang(attacker: Node) -> void:
	var label: Label = _make_label("CLANG!", 72)
	label.rotation = deg_to_rad(-8.0)
	_words.add_child(label)
	var pos: Vector2 = get_viewport().get_visible_rect().size * 0.5 + Vector2(-120.0, -150.0)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and attacker is Node3D:
		var world: Vector3 = (attacker as Node3D).global_position + Vector3.UP
		if not cam.is_position_behind(world):
			pos = cam.unproject_position(world) - Vector2(120.0, 40.0)
	label.position = pos
	_clang_labels.append(label)
	_clang_lives.append(CLANG_S)


func _process(delta: float) -> void:
	step(delta)


## Advances the flash (in frames) and the words (in seconds).
func step(delta: float) -> void:
	if _flash_frames_left > 0:
		_flash_frames_left -= 1
		if _flash_frames_left == 0:
			_flash.visible = false
	var i: int = _clang_lives.size() - 1
	while i >= 0:
		_clang_lives[i] -= delta
		if _clang_lives[i] <= 0.0:
			_clang_labels[i].queue_free()
			_clang_labels.remove_at(i)
			_clang_lives.remove_at(i)
		else:
			_clang_labels[i].modulate.a = clampf(_clang_lives[i] / (CLANG_S * 0.5), 0.0, 1.0)
		i -= 1
	if _full_left > 0.0:
		_full_left -= delta
		if _full_left <= 0.0:
			_full.visible = false
	if _flash_frames_left == 0 and _clang_labels.is_empty() and _full_left <= 0.0:
		set_process(false)


func _draw_flash() -> void:
	var size: Vector2 = _flash.size
	var t: float = minf(size.x, size.y) * EDGE_FRACTION
	var c := Color(BONE.r, BONE.g, BONE.b, 0.9)
	_flash.draw_rect(Rect2(0, 0, size.x, t), c)
	_flash.draw_rect(Rect2(0, size.y - t, size.x, t), c)
	_flash.draw_rect(Rect2(0, t, t, size.y - 2.0 * t), c)
	_flash.draw_rect(Rect2(size.x - t, t, t, size.y - 2.0 * t), c)
