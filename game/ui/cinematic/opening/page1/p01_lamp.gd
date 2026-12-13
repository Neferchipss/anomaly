extends "res://ui/cinematic/opening/page1/opening_panel.gd"
## Panel 1: flat on your back. A round lamp, a black silhouette leaning in with a clipboard.
## The eyelids open; the pen moves; he never looks at you.

const EYELIDS := "shader_type canvas_item;
uniform float open = 0.0;
void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float lid = open * 0.95 * (1.0 - 0.35 * x * x);
	float y = abs(UV.y - 0.48) * 1.25;
	float cover = smoothstep(lid - 0.05, lid + 0.02, y);
	float vignette = smoothstep(0.75, 1.35, length(vec2(x, (UV.y - 0.5) * 2.0)));
	COLOR = vec4(0.0, 0.0, 0.0, max(cover, vignette * 0.85));
}"

var _lids: ShaderMaterial
var _pen_hand: Node3D
var _man: Node3D


func _build() -> void:
	length_s = 5.0
	_cam_base = Transform3D.IDENTITY
	shot.fov = 50.0

	# Rusty ribs of the dead machine across the ceiling, far behind the lamp.
	var rust := comic(Color("7a4a34"))
	for i: int in 4:
		torus(self, 2.6 + i * 0.95, 2.85 + i * 0.95, rust, Vector3(-0.4, -2.2, -5.0 - i * 0.3), Vector3(90, 0, 0))
	box(self, Vector3(14, 9, 0.2), comic(Color("2b2426")), Vector3(0, 0, -6.6))
	spot(self, Vector3(3.4, 2.6, -1.6), Vector3(-0.6, 0.2, -6.0), Color("c8d8e8"), 1.6, 50.0, 12.0)

	_build_lamp(Vector3(0.12, 0.22, -3.1))
	_build_man()
	_build_clipboard()

	var layer := CanvasLayer.new()
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = EYELIDS
	_lids = ShaderMaterial.new()
	_lids.shader = shader
	rect.material = _lids
	layer.add_child(rect)


func _build_lamp(at: Vector3) -> void:
	var lamp := node(self, at, "Lamp")
	var steel := comic(Color("6d7072"), false, 0.8)
	torus(lamp, 0.93, 1.1, steel, Vector3.ZERO, Vector3(90, 0, 0))
	cylinder(lamp, 0.95, 0.05, flat(Color("efe6d0")), Vector3(0, 0, -0.08), Vector3(90, 0, 0))
	torus(lamp, 0.6, 0.635, flat(Color("8d8270")), Vector3.ZERO, Vector3(90, 0, 0))
	for i: int in 7:
		var a := TAU * float(i) / 7.0
		var p := Vector3(cos(a), sin(a), 0.0) * 0.42
		cylinder(lamp, 0.15, 0.04, flat(Color("fffdf2")), p, Vector3(90, 0, 0))
		torus(lamp, 0.15, 0.175, flat(Color("8d8270")), p + Vector3(0, 0, 0.03), Vector3(90, 0, 0))
	cylinder(lamp, 0.16, 0.05, flat(Color("fffdf2")), Vector3.ZERO, Vector3(90, 0, 0))
	# Swing arm.
	limb(lamp, Vector3(0.8, 0.65, -0.05), Vector3(2.1, 1.3, -0.3), 0.07, steel)
	ball(lamp, 0.12, steel, Vector3(0.82, 0.66, -0.05))
	spot(lamp, Vector3(0.9, 0.8, 1.6), Vector3(0, 0, -0.1), Color.WHITE, 1.2, 40.0, 5.0, false)


