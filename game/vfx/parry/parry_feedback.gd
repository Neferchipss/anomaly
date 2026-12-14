class_name ParryFeedback
extends CanvasLayer
## A parry feels big (#746, #2046). Normal: a cyan ink slash and chunky sparks at the contact point,
## "CLANG!", the enemy knocked off its line, "+FULL" when the magazine refilled, and camera trauma.
## Perfect (`Events.parry_perfect`, emitted just before `parry_succeeded`): a black and white impact
## panel with a cyan crack, a ring racing out, "PERFECT" (x2, x3 in a row) and a bigger knock.
## Timed in real seconds, so the hit-stop doesn't stretch it.

const SettingsScript := preload("res://ui/options/settings.gd")
const BONE := Color("f4efe2")
const INK := Color("141012")
const FLASH_FRAMES := 2
const CLANG_S := 0.4
const FULL_S := 0.6
const EDGE_FRACTION := 0.12
const CYAN := Color("36f0ff")
const PanelShader := preload("res://shaders/comic/canvas_vfx_parry_panel.gdshader")
## Dropped in by the orchestrator: a deep struck bell over the clang. Silent until it exists.
const PERFECT_SOUND := "res://audio/sfx/combat/sfx_combat_parry_perfect.ogg"
const SLASH_S := 0.22
const SPARKS := 16
const SLASH_DIR := Vector2(0.82, -0.57)
const RING_S := 0.3
const SLAM_S := 0.07
const KNOCK_META := &"parry_knock"
const PERFECT_TILT := -0.14

var _flash: Control
var _words: Control
var _full: Label
var _flash_frames_left: int = 0
var _full_left: float = 0.0
var _clang_labels: Array[Label] = []
var _clang_lives: Array[float] = []
var _mags: Dictionary = {}
var _mag_rose_frame: int = -1
var _panel: ColorRect
var _fx: Control
var _contact := Vector2.ZERO
var _slash_left: float = 0.0
var _panel_left: float = 0.0
var _ring_left: float = 0.0
var _soft_left: float = 0.0
var _perfect_next: bool = false
var _perfect_label: Label
var _perfect_age: float = 0.0
var _sound: AudioStreamPlayer


func _ready() -> void:
	layer = 5
	_panel = ColorRect.new()
	_panel.name = "ImpactPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = PanelShader
	_panel.material = material
	_panel.visible = false
	add_child(_panel)
	_fx = Control.new()
	_fx.name = "Fx"
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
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
	if ResourceLoader.exists(PERFECT_SOUND):
		_sound = AudioStreamPlayer.new()
		_sound.stream = load(PERFECT_SOUND)
		_sound.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		add_child(_sound)
	set_process(false)
	Events.parry_perfect.connect(_on_parry_perfect)
	Events.ammo_changed.connect(_on_ammo_changed)
	Events.parry_succeeded.connect(_on_parry_succeeded)


func _make_label(text: String, font_size: int) -> ComicWord:
	var label := ComicWord.new()
	label.text = text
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


func panel_visible() -> bool:
	return _panel.visible


func ring_visible() -> bool:
	return _ring_left > 0.0 and _panel_left <= 0.0


func soft_edge_visible() -> bool:
	return _soft_left > 0.0


func perfect_text() -> String:
	return _perfect_label.text if _perfect_label != null else ""


func flash_enabled() -> bool:
	return Tune.data.parry_flash_enabled and SettingsScript.shared().get_value(&"reduce_flashing") != true


func _on_ammo_changed(mode: StringName, in_mag: int, _reserve: int) -> void:
	if in_mag > int(_mags.get(mode, in_mag)):
		_mag_rose_frame = Engine.get_process_frames()
	_mags[mode] = in_mag


func _on_parry_succeeded(attacker: Node) -> void:
	var perfect: bool = _perfect_next
	_perfect_next = false
	if not perfect:
		_contact = _contact_point(attacker)
		_slash_left = SLASH_S
		if flash_enabled():
			_flash_frames_left = FLASH_FRAMES
			_flash.visible = true
			_flash.queue_redraw()
		_spawn_clang(attacker)
		_knock(attacker, Tune.data.parry_knock_m, false)
	if _mag_rose_frame == Engine.get_process_frames():
		_full.visible = true
		_full_left = FULL_S
	for node: Node in get_tree().get_nodes_in_group(&"camera_feel"):
		if node.has_method(&"add_trauma"):
			node.call(&"add_trauma", Tune.data.parry_trauma)
	set_process(true)


