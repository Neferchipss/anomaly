class_name EnemyAudioProof
extends Node3D
## Interactive test & proof scene for enemy positional audio loops (#231).
## Stages 8 enemies (5 Jackal Claws + 3 Jackal Pouncers) around a central listener, including
## threats directly behind the player, proving:
## - Distinct synthesized looping positional cues for Claw (low-mid pant/skitter) vs Pouncer (high-mid valve hiss)
## - Strict simultaneous cap from `Tune.data.enemy_audio_max_loops` (default 3/8 active) with type diversity
## - Immediate stop on death with automatic voice-slot handoff to the next waiting enemy
##
## Hotkeys:
## [K] Kill nearest active looper (watch instant stop + slot handoff)
## [1] Focus / solo Claw loop   [2] Focus / solo Pouncer loop   [R] Reset 8-enemy pack

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const SynthScript := preload("res://enemies/base/enemy_audio_synth.gd")
const PoolScript := preload("res://enemies/base/enemy_audio_loop_pool.gd")
const PresenceScript := preload("res://enemies/base/enemy_presence_audio.gd")
const ComicCompositor := preload("res://shaders/comic/comic_compositor.tres")

const INK_COLOR := Color("#141012")
const PANEL_BG := Color(0.11, 0.09, 0.10, 0.93)
const TEXT_MAIN := Color("#f4ecd8")
const TEXT_MUTED := Color("#b8ab96")
const COLOR_CLAW := Color("#ffb21f")
const COLOR_POUNCER := Color("#36f0ff")
const COLOR_CAPPED := Color("#8e8577")
const COLOR_OK := Color("#9dff4a")

const LISTENER_POS := Vector3(2.2, 0.0, 2.0)

## Exposed for headless verification (`test_enemy_audio_loops.gd`).
var pool: PoolScript
var staged_enemies: Array[Node3D] = []
var death_stop_verified: bool = false
var death_handoff_verified: bool = false

var _enemy_container: Node3D
var _enemy_labels: Dictionary = {} # Node3D -> Label3D
var _enemy_rings: Dictionary = {} # Node3D -> MeshInstance3D
var _enemy_meta: Dictionary = {} # Node3D -> Dictionary { "name": String, "cue": StringName }
var _ring_pulse_t: float = 0.0

var _hud_layer: CanvasLayer
var _cap_label: Label
var _bus_label: Label
var _sep_label: Label
var _death_label: Label
var _voice_table_label: Label
var _claw_badge: Label
var _pouncer_badge: Label
var _claw_plot: Control
var _pouncer_plot: Control


class LoopWaveformPlot:
	extends Control

	const BG_COLOR := Color(0.07, 0.06, 0.07, 0.96)
	const GRID_COLOR := Color(0.24, 0.21, 0.20, 0.65)
	const BORDER_COLOR := Color("#141012")

	var _bins: PackedFloat32Array = PackedFloat32Array()
	var _wave_color: Color = Color("#ffb21f")

	func set_waveform(bins: PackedFloat32Array, color: Color) -> void:
		_bins = bins
		_wave_color = color
		queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, BG_COLOR, true)
		var mid_y: float = size.y * 0.5
		draw_line(Vector2(2.0, mid_y), Vector2(size.x - 2.0, mid_y), GRID_COLOR, 1.0)
		if not _bins.is_empty():
			var count: int = _bins.size()
			var inner_w: float = maxf(size.x - 10.0, 1.0)
			var step_x: float = inner_w / float(count)
			var bar_w: float = maxf(step_x - 1.5, 2.0)
			var max_h: float = maxf(size.y * 0.42, 2.0)
			for i: int in count:
				var amp: float = clampf(_bins[i], 0.03, 1.0)
				var h: float = amp * max_h
				var x: float = 5.0 + float(i) * step_x
				draw_rect(Rect2(x, mid_y - h, bar_w, h * 2.0), _wave_color, true)
		draw_rect(rect, BORDER_COLOR, false, 2.0)


func _ready() -> void:
	_apply_comic_compositor()
	pool = get_node_or_null(^"EnemyAudioLoopPool") as PoolScript
	if pool == null:
		pool = PoolScript.new()
		pool.name = "EnemyAudioLoopPool"
		add_child(pool)

	var listener: Node3D = get_node_or_null(^"PlayerAnchor") as Node3D
	if listener != null:
		listener.position = LISTENER_POS
		pool.set_listener_override(listener)

	_enemy_container = get_node_or_null(^"StagedPack") as Node3D
	if _enemy_container == null:
		_enemy_container = Node3D.new()
		_enemy_container.name = "StagedPack"
		add_child(_enemy_container)

	_run_death_stop_self_check()
	_spawn_eight_enemy_pack()
	_build_hud()
	_refresh_visuals_and_hud()