func _build_man() -> void:
	_man = node(self, Vector3(0, 0, -2.0), "Man")
	var black := flat(Color("050405"))
	# Long coat shoulder rising from the lower left, head bowed over the clipboard.
	slab(_man, smooth(PackedVector2Array([
		Vector2(-2.3, -1.3), Vector2(-2.3, 0.02), Vector2(-1.78, 0.28), Vector2(-1.22, 0.34),
		Vector2(-0.98, 0.25), Vector2(-0.86, 0.34), Vector2(-0.80, 0.26), Vector2(-0.55, 0.28),
		Vector2(-0.45, 0.05), Vector2(-0.20, -0.22), Vector2(0.06, -0.55), Vector2(0.18, -0.95),
		Vector2(0.20, -1.3)])), 0.04, black)
	var head := node(_man, Vector3(-0.66, 0.50, 0.01), "Head")
	slab(head, smooth(PackedVector2Array([
		Vector2(-0.20, -0.26), Vector2(-0.31, -0.06), Vector2(-0.30, 0.17), Vector2(-0.17, 0.33),
		Vector2(0.04, 0.38), Vector2(0.23, 0.30), Vector2(0.32, 0.14), Vector2(0.33, 0.01),
		Vector2(0.40, -0.10), Vector2(0.33, -0.14), Vector2(0.31, -0.25), Vector2(0.18, -0.31),
		Vector2(0.03, -0.28)])), 0.04, black)
	head.rotation_degrees = Vector3(0, 0, -20)
	# A cold rim where the lamp catches the coat and crown.
	var rim := flat(Color("cfd6da"))
	for seg: PackedVector2Array in [
			PackedVector2Array([Vector2(-2.3, 0.02), Vector2(-1.78, 0.28), Vector2(-1.22, 0.34), Vector2(-0.98, 0.25)]),
			PackedVector2Array([Vector2(-0.55, 0.28), Vector2(-0.45, 0.05), Vector2(-0.20, -0.22), Vector2(0.06, -0.55), Vector2(0.18, -0.95)])]:
		var line := smooth(seg, false)
		for i: int in line.size() - 1:
			limb(_man, Vector3(line[i].x, line[i].y, 0.01), Vector3(line[i + 1].x, line[i + 1].y, 0.01), 0.006, rim)


func _build_clipboard() -> void:
	var board := node(self, Vector3(0.36, -0.40, -1.9), "Clipboard")
	board.scale = Vector3.ONE * 0.86
	board.rotation_degrees = Vector3(-14, -12, 9)
	box(board, Vector3(0.66, 0.82, 0.03), comic(Color("5a3d28")))
	box(board, Vector3(0.58, 0.72, 0.01), comic(Color("e8e0cc"), false), Vector3(0, -0.02, 0.022))
	box(board, Vector3(0.22, 0.07, 0.04), comic(Color("8a8d90"), false, 1.0), Vector3(0, 0.40, 0.04))
	var ink := flat(Color("2a2426"))
	for i: int in 9:
		var w := 0.44 if i % 3 != 2 else 0.30
		box(board, Vector3(w, 0.010, 0.004), ink, Vector3(-0.22 + w * 0.5, 0.25 - i * 0.065, 0.030))
	spot(self, Vector3(1.6, 0.6, -0.5), Vector3(0.36, -0.40, -1.9), Color("fff2dc"), 1.5, 26.0, 4.0)

	_pen_hand = node(board, Vector3(0.05, -0.20, 0.07), "PenHand")
	var black := flat(Color("070506"))
	limb(_pen_hand, Vector3(0.015, 0.02, 0.01), Vector3(0.12, 0.17, 0.05), 0.012, black)
	ball(_pen_hand, 0.085, black, Vector3(0.14, 0.03, 0.02), Vector3(1.15, 0.85, 0.6))
	limb(_pen_hand, Vector3(0.13, 0.07, 0.03), Vector3(0.03, 0.06, 0.05), 0.026, black)
	limb(_pen_hand, Vector3(0.12, 0.02, 0.03), Vector3(0.05, 0.035, 0.05), 0.026, black)
	limb(_pen_hand, Vector3(0.18, -0.02, 0.0), Vector3(0.62, -0.30, -0.02), 0.09, black)
	# The other hand holds the board from the left.
	limb(board, Vector3(-0.62, -0.20, -0.02), Vector3(-0.35, -0.18, 0.02), 0.08, black)
	limb(board, Vector3(-0.35, -0.12, 0.05), Vector3(-0.26, -0.11, 0.05), 0.028, black)
	limb(board, Vector3(-0.35, -0.20, 0.05), Vector3(-0.25, -0.20, 0.05), 0.028, black)


func _camera_at(time: float) -> Transform3D:
	var push := ease_io(0.0, length_s, time)
	return look(Vector3(0.0, 0.0, -0.22 * push), Vector3(0.02 * push, 0.0, -3.0), deg_to_rad(-1.5 * push))


func _pose(time: float) -> void:
	# Open, one heavy blink, then stay open.
	var open := 0.07 + ease_io(0.15, 0.9, time) * 0.48 - ease_io(1.0, 1.25, time) * 0.45 + ease_io(1.35, 2.1, time) * 1.0
	_lids.set_shader_parameter(&"open", open)
	var writing := ease_io(1.6, 1.9, time)
	_pen_hand.position = Vector3(
		-0.14 + fmod(time * 0.11, 0.16) + sin(time * 17.0) * 0.012 * writing,
		-0.20 - floorf(time * 0.11 / 0.16) * 0.065 + sin(time * 23.0) * 0.007 * writing, 0.07)
	_man.position.x = 0.10 * ease_io(0.0, 3.0, time)
	_man.position.y = sin(time * 1.4) * 0.008