func _on_parry_perfect(attacker: Node) -> void:
	_perfect_next = true
	_contact = _contact_point(attacker)
	_slash_left = 0.0
	_ring_left = RING_S
	if flash_enabled():
		_panel_left = Tune.data.parry_perfect_panel_s
		var size: Vector2 = get_viewport().get_visible_rect().size
		(_panel.material as ShaderMaterial).set_shader_parameter(&"contact", _contact / size)
		_panel.visible = true
	else:
		_soft_left = RING_S
	var parry: Node = get_tree().get_first_node_in_group(&"parry_ability")
	_spawn_perfect(int(parry.get(&"perfect_streak")) if parry != null else 1)
	_knock(attacker, Tune.data.parry_perfect_knock_m, true)
	if _sound != null:
		_sound.play()
	_fx.queue_redraw()
	set_process(true)


## Where the arm and the blow meet: toward the attacker on screen, kept near the middle.
func _contact_point(attacker: Node) -> Vector2:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var centre: Vector2 = size * 0.5
	var point: Vector2 = centre + Vector2(-0.06, 0.03) * size
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and attacker is Node3D and (attacker as Node3D).is_inside_tree():
		var world: Vector3 = (attacker as Node3D).global_position + Vector3.UP
		if not cam.is_position_behind(world):
			point = centre.lerp(cam.unproject_position(world), 0.7)
	return point.clamp(centre - size * 0.2, centre + size * 0.2)


func _spawn_perfect(streak: int) -> void:
	if _perfect_label != null:
		_perfect_label.queue_free()
	var shown: int = maxi(streak, 1)
	var text: String = "PERFECT" if shown == 1 else "PERFECT x%d" % shown
	_perfect_label = _make_label(text, 88 + 24 * mini(shown - 1, 2))
	_perfect_label.name = "Perfect"
	(_perfect_label as ComicWord).burst_fill = INK
	(_perfect_label as ComicWord).burst_rim = CYAN
	_perfect_label.add_theme_color_override(&"font_color", CYAN)
	_perfect_label.add_theme_constant_override(&"outline_size", 22)
	_perfect_label.add_theme_color_override(&"font_shadow_color", INK)
	_perfect_label.add_theme_constant_override(&"shadow_offset_x", 9)
	_perfect_label.add_theme_constant_override(&"shadow_offset_y", 9)
	_perfect_label.add_theme_constant_override(&"shadow_outline_size", 22)
	_words.add_child(_perfect_label)
	var half: Vector2 = _perfect_label.get_minimum_size() * 0.5
	_perfect_label.pivot_offset = half
	_perfect_label.position = _contact - half + Vector2(0.0, -90.0)
	_perfect_label.rotation = PERFECT_TILT
	_perfect_label.scale = Vector2.ONE * 2.2
	_perfect_age = 0.0


## Shoves the attacker's model off its line and lets it come back; a perfect one also tips a
## staggered enemy further back (its own stagger code puts the rotation back).
func _knock(attacker: Node, metres: float, perfect: bool) -> void:
	if not attacker is Node3D or not (attacker as Node3D).is_inside_tree():
		return
	var body := attacker as Node3D
	var root: Node3D = null
	var found: Variant = body.get(&"_visual_root")
	if found is Node3D:
		root = found
	else:
		for path: NodePath in [^"Visual", ^"VisualRoot"]:
			if root == null:
				root = body.get_node_or_null(path) as Node3D
	if root == null:
		return
	var rest: Vector3 = root.position
	if root.has_meta(KNOCK_META):
		var running: Array = root.get_meta(KNOCK_META)
		(running[0] as Tween).kill()
		rest = running[1]
		root.position = rest
	var away: Vector3 = Vector3.FORWARD
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		away = body.global_position - cam.global_position
		away.y = 0.0
		away = away.normalized()
		away = (away + away.cross(Vector3.UP) * 0.8).normalized()
	var offset: Vector3 = body.global_basis.orthonormalized().inverse() * away * metres
	var tween: Tween = root.create_tween().set_ignore_time_scale(true)
	tween.tween_property(root, "position", rest + offset, 0.05).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.1 if perfect else 0.03)
	tween.tween_property(root, "position", rest, 0.22)
	tween.tween_callback(root.remove_meta.bind(KNOCK_META))
	root.set_meta(KNOCK_META, [tween, rest])
	if perfect and body.get(&"apply_stagger_root_tilt") == true and body.call(&"is_staggered"):
		root.rotation += Vector3(0.25, 0.0, 0.22)


