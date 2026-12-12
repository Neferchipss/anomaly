class_name CombatAudioTest
extends Node3D
## Interactive showcase and proof scene for combat audio feedback (#229).
## Stages three `ParryDummy` actors in `test_arena.tscn` (Chime / Armed, Clang / Parried,
## Weakpoint / 8-Pellet Volley) wired to `CombatAudio`, alongside a comic waveform & telemetry HUD.
##
## Hotkeys:
## [1] Arm parryable attack (chime)   [2] Trigger parry_succeeded (clang)
## [3] Weakpoint hit                  [4] 8-pellet Volley weakpoint burst (anti-stack)
## [5] Body hit (contrast)            [6] Zero-damage wall hit (ignored)
## [R] Reset and re-run showcase

const CombatAudioScript := preload("res://audio/combat_audio.gd")
const SynthScript := preload("res://audio/combat_sfx_synth.gd")
const WaveformPlotScript := preload("res://audio/dev/waveform_plot.gd")
const ParryDummyScene := preload("res://combat/dev/parry_dummy.tscn")
const ComicCompositor := preload("res://shaders/comic/comic_compositor.tres")

const INK_COLOR := Color("#141012")
const PANEL_BG := Color(0.11, 0.09, 0.10, 0.92)
const TEXT_MAIN := Color("#f4ecd8")
const TEXT_MUTED := Color("#b8ab96")
const COLOR_CYAN := Color("#36f0ff")
const COLOR_STEEL := Color("#8cf7ff")
const COLOR_AMBER := Color("#ffb21f")
const COLOR_BODY := Color("#c9b69a")
const COLOR_RAGE := Color("#ff2d3a")

@export var auto_showcase: bool = true

var combat_audio: CombatAudioScript
var chime_dummy: Node3D
var clang_dummy: Node3D
var weakpoint_dummy: Node3D

var _showcase_done: bool = false
var _showcase_frames: int = 0
var _hud_layer: CanvasLayer
var _status_label: Label
var _bus_label: Label
var _counts_label: Label
var _coalesce_label: Label
var _plots: Dictionary = {} # StringName -> WaveformPlotScript
var _cue_badges: Dictionary = {} # StringName -> Label


func _ready() -> void:
	combat_audio = $CombatAudio as CombatAudioScript
	var cam: Camera3D = get_node_or_null(^"Camera3D") as Camera3D
	if cam != null:
		cam.look_at(Vector3(0.55, 1.35, 4.8), Vector3.UP)
	_apply_comic_compositor()
	_spawn_staged_dummies()
	_build_hud()
	if combat_audio != null and not combat_audio.sound_played.is_connected(_on_sound_played):
		combat_audio.sound_played.connect(_on_sound_played)
	_refresh_hud()


func _exit_tree() -> void:
	if combat_audio != null and combat_audio.sound_played.is_connected(_on_sound_played):
		combat_audio.sound_played.disconnect(_on_sound_played)


func _process(delta: float) -> void:
	if auto_showcase and not _showcase_done:
		_showcase_frames += 1
		if _showcase_frames == 2:
			run_showcase_snapshot()
	for plot: Variant in _plots.values():
		if plot is WaveformPlotScript:
			(plot as WaveformPlotScript).decay_pulse(delta)
	_refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_1:
			trigger_chime_demo()
		KEY_2:
			trigger_clang_demo()
		KEY_3:
			trigger_weakpoint_demo(false)
		KEY_4:
			trigger_volley_burst_demo()
		KEY_5:
			trigger_body_hit_demo()
		KEY_6:
			trigger_wall_zero_damage_demo()
		KEY_R:
			reset_and_replay()


