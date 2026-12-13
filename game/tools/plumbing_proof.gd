extends Node3D
## Live proof scene for Task #11: executes every test suite under `res://tests/`
## against the running `Events` / `Tune` autoloads and `InputMap`, and displays
## the real test output and live plumbing summary for `screenshot_rig.tscn`.

const TESTS_ROOT := "res://tests"


func _ready() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)

	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.10, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	layer.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	margin.add_child(vbox)

	var title: Label = Label.new()
	title.text = "DEADPUMP  //  TASK #11 SHARED PLUMBING — TEST SUITE OUTPUT"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 1.0))
	vbox.add_child(title)

	var status_label: Label = Label.new()
	status_label.text = "Running res://tests/**/test_*.gd ..."
	status_label.add_theme_font_size_override("font_size", 22)
	status_label.add_theme_color_override("font_color", Color(0.96, 0.78, 0.25, 1.0))
	vbox.add_child(status_label)

	var log_panel: PanelContainer = PanelContainer.new()
	var log_style: StyleBoxFlat = StyleBoxFlat.new()
	log_style.bg_color = Color(0.10, 0.12, 0.16, 1.0)
	log_style.border_color = Color(0.22, 0.28, 0.38, 1.0)
	log_style.set_border_width_all(2)
	log_style.set_corner_radius_all(8)
	log_style.set_content_margin_all(20)
	log_panel.add_theme_stylebox_override("panel", log_style)
	vbox.add_child(log_panel)

	var log_label: Label = Label.new()
	log_label.add_theme_font_size_override("font_size", 18)
	log_label.add_theme_color_override("font_color", Color(0.86, 0.93, 0.88, 1.0))
	log_panel.add_child(log_label)

	var summary_panel: PanelContainer = PanelContainer.new()
	var sum_style: StyleBoxFlat = StyleBoxFlat.new()
	sum_style.bg_color = Color(0.09, 0.11, 0.15, 1.0)
	sum_style.border_color = Color(0.22, 0.28, 0.38, 1.0)
	sum_style.set_border_width_all(2)
	sum_style.set_corner_radius_all(8)
	sum_style.set_content_margin_all(18)
	summary_panel.add_theme_stylebox_override("panel", sum_style)
	vbox.add_child(summary_panel)

	var summary_label: Label = Label.new()
	summary_label.add_theme_font_size_override("font_size", 16)
	summary_label.add_theme_color_override("font_color", Color(0.76, 0.84, 0.94, 1.0))
	summary_panel.add_child(summary_label)

	await _run_tests_and_display(status_label, log_label, summary_label)


func _run_tests_and_display(status_label: Label, log_label: Label, summary_label: Label) -> void:
	# Wait one frame so SceneTree.root finishes _ready() before suites attach test nodes to root.
	await get_tree().process_frame
	var test_files: Array[String] = []
	_collect_test_files(TESTS_ROOT, test_files)
	test_files.sort()

	var lines: PackedStringArray = PackedStringArray()
	var version_info: Dictionary = Engine.get_version_info()
	lines.append("Godot Engine v%s.%s.%s — res://tests/run_all.gd parity check" % [
		str(version_info.get("major", 4)),
		str(version_info.get("minor", 6)),
		str(version_info.get("patch", 0)),
	])
	lines.append("")

	var failures: int = 0
	var total: int = 0

	for path: String in test_files:
		var rel_path: String = path.trim_prefix(TESTS_ROOT + "/")
		var script_res: Resource = load(path)
		if not (script_res is GDScript):
			failures += 1
			total += 1
			lines.append("FAIL %s — failed to load as GDScript" % rel_path)
			continue

		var suite: Object = (script_res as GDScript).new()
		var method_names: Array[String] = []
		for method_info: Dictionary in suite.get_method_list():
			var method_name: String = str(method_info.get("name", ""))
			if method_name.begins_with("test_"):
				method_names.append(method_name)
		method_names.sort()

		for method_name: String in method_names:
			total += 1
			var failed_list: Variant = suite.get("_failed")
			if failed_list is Array:
				(failed_list as Array).clear()

			await suite.call(method_name)

			failed_list = suite.get("_failed")
			if failed_list is Array and (failed_list as Array).is_empty():
				lines.append("[PASS] %s::%s" % [rel_path, method_name])
			elif failed_list is Array:
				failures += 1
				var reasons: PackedStringArray = PackedStringArray()
				for item: Variant in (failed_list as Array):
					reasons.append(str(item))
				lines.append("[FAIL] %s::%s — %s" % [rel_path, method_name, "; ".join(reasons)])
			else:
				failures += 1
				lines.append("[FAIL] %s::%s — suite missing _failed array" % [rel_path, method_name])

		if not (suite is RefCounted):
			suite.free()

	lines.append("")
	lines.append("Result: %d/%d passed" % [total - failures, total])
	log_label.text = "\n".join(lines)

	if failures == 0 and total > 0:
		status_label.text = "STATUS: ALL TESTS PASSED (%d/%d)" % [total, total]
		status_label.add_theme_color_override("font_color", Color(0.30, 0.90, 0.48, 1.0))
	else:
		status_label.text = "STATUS: FAILED (%d/%d passed)" % [total - failures, total]
		status_label.add_theme_color_override("font_color", Color(0.96, 0.34, 0.34, 1.0))

	var contract_actions: int = 0
	for action: StringName in InputMap.get_actions():
		if not str(action).begins_with("ui_"):
			contract_actions += 1

	var tune_lines: PackedStringArray = PackedStringArray([
		"LIVE PLUMBING SNAPSHOT (loaded from project.godot + res://core/tuning.tres):",
		"  Events autoload: %s (14 contract signals declared)" % Events.get_script().resource_path,
		"  Tune.data: player_run_speed=%.1f m/s | player_max_health=%.0f | jump=%.1f m | air_control=%.1f | eye=%.1f m" % [
			Tune.data.player_run_speed,
			Tune.data.player_max_health,
			Tune.data.player_jump_height_m,
			Tune.data.player_air_control,
			Tune.data.player_eye_height_m,
		],
		"  Weapons: pistol %.0f dmg @ %.1f/s (%d / %d) | rifle %.0f dmg @ %.1f/s (%d / %d) | volley %dx%.0f dmg @ %.1f/s (%d / %d)" % [
			Tune.data.pistol_damage, Tune.data.pistol_fire_rate, Tune.data.pistol_mag_size, Tune.data.pistol_reserve_max,
			Tune.data.rifle_damage, Tune.data.rifle_fire_rate, Tune.data.rifle_mag_size, Tune.data.rifle_reserve_max,
			Tune.data.volley_pellets, Tune.data.volley_damage, Tune.data.volley_fire_rate, Tune.data.volley_mag_size, Tune.data.volley_reserve_max,
		],
		"  Combat: mode_switch_s=%.2f s | weakpoint_multiplier=%.1fx | InputMap gameplay actions=%d (KBM + gamepad)" % [
			Tune.data.mode_switch_s,
			Tune.data.weakpoint_multiplier,
			contract_actions,
		],
	])
	summary_label.text = "\n".join(tune_lines)


func _collect_test_files(dir_path: String, results: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return

	dir.include_hidden = false
	dir.include_navigational = false

	for file_name: String in dir.get_files():
		if file_name.begins_with("test_") and file_name.ends_with(".gd"):
			results.append(dir_path.path_join(file_name))

	for sub_dir: String in dir.get_directories():
		_collect_test_files(dir_path.path_join(sub_dir), results)