func _spawn_clang(attacker: Node) -> void:
	var label: ComicWord = _make_label("CLANG!", 72)
	label.burst_fill = INK
	label.burst_rim = CYAN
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
	step(delta / maxf(Engine.time_scale, 0.001))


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
	_step_fx(delta)
	if _flash_frames_left == 0 and _clang_labels.is_empty() and _full_left <= 0.0 \
			and _slash_left <= 0.0 and _panel_left <= 0.0 and _ring_left <= 0.0 \
			and _soft_left <= 0.0 and _perfect_label == null:
		set_process(false)


func _step_fx(delta: float) -> void:
	_slash_left = maxf(_slash_left - delta, 0.0)
	_soft_left = maxf(_soft_left - delta, 0.0)
	if _panel_left > 0.0:
		_panel_left -= delta
		if _panel_left <= 0.00001:
			_panel_left = 0.0
			_panel.visible = false
	else:
		_ring_left = maxf(_ring_left - delta, 0.0)
	if _perfect_label != null:
		_perfect_age += delta
		var life: float = Tune.data.parry_perfect_word_s
		_perfect_label.scale = Vector2.ONE * lerpf(2.2, 1.0, clampf(_perfect_age / SLAM_S, 0.0, 1.0))
		_perfect_label.modulate.a = clampf((life - _perfect_age) / 0.12, 0.0, 1.0)
		if _perfect_age >= life:
			_perfect_label.queue_free()
			_perfect_label = null
	_fx.queue_redraw()


## The first 2 frames of a normal parry: the slash burns white-hot along its core.
func _draw_flash() -> void:
	_draw_blade(_flash, 1.0, 46.0, CYAN)
	_draw_blade(_flash, 0.8, 16.0, Color.WHITE)


## A tapered stroke through the contact point along the swing.
func _draw_blade(on: Control, length: float, width: float, colour: Color) -> void:
	if width < 1.0:
		return
	var reach: float = on.size.y * 0.42 * length
	var side: Vector2 = SLASH_DIR.orthogonal() * width * 0.5
	on.draw_colored_polygon(PackedVector2Array([
		_contact - SLASH_DIR * reach, _contact + side, _contact + SLASH_DIR * reach,
		_contact - side]), colour)


func _draw_fx() -> void:
	if _slash_left > 0.0:
		_draw_slash()
	if ring_visible():
		var k: float = 1.0 - _ring_left / RING_S
		var radius: float = lerpf(60.0, _fx.size.x * 0.6, ease(k, 0.5))
		_fx.draw_arc(_contact, radius, 0.0, TAU, 96, Color(INK, 1.0 - k), 14.0 * (1.0 - k) + 3.0)
		_fx.draw_arc(_contact, radius, 0.0, TAU, 96, Color(CYAN, 1.0 - k), 8.0 * (1.0 - k) + 2.0)
	if _soft_left > 0.0:
		var size: Vector2 = _fx.size
		var bands: int = 8
		var thick: float = minf(size.x, size.y) * EDGE_FRACTION / bands
		for i: int in bands:
			var alpha: float = 0.45 * (1.0 - float(i) / bands) * clampf(_soft_left / RING_S, 0.0, 1.0)
			var inset: float = thick * i
			_fx.draw_rect(Rect2(inset + thick * 0.5, inset + thick * 0.5,
					size.x - 2.0 * inset - thick, size.y - 2.0 * inset - thick),
					Color(CYAN, alpha), false, thick)


## The ink slash and its chunky sparks, fat diamonds flying out mostly along the swing.
func _draw_slash() -> void:
	var k: float = 1.0 - _slash_left / SLASH_S
	var thin: float = 1.0 - k * k
	_draw_blade(_fx, 1.05, 66.0 * thin, INK)
	_draw_blade(_fx, 1.0, 40.0 * thin, CYAN)
	for i: int in SPARKS:
		var angle: float = SLASH_DIR.angle() + sin(i * 12.9) * 1.4 + (PI if i % 4 == 0 else 0.0)
		var dir := Vector2.from_angle(angle)
		var at: Vector2 = _contact + dir * (40.0 + (170.0 + 90.0 * sin(i * 7.3)) * sqrt(k))
		var size: float = (17.0 + 7.0 * sin(i * 3.1)) * thin
		if size < 2.0:
			continue
		var side: Vector2 = dir.orthogonal() * size * 0.55
		_fx.draw_colored_polygon(PackedVector2Array([
			at - dir * size * 1.8, at + side, at + dir * size, at - side]), INK)
		_fx.draw_colored_polygon(PackedVector2Array([
			at - dir * size, at + side * 0.55, at + dir * size * 0.6, at - side * 0.55]),
				CYAN if i % 3 != 0 else BONE)