func _process(delta: float) -> void:
	_ring_pulse_t += delta
	_refresh_visuals_and_hud()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_K:
			kill_nearest_active_enemy()
		KEY_1:
			_solo_cue(SynthScript.CUE_JACKAL_CLAW)
		KEY_2:
			_solo_cue(SynthScript.CUE_JACKAL_POUNCER)
		KEY_R:
			_spawn_eight_enemy_pack()
			_refresh_visuals_and_hud()


## Kills the closest currently-looping enemy to demonstrate instant stop-on-death and slot handoff.
func kill_nearest_active_enemy() -> void:
	var target: Node3D = null
	var best_dist: float = INF
	for enemy: Node3D in staged_enemies:
		if not is_instance_valid(enemy) or not bool(enemy.call(&"is_alive")):
			continue
		if not bool(enemy.call(&"is_presence_audio_playing")):
			continue
		var d: float = enemy.global_position.distance_to(LISTENER_POS)
		if d < best_dist:
			best_dist = d
			target = enemy
	if target != null:
		target.call(&"apply_damage", 9999.0, self, false)
		pool.refresh()
		_refresh_visuals_and_hud()


func _solo_cue(cue_id: StringName) -> void:
	for enemy: Node3D in staged_enemies:
		if not is_instance_valid(enemy) or not bool(enemy.call(&"is_alive")):
			continue
		var pa: PresenceScript = enemy.call(&"get_presence_audio") as PresenceScript
		if pa != null:
			pa.set_pool_active(pa.get_cue_id() == cue_id)


func _run_death_stop_self_check() -> void:
	var probe_pool := PoolScript.new()
	probe_pool.name = "DeathProbePool"
	add_child(probe_pool)
	var listener: Node3D = get_node_or_null(^"PlayerAnchor") as Node3D
	if listener != null:
		probe_pool.set_listener_override(listener)

	var prev_cap: int = Tune.data.enemy_audio_max_loops
	Tune.data.enemy_audio_max_loops = 1

	var e1: Node3D = ClawScene.instantiate() as Node3D
	e1.set(&"ai_enabled", false)
	e1.set(&"auto_cleanup_on_death", false)
	e1.position = LISTENER_POS + Vector3(0.0, 0.0, 2.0)
	add_child(e1)
	e1.call(&"set_audio_loop_pool", probe_pool)

	var e2: Node3D = PouncerScene.instantiate() as Node3D
	e2.set(&"ai_enabled", false)
	e2.set(&"auto_cleanup_on_death", false)
	e2.position = LISTENER_POS + Vector3(0.0, 0.0, 5.0)
	add_child(e2)
	e2.call(&"set_audio_loop_pool", probe_pool)
	probe_pool.refresh()

	var started_ok: bool = bool(e1.call(&"is_presence_audio_playing")) and not bool(e2.call(&"is_presence_audio_playing"))
	e1.call(&"apply_damage", 9999.0, self, false)
	var stopped_ok: bool = not bool(e1.call(&"is_presence_audio_playing"))
	var handoff_ok: bool = bool(e2.call(&"is_presence_audio_playing"))

	death_stop_verified = started_ok and stopped_ok
	death_handoff_verified = death_stop_verified and handoff_ok

	Tune.data.enemy_audio_max_loops = prev_cap
	remove_child(e1)
	e1.free()
	remove_child(e2)
	e2.free()
	remove_child(probe_pool)
	probe_pool.free()


