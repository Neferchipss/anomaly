extends Node3D
## Live test-run proof scene for #269 (Multi-F `_passes_through` enemy weakpoint pass-through).
## Executes `test_multi_f_pass_through.gd` and `test_damage.gd` live and displays the real
## PASS/FAIL output beside a 3D visual cutaway of both hit rules (no colliders in the diorama).

const SUITES: Array[String] = [
	"res://tests/test_multi_f_pass_through.gd",
	"res://tests/test_damage.gd",
]

const INK := Color("#141012")
const PANEL_BG := Color(0.08, 0.07, 0.08, 0.94)
const CARD_BG := Color(0.13, 0.11, 0.12, 0.96)
const PAPER := Color("#f4ecd8")
const SAND := Color("#d2bb8d")
const AMBER := Color("#ffb21f")
const PASS_GREEN := Color("#9dff4a")
const FAIL_RED := Color("#ff2d3a")
const CYAN := Color("#36f0ff")

var _status_label: Label = null
var _summary_label: Label = null
var _lines_box: VBoxContainer = null


func _ready() -> void:
	_build_diorama_3d()
	_build_hud()
	_run_live_tests.call_deferred()


func _build_diorama_3d() -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#1b1719")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d8c8b0")
	environment.ambient_light_energy = 0.55
	env.environment = environment
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	sun.light_energy = 1.4
	add_child(sun)

	# Ground plane (visual only — no collider so live raycast tests stay isolated)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(22.0, 14.0)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#262023")
	floor_mat.roughness = 0.92
	plane.material = floor_mat
	floor_mesh.mesh = plane
	floor_mesh.position = Vector3(-1.5, 0.0, -2.5)
	add_child(floor_mesh)

	# Left subject: group `enemy` — translucent outer capsule + glowing amber weakpoint inside
	var enemy_root := Node3D.new()
	enemy_root.position = Vector3(-3.3, 1.15, -2.5)
	add_child(enemy_root)

	var enemy_body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.52
	cap.height = 1.9
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.75, 0.16, 0.18, 0.34)
	cap_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cap_mat.roughness = 0.35
	cap.material = cap_mat
	enemy_body.mesh = cap
	enemy_root.add_child(enemy_body)

	var enemy_wp := MeshInstance3D.new()
	var wp_sphere := SphereMesh.new()
	wp_sphere.radius = 0.23
	wp_sphere.height = 0.46
	var wp_mat := StandardMaterial3D.new()
	wp_mat.albedo_color = AMBER
	wp_mat.emission_enabled = true
	wp_mat.emission = AMBER
	wp_mat.emission_energy_multiplier = 2.6
	wp_sphere.material = wp_mat
	enemy_wp.mesh = wp_sphere
	enemy_wp.position = Vector3(0.0, 0.22, 0.0)
	enemy_root.add_child(enemy_wp)

	# Tracer piercing through the enemy capsule straight into the amber weakpoint
	var pass_beam := _make_beam(Vector3(-3.3, 1.37, 0.2), Vector3(-3.3, 1.37, -2.5), AMBER)
	add_child(pass_beam)

	var enemy_tag := _make_tag("group: enemy\npasses through -> WEAKPOINT (75)", Vector3(-3.3, 2.55, -2.5), AMBER)
	add_child(enemy_tag)

	# Right subject: plain target (not in `enemy`) — solid crimson body stops the shot
	var dummy_root := Node3D.new()
	dummy_root.position = Vector3(-1.05, 1.15, -2.5)
	add_child(dummy_root)

	var dummy_body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.9, 1.9, 0.55)
	var box_mat := StandardMaterial3D.new()
	box_mat.albedo_color = Color("#8c2a22")
	box_mat.roughness = 0.65
	box.material = box_mat
	dummy_body.mesh = box
	dummy_root.add_child(dummy_body)

	var dummy_wp := MeshInstance3D.new()
	var wp_top := SphereMesh.new()
	wp_top.radius = 0.17
	wp_top.height = 0.34
	wp_top.material = wp_mat
	dummy_wp.mesh = wp_top
	dummy_wp.position = Vector3(0.0, 1.18, 0.0)
	dummy_root.add_child(dummy_wp)

	# Impact mark on outer body face + tracer stopping there
	var stop_mark := MeshInstance3D.new()
	var stop_sphere := SphereMesh.new()
	stop_sphere.radius = 0.09
	stop_sphere.height = 0.18
	var stop_mat := StandardMaterial3D.new()
	stop_mat.albedo_color = CYAN
	stop_mat.emission_enabled = true
	stop_mat.emission = CYAN
	stop_mat.emission_energy_multiplier = 2.6
	stop_sphere.material = stop_mat
	stop_mark.mesh = stop_sphere
	stop_mark.position = Vector3(-1.05, 1.37, -2.2)
	add_child(stop_mark)

	var stop_beam := _make_beam(Vector3(-1.05, 1.37, 0.2), Vector3(-1.05, 1.37, -2.2), CYAN)
	add_child(stop_beam)

	var dummy_tag := _make_tag("plain target\nbody hit stops ray (30)", Vector3(-1.05, 2.78, -2.5), CYAN)
	add_child(dummy_tag)