## Triggers all combat audio cues cleanly so the proof capture shows live telemetry + poses.
func run_showcase_snapshot() -> void:
	_showcase_done = true
	if combat_audio == null:
		return

	# 1) Fire 1 body hit first for low-mid spectral contrast, then advance past cooldown.
	trigger_body_hit_demo()
	combat_audio.step(0.10)

	# 2) Arm ChimeDummy's ParryableAttack + keep its cyan tell glowing visibly.
	trigger_chime_demo()
	combat_audio.poll_armed_attacks()

	# 3) Trigger parry clang + stagger ClangDummy visibly.
	trigger_clang_demo()

	# 4) Fire an 8-pellet weakpoint Volley burst -> 1 weakpoint hit played, 7 coalesced, plus 0-dmg wall hit.
	trigger_volley_burst_demo()
	trigger_wall_zero_damage_demo()
	_refresh_hud()


func trigger_chime_demo() -> void:
	if not is_instance_valid(chime_dummy):
		return
	var attack: Node = chime_dummy.get(&"attack") as Node
	if attack != null:
		attack.call(&"disarm")
		combat_audio.poll_armed_attacks()
		attack.call(&"arm")
	if chime_dummy.has_method(&"start_parry_tell"):
		chime_dummy.call(&"start_parry_tell", INF)
	var shoulder: Node3D = chime_dummy.get_node_or_null(^"Visual/Shoulder") as Node3D
	if shoulder != null:
		shoulder.rotation.x = -0.75
	combat_audio.poll_armed_attacks()


func trigger_clang_demo() -> void:
	if is_instance_valid(clang_dummy) and clang_dummy.has_method(&"apply_stagger"):
		clang_dummy.call(&"apply_stagger", 60.0, 1.5)
	Events.parry_succeeded.emit(clang_dummy)


func trigger_weakpoint_demo(is_rage: bool = false) -> void:
	if is_instance_valid(weakpoint_dummy) and weakpoint_dummy.has_method(&"trigger_weakpoint_flash"):
		weakpoint_dummy.call(&"trigger_weakpoint_flash", 60.0)
	var pt: Vector3 = weakpoint_dummy.global_position + Vector3(0.0, 2.02, 0.0) if is_instance_valid(weakpoint_dummy) else Vector3.ZERO
	Events.hit_landed.emit(weakpoint_dummy, pt, Vector3.BACK, 75.0, true, is_rage)


func trigger_volley_burst_demo() -> void:
	if is_instance_valid(weakpoint_dummy) and weakpoint_dummy.has_method(&"trigger_weakpoint_flash"):
		weakpoint_dummy.call(&"trigger_weakpoint_flash", 60.0)
	var pt: Vector3 = weakpoint_dummy.global_position + Vector3(0.0, 2.02, 0.0) if is_instance_valid(weakpoint_dummy) else Vector3.ZERO
	# Simulate an 8-pellet Volley shot hitting the weakpoint on the same frame.
	for i: int in 8:
		Events.hit_landed.emit(weakpoint_dummy, pt, Vector3.BACK, 35.0, true, false)


func trigger_body_hit_demo() -> void:
	var pt: Vector3 = weakpoint_dummy.global_position + Vector3(0.0, 1.0, 0.0) if is_instance_valid(weakpoint_dummy) else Vector3.ZERO
	Events.hit_landed.emit(weakpoint_dummy, pt, Vector3.BACK, 14.0, false, false)


func trigger_wall_zero_damage_demo() -> void:
	Events.hit_landed.emit(self, Vector3(0.0, 1.5, 0.0), Vector3.BACK, 0.0, true, false)


func reset_and_replay() -> void:
	if combat_audio != null:
		combat_audio.reset_telemetry()
	run_showcase_snapshot()


func _apply_comic_compositor() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var env_node: WorldEnvironment = get_node_or_null(^"TestArena/WorldEnvironment") as WorldEnvironment
	if env_node != null and env_node.compositor == null:
		env_node.compositor = ComicCompositor