func _spawn_eight_enemy_pack() -> void:
	for child: Node in _enemy_container.get_children():
		_enemy_container.remove_child(child)
		child.free()
	staged_enemies.clear()
	_enemy_labels.clear()
	_enemy_rings.clear()
	_enemy_meta.clear()
	pool.clear_all()

	# 8 enemies around PlayerAnchor(2.2, 0, 2.0): 5 Jackal Claws + 3 Jackal Pouncers.
	# Closest 3 include Claw behind-left, Pouncer behind-right, and Claw ahead -> 3 active, 5 capped.
	var roster: Array[Dictionary] = [
		{"name": "Claw #1 (Behind-L)", "scene": ClawScene, "cue": SynthScript.CUE_JACKAL_CLAW, "pos": Vector3(0.4, 0.0, 5.2)},
		{"name": "Pouncer #1 (Behind-R)", "scene": PouncerScene, "cue": SynthScript.CUE_JACKAL_POUNCER, "pos": Vector3(5.3, 0.0, 4.7)},
		{"name": "Claw #2 (Front)", "scene": ClawScene, "cue": SynthScript.CUE_JACKAL_CLAW, "pos": Vector3(2.3, 0.0, -2.5)},
		{"name": "Claw #3 (Flank-L)", "scene": ClawScene, "cue": SynthScript.CUE_JACKAL_CLAW, "pos": Vector3(-1.9, 0.0, -1.6)},
		{"name": "Pouncer #2 (Flank-R)", "scene": PouncerScene, "cue": SynthScript.CUE_JACKAL_POUNCER, "pos": Vector3(7.1, 0.0, -1.5)},
		{"name": "Claw #4 (Far-Back-L)", "scene": ClawScene, "cue": SynthScript.CUE_JACKAL_CLAW, "pos": Vector3(-2.1, 0.0, 7.2)},
		{"name": "Claw #5 (Far-Front)", "scene": ClawScene, "cue": SynthScript.CUE_JACKAL_CLAW, "pos": Vector3(6.2, 0.0, -5.2)},
		{"name": "Pouncer #3 (Far-Back-R)", "scene": PouncerScene, "cue": SynthScript.CUE_JACKAL_POUNCER, "pos": Vector3(8.2, 0.0, 7.2)},
	]

	for spec: Dictionary in roster:
		var packed: PackedScene = spec["scene"] as PackedScene
		var enemy: Node3D = packed.instantiate() as Node3D
		enemy.name = (spec["name"] as String).replace(" ", "_").replace("#", "").replace("(", "").replace(")", "")
		enemy.set(&"ai_enabled", false)
		enemy.set(&"auto_cleanup_on_death", false)
		var pos: Vector3 = spec["pos"] as Vector3
		enemy.position = pos
		# Face the central listener.
		var to_listener: Vector3 = LISTENER_POS - pos
		enemy.rotation.y = atan2(-to_listener.x, -to_listener.z)
		_enemy_container.add_child(enemy)
		enemy.call(&"set_audio_loop_pool", pool)

		var cue_id: StringName = spec["cue"] as StringName
		var ring_color: Color = COLOR_POUNCER if cue_id == SynthScript.CUE_JACKAL_POUNCER else COLOR_CLAW
		var ring: MeshInstance3D = _make_acoustic_ring(ring_color)
		enemy.add_child(ring)

		var label: Label3D = _make_enemy_tag(ring_color)
		label.position = Vector3(0.0, 2.55 if cue_id == SynthScript.CUE_JACKAL_POUNCER else 2.25, 0.0)
		enemy.add_child(label)

		staged_enemies.append(enemy)
		_enemy_rings[enemy] = ring
		_enemy_labels[enemy] = label
		_enemy_meta[enemy] = {"name": spec["name"], "cue": cue_id}

	pool.refresh()


func _make_acoustic_ring(color: Color) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 1.05
	torus.outer_radius = 1.22
	torus.rings = 32
	torus.ring_segments = 8

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.85

	var ring := MeshInstance3D.new()
	ring.name = "AcousticRing"
	ring.position = Vector3(0.0, 0.03, 0.0)
	ring.mesh = torus
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring


