extends Node3D
## Visual proof scene for Task #176 (`game/tools/shots/task-176.json`).
## Runs `BotRunner` for 10 simulated seconds on `arena_demo.tscn` and displays the
## real telemetry JSON written to `user://telemetry/proof_10s_arena_demo.json`
## alongside the live 3D arena view.

const BOT_RUNNER_SCENE := preload("res://tools/bot/bot_runner.tscn")

var _runner: Node3D = null
var _status_label: Label = null
var _body_label: Label = null
var _finished_json_text: String = ""


func _ready() -> void:
	_build_overlay()
	_runner = BOT_RUNNER_SCENE.instantiate() as Node3D
	_runner.call("configure", {
		"scene_path": "res://levels/test/arena_demo.tscn",
		"max_duration_s": 10.0,
		"aim_accuracy": 0.70,
		"weakpoint_chance": 0.35,
		"reaction_time_s": 0.20,
		"rng_seed": 17601,
		"run_id": "proof_10s_arena_demo",
		"time_scale": 2.0,
		"auto_start": false,
		"quit_on_finish": false,
	})
	_runner.connect(&"run_finished", _on_run_finished)
	add_child(_runner)
	_runner.call("start_run")


func _process(_delta: float) -> void:
	if _runner == null or not is_instance_valid(_runner):
		return
	if not _finished_json_text.is_empty():
		return
	var elapsed: float = float(_runner.call("get_elapsed_s"))
	_status_label.text = "RUNNING BOT PLAYTHROUGH...  %.1f / 10.0 s" % elapsed


func _on_run_finished(telemetry: Dictionary, output_path: String) -> void:
	var file_ok: bool = FileAccess.file_exists(output_path)
	var data: Dictionary = telemetry
	if file_ok:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(output_path))
		if typeof(parsed) == TYPE_DICTIONARY:
			data = parsed as Dictionary

	_status_label.text = "COMPLETED — JSON VERIFIED ON DISK" if file_ok else "COMPLETED (WRITE ERROR)"
	_status_label.add_theme_color_override(
		"font_color",
		Color(0.32, 0.92, 0.50, 1.0) if file_ok else Color(0.95, 0.35, 0.35, 1.0),
	)

	var ammo: Dictionary = data.get("ammo_used_per_mode", {}) as Dictionary
	var waves: Dictionary = data.get("wave_clear_times_s", {}) as Dictionary
	var wave_parts: PackedStringArray = PackedStringArray()
	for k: Variant in waves.keys():
		wave_parts.append("W%s: %.2fs" % [str(k), float(waves[k])])
	var wave_str: String = ", ".join(wave_parts) if not wave_parts.is_empty() else "in progress"

	var lines: PackedStringArray = PackedStringArray([
		"Scene:       %s" % str(data.get("scene", "")),
		"Arena ID:    %s  (cleared=%s)" % [str(data.get("arena_id", "")), str(data.get("arena_cleared", false))],
		"Duration:    %.2fs  (arena: %.2fs)" % [float(data.get("duration_s", 0.0)), float(data.get("arena_duration_s", 0.0))],
		"Waves:       started=%d | clear times: %s" % [int(data.get("waves_started", 0)), wave_str],
		"Damage:      dealt=%.0f | taken=%.0f" % [float(data.get("damage_dealt", 0.0)), float(data.get("damage_taken", 0.0))],
		"Combat:      kills=%d | deaths=%d | shots=%d (pellets=%d)" % [
			int(data.get("enemies_killed", 0)),
			int(data.get("deaths", 0)),
			int(data.get("shots_fired", 0)),
			int(data.get("pellets_fired", 0)),
		],
		"Accuracy:    %.1f%%  |  Weakpoint rate: %.1f%%" % [
			float(data.get("accuracy", 0.0)) * 100.0,
			float(data.get("weakpoint_hit_rate", 0.0)) * 100.0,
		],
		"Ammo used:   pistol=%d | rifle=%d | volley=%d" % [
			int(ammo.get("pistol", 0)),
			int(ammo.get("rifle", 0)),
			int(ammo.get("volley", 0)),
		],
		"Actions:     reloads=%d | mode_switches=%d" % [
			int(data.get("reloads", 0)),
			int(data.get("mode_switches", 0)),
		],
		"Rage:        gained=%.1f | peak=%.1f | activations=%d" % [
			float(data.get("rage_gained", 0.0)),
			float(data.get("rage_peak", 0.0)),
			int(data.get("rage_activations", 0)),
		],
		"File:        %s" % output_path,
	])
	_finished_json_text = "\n".join(lines)
	_body_label.text = _finished_json_text


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(24.0, 24.0)
	panel.custom_minimum_size = Vector2(560.0, 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.11, 0.88)
	style.border_color = Color(0.32, 0.78, 0.92, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "DEADPUMP // TASK #176 — BOT BALANCE RUNNER"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
	vbox.add_child(title)

	_status_label = Label.new()
	_status_label.text = "STARTING..."
	_status_label.add_theme_font_size_override("font_size", 15)
	_status_label.add_theme_color_override("font_color", Color(0.96, 0.78, 0.25, 1.0))
	vbox.add_child(_status_label)

	_body_label = Label.new()
	_body_label.text = "Running 10 s playthrough on res://levels/test/arena_demo.tscn..."
	_body_label.add_theme_font_size_override("font_size", 14)
	_body_label.add_theme_color_override("font_color", Color(0.86, 0.92, 0.96, 1.0))
	vbox.add_child(_body_label)