func _spawn_staged_dummies() -> void:
	var stage := Node3D.new()
	stage.name = "StagedDummies"
	add_child(stage)

	chime_dummy = _make_dummy("ChimeDummy", Vector3(-0.1, 0.0, 4.8), "1. CHIME\nParryableAttack.arm()", COLOR_CYAN)
	clang_dummy = _make_dummy("ClangDummy", Vector3(2.4, 0.0, 4.8), "2. CLANG\nparry_succeeded", COLOR_STEEL)
	weakpoint_dummy = _make_dummy("WeakpointDummy", Vector3(4.9, 0.0, 4.8), "3. WEAKPOINT\n8-pellet -> 1 cue", COLOR_AMBER)

	stage.add_child(chime_dummy)
	stage.add_child(clang_dummy)
	stage.add_child(weakpoint_dummy)


func _make_dummy(node_name: String, pos: Vector3, caption: String, color: Color) -> Node3D:
	var dummy: Node3D = ParryDummyScene.instantiate() as Node3D
	dummy.name = node_name
	dummy.position = pos
	dummy.set(&"auto_attack", false)
	dummy.set(&"ranged", false)
	dummy.set_physics_process(false)

	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = caption
	tag.position = Vector3(0.0, 2.75, 0.0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 32
	tag.outline_size = 10
	tag.modulate = color
	tag.outline_modulate = INK_COLOR
	tag.pixel_size = 0.0052
	dummy.add_child(tag)
	return dummy


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "AudioTelemetryHud"
	_hud_layer.layer = 15
	add_child(_hud_layer)

	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	var panel := PanelContainer.new()
	panel.name = "TelemetryPanel"
	panel.position = Vector2(24.0, 20.0)
	panel.custom_minimum_size = Vector2(436.0, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", _make_panel_style())
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 8)
	panel.add_child(vbox)

	vbox.add_child(_make_label("COMBAT AUDIO TELEMETRY (#229)", 14, TEXT_MUTED))
	_status_label = _make_label("LAST CUE: IDLE", 22, COLOR_CYAN)
	vbox.add_child(_status_label)

	_bus_label = _make_label("BUS: SFX -> Master | SYNTH: 44.1 kHz 16-bit PCM", 13, TEXT_MUTED)
	vbox.add_child(_bus_label)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 2.0)
	divider.color = INK_COLOR
	vbox.add_child(divider)

	var cues: Array[Array] = [
		[CombatAudioScript.CUE_PARRY_CHIME, "PARRYABLE CHIME (cyan tell)", COLOR_CYAN],
		[CombatAudioScript.CUE_PARRY_CLANG, "PARRY CLANG (parry_succeeded)", COLOR_STEEL],
		[CombatAudioScript.CUE_WEAKPOINT_HIT, "WEAKPOINT HIT (pop + ping)", COLOR_AMBER],
		[CombatAudioScript.CUE_BODY_HIT, "BODY HIT (low-mid contrast)", COLOR_BODY],
	]

	for entry: Array in cues:
		var cue_id: StringName = entry[0]
		var title_text: String = entry[1]
		var col: Color = entry[2]
		var stream: AudioStreamWAV = (combat_audio.get_stream(cue_id) as AudioStreamWAV) if combat_audio != null else null
		var info: Dictionary = SynthScript.analyze_stream(stream, 60)

		var row := HBoxContainer.new()
		vbox.add_child(row)
		row.add_child(_make_label(title_text, 14, col))
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(spacer)

		var badge := _make_label(
			"%d ms | %d Hz | x0" % [
				int(round(float(info["duration_s"]) * 1000.0)),
				int(round(float(info["zero_crossing_hz"]))),
			],
			13,
			TEXT_MAIN,
		)
		row.add_child(badge)
		_cue_badges[cue_id] = badge

		var plot: WaveformPlotScript = WaveformPlotScript.new()
		plot.custom_minimum_size = Vector2(400.0, 46.0)
		plot.set_waveform(info["envelope_bins"] as PackedFloat32Array, col)
		vbox.add_child(plot)
		_plots[cue_id] = plot

	_counts_label = _make_label("TRIGGERS: Chime 0 | Clang 0 | Weakpoint 0 | Body 0", 13, TEXT_MAIN)
	vbox.add_child(_counts_label)

	_coalesce_label = _make_label("VOLLEY ANTI-STACK: 0 weakpoint / 0 body pellets coalesced (55 ms window)", 13, COLOR_AMBER)
	vbox.add_child(_coalesce_label)

	# Bottom hotkey strip
	var bar := PanelContainer.new()
	bar.name = "ControlsBar"
	bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bar.offset_left = 24.0
	bar.offset_top = -56.0
	bar.offset_right = 880.0
	bar.offset_bottom = -18.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override(&"panel", _make_panel_style())
	root.add_child(bar)
	bar.add_child(_make_label(
		"[1] Arm Chime   [2] Parry Clang   [3] Weakpoint Hit   [4] 8-Pellet Volley   [5] Body Hit   [6] 0-dmg Wall   [R] Replay",
		13,
		TEXT_MAIN,
	))