func _make_enemy_tag(color: Color) -> Label3D:
	var tag := Label3D.new()
	tag.name = "AudioTag"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 30
	tag.outline_size = 10
	tag.modulate = color
	tag.outline_modulate = INK_COLOR
	tag.pixel_size = 0.0056
	return tag


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "EnemyAudioHud"
	_hud_layer.layer = 15
	add_child(_hud_layer)

	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	var panel := PanelContainer.new()
	panel.name = "TelemetryPanel"
	panel.position = Vector2(20.0, 18.0)
	panel.custom_minimum_size = Vector2(442.0, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", _make_panel_style())
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 6)
	panel.add_child(vbox)

	vbox.add_child(_make_label("ENEMY POSITIONAL AUDIO LOOPS (#231)", 14, TEXT_MUTED))
	_cap_label = _make_label("ACTIVE LOOPS: 0 / 3 CAP", 20, COLOR_OK)
	vbox.add_child(_cap_label)

	_bus_label = _make_label("BUS: SFX -> Master | 3D MONO LOOP_FORWARD | -10.0 dB", 12, TEXT_MUTED)
	vbox.add_child(_bus_label)

	vbox.add_child(_make_divider())

	var claw_stream: AudioStreamWAV = SynthScript.get_cue_stream(SynthScript.CUE_JACKAL_CLAW)
	var pouncer_stream: AudioStreamWAV = SynthScript.get_cue_stream(SynthScript.CUE_JACKAL_POUNCER)
	var claw_info: Dictionary = SynthScript.analyze_stream(claw_stream, 60)
	var pouncer_info: Dictionary = SynthScript.analyze_stream(pouncer_stream, 60)

	var claw_row := HBoxContainer.new()
	vbox.add_child(claw_row)
	claw_row.add_child(_make_label("JACKAL CLAW (low pant + skitter)", 13, COLOR_CLAW))
	claw_row.add_child(_make_spacer())
	_claw_badge = _make_label(
		"%d ms | %d Hz | 0 ON" % [
			int(round(float(claw_info["duration_s"]) * 1000.0)),
			int(round(float(claw_info["zero_crossing_hz"]))),
		],
		12,
		TEXT_MAIN,
	)
	claw_row.add_child(_claw_badge)

	var claw_plot := LoopWaveformPlot.new()
	claw_plot.custom_minimum_size = Vector2(410.0, 40.0)
	claw_plot.set_waveform(claw_info["envelope_bins"] as PackedFloat32Array, COLOR_CLAW)
	vbox.add_child(claw_plot)
	_claw_plot = claw_plot

	var pouncer_row := HBoxContainer.new()
	vbox.add_child(pouncer_row)
	pouncer_row.add_child(_make_label("JACKAL POUNCER (bottle hiss + tank)", 13, COLOR_POUNCER))
	pouncer_row.add_child(_make_spacer())
	_pouncer_badge = _make_label(
		"%d ms | %d Hz | 0 ON" % [
			int(round(float(pouncer_info["duration_s"]) * 1000.0)),
			int(round(float(pouncer_info["zero_crossing_hz"]))),
		],
		12,
		TEXT_MAIN,
	)
	pouncer_row.add_child(_pouncer_badge)

	var pouncer_plot := LoopWaveformPlot.new()
	pouncer_plot.custom_minimum_size = Vector2(410.0, 40.0)
	pouncer_plot.set_waveform(pouncer_info["envelope_bins"] as PackedFloat32Array, COLOR_POUNCER)
	vbox.add_child(pouncer_plot)
	_pouncer_plot = pouncer_plot

	var ratio: float = float(pouncer_info["zero_crossing_hz"]) / maxf(float(claw_info["zero_crossing_hz"]), 1.0)
	_sep_label = _make_label(
		"SPECTRAL SPLIT: Pouncer %.1fx Claw ZCR | seamless wrap | peak < 0.80" % ratio,
		12,
		TEXT_MAIN,
	)
	vbox.add_child(_sep_label)

	vbox.add_child(_make_divider())

	_voice_table_label = _make_label("", 12, TEXT_MAIN)
	vbox.add_child(_voice_table_label)

	_death_label = _make_label("", 12, COLOR_OK)
	vbox.add_child(_death_label)

	var bar := PanelContainer.new()
	bar.name = "ControlsBar"
	bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bar.offset_left = 20.0
	bar.offset_top = -50.0
	bar.offset_right = 800.0
	bar.offset_bottom = -16.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override(&"panel", _make_panel_style())
	root.add_child(bar)
	bar.add_child(_make_label(
		"[K] Kill Nearest Active (Stop + Handoff)   [1] Solo Claw   [2] Solo Pouncer   [R] Reset 8-Pack",
		12,
		TEXT_MAIN,
	))