func _make_beam(from_pos: Vector3, to_pos: Vector3, color: Color) -> MeshInstance3D:
	var length: float = from_pos.distance_to(to_pos)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.025
	cyl.height = length
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.4
	cyl.material = mat
	beam.mesh = cyl
	beam.position = (from_pos + to_pos) * 0.5
	beam.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	return beam


func _make_tag(text: String, pos: Vector3, color: Color) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 32
	lbl.outline_size = 9
	lbl.pixel_size = 0.0044
	lbl.modulate = color
	return lbl


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.44
	panel.anchor_top = 0.05
	panel.anchor_right = 0.98
	panel.anchor_bottom = 0.95
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = AMBER
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	panel.add_theme_stylebox_override(&"panel", style)
	layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 8)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "TASK #269 — LIVE GODOT TEST RUN"
	title.add_theme_font_size_override(&"font_size", 24)
	title.add_theme_color_override(&"font_color", AMBER)
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Multi-F _passes_through() — enemy weakpoint pass-through & target body hits"
	subtitle.add_theme_font_size_override(&"font_size", 14)
	subtitle.add_theme_color_override(&"font_color", SAND)
	vbox.add_child(subtitle)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 2.0)
	sep.color = Color(AMBER.r, AMBER.g, AMBER.b, 0.45)
	vbox.add_child(sep)

	_status_label = Label.new()
	_status_label.text = "Running tests..."
	_status_label.add_theme_font_size_override(&"font_size", 16)
	_status_label.add_theme_color_override(&"font_color", PAPER)
	vbox.add_child(_status_label)

	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = CARD_BG
	card_style.border_color = Color(PAPER.r, PAPER.g, PAPER.b, 0.2)
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(6)
	card_style.content_margin_left = 14
	card_style.content_margin_right = 14
	card_style.content_margin_top = 12
	card_style.content_margin_bottom = 12
	card.add_theme_stylebox_override(&"panel", card_style)
	vbox.add_child(card)

	_lines_box = VBoxContainer.new()
	_lines_box.add_theme_constant_override(&"separation", 5)
	card.add_child(_lines_box)

	_summary_label = Label.new()
	_summary_label.text = ""
	_summary_label.add_theme_font_size_override(&"font_size", 22)
	_summary_label.add_theme_color_override(&"font_color", PASS_GREEN)
	vbox.add_child(_summary_label)


func _run_live_tests() -> void:
	var prev_cam: Camera3D = get_viewport().get_camera_3d()
	var total: int = 0
	var failures: int = 0

	for path: String in SUITES:
		var rel_name: String = path.get_file()
		var script_res: Resource = load(path)
		if not (script_res is GDScript) or not (script_res as GDScript).can_instantiate():
			total += 1
			failures += 1
			_append_line("FAIL %s — could not load" % rel_name, false)
			continue

		var suite: Object = (script_res as GDScript).new()
		var method_names: Array[String] = []
		for info: Dictionary in suite.get_method_list():
			var mname: String = str(info.get("name", ""))
			if mname.begins_with("test_"):
				method_names.append(mname)
		method_names.sort()

		for mname: String in method_names:
			total += 1
			var failed_list: Variant = suite.get("_failed")
			if failed_list is Array:
				(failed_list as Array).clear()
			await suite.call(mname)
			failed_list = suite.get("_failed")
			if failed_list is Array and (failed_list as Array).is_empty():
				var msg: String = "PASS  %s::%s" % [rel_name, mname]
				print("[pass_through_proof] %s" % msg)
				_append_line(msg, true)
			else:
				failures += 1
				var reasons := PackedStringArray()
				if failed_list is Array:
					for item: Variant in (failed_list as Array):
						reasons.append(str(item))
				var msg: String = "FAIL  %s::%s — %s" % [rel_name, mname, "; ".join(reasons)]
				print("[pass_through_proof] %s" % msg)
				_append_line(msg, false)

	if prev_cam != null and is_instance_valid(prev_cam):
		prev_cam.current = true

	var passed: int = total - failures
	_status_label.text = "Executed %d live Godot 4.6.2 tests across 2 suites:" % total
	_summary_label.text = "%d/%d PASSED  %s" % [passed, total, "(ALL GREEN)" if failures == 0 else "(FAILURES)"]
	_summary_label.add_theme_color_override(&"font_color", PASS_GREEN if failures == 0 else FAIL_RED)
	print("[pass_through_proof] %d/%d passed" % [passed, total])


func _append_line(text: String, ok: bool) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.clip_text = false
	lbl.add_theme_font_size_override(&"font_size", 11)
	lbl.add_theme_color_override(&"font_color", PASS_GREEN if ok else FAIL_RED)
	_lines_box.add_child(lbl)