func _refresh_hud() -> void:
	if combat_audio == null or _status_label == null:
		return

	_status_label.text = "LAST CUE: %s" % combat_audio.last_event_label
	match combat_audio.last_cue:
		CombatAudioScript.CUE_PARRY_CHIME, CombatAudioScript.CUE_PARRY_CLANG:
			_status_label.add_theme_color_override(&"font_color", COLOR_CYAN)
		CombatAudioScript.CUE_WEAKPOINT_HIT:
			_status_label.add_theme_color_override(&"font_color", COLOR_AMBER)
		CombatAudioScript.CUE_RAGE_WEAKPOINT_HIT:
			_status_label.add_theme_color_override(&"font_color", COLOR_RAGE)
		_:
			_status_label.add_theme_color_override(&"font_color", TEXT_MAIN)

	_bus_label.text = "BUS: %s -> Master | SYNTH: 44.1 kHz 16-bit PCM (0 third-party)" % String(combat_audio.resolved_bus)
	_counts_label.text = "TRIGGERS: Chime %d | Clang %d | Weakpoint %d | Body %d" % [
		combat_audio.parry_chime_count,
		combat_audio.parry_clang_count,
		combat_audio.weakpoint_hit_count,
		combat_audio.body_hit_count,
	]
	var cd_ms: int = int(round(Tune.data.combat_audio_weakpoint_cooldown_s * 1000.0)) if Tune != null and Tune.data != null else 55
	_coalesce_label.text = "VOLLEY ANTI-STACK: %d wp / %d body pellets coalesced (%d ms window)" % [
		combat_audio.suppressed_weakpoint_count,
		combat_audio.suppressed_body_count,
		cd_ms,
	]

	_update_badge(CombatAudioScript.CUE_PARRY_CHIME, combat_audio.parry_chime_count)
	_update_badge(CombatAudioScript.CUE_PARRY_CLANG, combat_audio.parry_clang_count)
	_update_badge(CombatAudioScript.CUE_WEAKPOINT_HIT, combat_audio.weakpoint_hit_count)
	_update_badge(CombatAudioScript.CUE_BODY_HIT, combat_audio.body_hit_count)


func _update_badge(cue_id: StringName, count: int) -> void:
	if not _cue_badges.has(cue_id):
		return
	var stream: AudioStreamWAV = combat_audio.get_stream(cue_id) as AudioStreamWAV
	var info: Dictionary = SynthScript.analyze_stream(stream, 16)
	var lbl: Label = _cue_badges[cue_id] as Label
	lbl.text = "%d ms | %d Hz | x%d" % [
		int(round(float(info["duration_s"]) * 1000.0)),
		int(round(float(info["zero_crossing_hz"]))),
		count,
	]


func _on_sound_played(cue: StringName, _stream: AudioStream, _player: Node) -> void:
	var plot_key: StringName = CombatAudioScript.CUE_WEAKPOINT_HIT if cue == CombatAudioScript.CUE_RAGE_WEAKPOINT_HIT else cue
	if _plots.has(plot_key):
		(_plots[plot_key] as WaveformPlotScript).pulse()


func _make_panel_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL_BG
	box.border_color = INK_COLOR
	box.set_border_width_all(3)
	box.set_content_margin_all(12)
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