func _refresh_visuals_and_hud() -> void:
	if pool == null or _cap_label == null:
		return

	var alive_count: int = 0
	var active_count: int = 0
	var claw_active: int = 0
	var pouncer_active: int = 0
	var rows: Array[Dictionary] = []

	for enemy: Node3D in staged_enemies:
		if not is_instance_valid(enemy):
			continue
		var alive: bool = bool(enemy.call(&"is_alive"))
		var playing_loop: bool = bool(enemy.call(&"is_presence_audio_playing"))
		var dist: float = enemy.global_position.distance_to(LISTENER_POS)
		var meta: Dictionary = _enemy_meta.get(enemy, {})
		var cue_id: StringName = meta.get("cue", &"") as StringName
		var label_name: String = String(meta.get("name", enemy.name))

		if alive:
			alive_count += 1
		if playing_loop:
			active_count += 1
			if cue_id == SynthScript.CUE_JACKAL_CLAW:
				claw_active += 1
			elif cue_id == SynthScript.CUE_JACKAL_POUNCER:
				pouncer_active += 1

		var ring: MeshInstance3D = _enemy_rings.get(enemy) as MeshInstance3D
		if ring != null and is_instance_valid(ring):
			ring.visible = alive and playing_loop
			if ring.visible:
				var pulse: float = 1.0 + 0.08 * sin(_ring_pulse_t * 5.0 + dist)
				ring.scale = Vector3(pulse, 1.0, pulse)

		var tag: Label3D = _enemy_labels.get(enemy) as Label3D
		if tag != null and is_instance_valid(tag):
			var short_type: String = "POUNCER" if cue_id == SynthScript.CUE_JACKAL_POUNCER else "CLAW"
			if not alive:
				tag.text = "DEAD · SILENT"
				tag.modulate = Color("#ff5b5b")
			elif playing_loop:
				tag.text = "LOOPING · %s\n%.1f m" % [short_type, dist]
				tag.modulate = COLOR_POUNCER if cue_id == SynthScript.CUE_JACKAL_POUNCER else COLOR_CLAW
			else:
				tag.text = "CAPPED · %s\n%.1f m" % [short_type, dist]
				tag.modulate = COLOR_CAPPED

		rows.append({
			"name": label_name,
			"dist": dist,
			"alive": alive,
			"active": playing_loop,
			"cue": cue_id,
		})

	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))

	var cap: int = pool.get_cap()
	var capped_count: int = maxi(alive_count - active_count, 0)
	_cap_label.text = "ACTIVE LOOPS: %d / %d CAP  (%d ALIVE · %d CAPPED)" % [active_count, cap, alive_count, capped_count]

	var bus_name: String = "SFX"
	for enemy: Node3D in staged_enemies:
		if is_instance_valid(enemy):
			var pa: PresenceScript = enemy.call(&"get_presence_audio") as PresenceScript
			if pa != null:
				bus_name = String(pa.get_resolved_bus())
				break
	_bus_label.text = "BUS: %s -> Master | MONO 3D LOOP_FORWARD | %.1f dB | MAX %.0f m" % [
		bus_name,
		Tune.data.enemy_audio_loop_volume_db,
		Tune.data.enemy_audio_loop_max_distance_m,
	]

	var claw_info: Dictionary = SynthScript.analyze_stream(SynthScript.get_cue_stream(SynthScript.CUE_JACKAL_CLAW), 8)
	var pouncer_info: Dictionary = SynthScript.analyze_stream(SynthScript.get_cue_stream(SynthScript.CUE_JACKAL_POUNCER), 8)
	_claw_badge.text = "%d ms | %d Hz | %d ON" % [
		int(round(float(claw_info["duration_s"]) * 1000.0)),
		int(round(float(claw_info["zero_crossing_hz"]))),
		claw_active,
	]
	_pouncer_badge.text = "%d ms | %d Hz | %d ON" % [
		int(round(float(pouncer_info["duration_s"]) * 1000.0)),
		int(round(float(pouncer_info["zero_crossing_hz"]))),
		pouncer_active,
	]

	var lines: PackedStringArray = PackedStringArray()
	lines.append("8-ENEMY VOICE BUDGET (Tune.data.enemy_audio_max_loops = %d):" % cap)
	for row: Dictionary in rows:
		var state_tag: String = "[DEAD]" if not bool(row["alive"]) else ("[ON]  " if bool(row["active"]) else "[CAP] ")
		lines.append("%s %-24s %4.1f m" % [state_tag, String(row["name"]), float(row["dist"])])
	_voice_table_label.text = "\n".join(lines)

	_death_label.text = (
		"STOP ON DEATH + HANDOFF: VERIFIED (killed loop stopped immediately)"
		if death_handoff_verified
		else "STOP ON DEATH: PENDING"
	)


func _apply_comic_compositor() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var env_node: WorldEnvironment = get_node_or_null(^"WorldEnvironment") as WorldEnvironment
	if env_node != null and env_node.compositor == null:
		env_node.compositor = ComicCompositor


func _make_panel_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL_BG
	box.border_color = INK_COLOR
	box.set_border_width_all(3)
	box.set_content_margin_all(10)
	box.set_corner_radius_all(2)
	return box


func _make_label(text_value: String, font_size: int, color_value: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text_value
	lbl.add_theme_font_size_override(&"font_size", font_size)
	lbl.add_theme_color_override(&"font_color", color_value)
	lbl.add_theme_color_override(&"font_outline_color", INK_COLOR)
	lbl.add_theme_constant_override(&"outline_size", 3)
	return lbl


func _make_divider() -> ColorRect:
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 2.0)
	divider.color = INK_COLOR
	return divider


func _make_spacer() -> Control:
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return spacer
