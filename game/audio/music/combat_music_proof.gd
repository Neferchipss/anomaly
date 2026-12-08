class_name CombatMusicProof
extends Node3D
## Interactive & screenshot-rig proof showcase for `CombatMusic` (#244).
## Drives real `Events` signals (`arena_started`, `wave_started`, `arena_cleared`,
## `rage_activated`, `rage_ended`) and renders a comic-styled live vertical-stem mixer HUD
## with real-time linear gain meters, dB readouts, bus routing, and transition logs.
##
## Controls (interactive & `screenshot_rig.gd` `input_hold`):
##   [1] (`mode_pistol`)  -> Ambience (outside fight / `arena_cleared`)
##   [2] (`mode_rifle`)   -> Arena Start / Wave 1
##   [3] (`mode_volley`)  -> Wave 2 (adds heavy rhythm guitars)
##   [E] (`grapple`)      -> Wave 3 (adds climax industrial synth + double kick)
##   [Q] (`rage`)         -> Wave 3 + Rage Peak (adds screaming lead shred)
##   [R] (`reload`)       -> Rage Ended (drops peak, keeps combat wave)

const CombatMusicScript := preload("res://audio/combat_music.gd")

const INK := Color("#141012")
const PANEL_BG := Color(0.11, 0.09, 0.10, 0.94)
const CARD_BG := Color(0.16, 0.13, 0.14, 0.96)
const TRACK_BG := Color(0.22, 0.19, 0.21, 1.0)
const PAPER := Color("#f4ecd8")
const SAND := Color("#d2bb8d")
const RUST := Color("#956544")
const CHARCOAL := Color("#312b2d")
const AMBER := Color("#ffb21f")
const CYAN := Color("#36f0ff")
const RAGE_RED := Color("#ff2d3a")
const ACID_GREEN := Color("#9dff4a")
const SKY_TOP := Color("#397d8a")
const SKY_HORIZON := Color("#d96743")

const PROOF_ARENA_ID := &"outskirts_arena_1"

const LAYER_META: Dictionary = {
	&"ambience": ["AMBIENCE", "Sparse wasteland wind + brooding D1 drone (outside fights)", CYAN],
	&"wave_1": ["WAVE 1 · BASE", "140 BPM industrial kick/snare + palm-muted Drop-D bass", SAND],
	&"wave_2": ["WAVE 2 · RHYTHM", "Wall-of-sound Drop-D distorted power-chord guitars", AMBER],
	&"wave_3": ["WAVE 3 · CLIMAX", "Double-time percussion + dissonant synth counterpoint", Color("#ff7a2f")],
	&"rage_peak": ["RAGE PEAK", "Screaming Phrygian lead shred + overdrive sub-pulse", RAGE_RED],
}

@onready var _music: CombatMusicScript = %CombatMusic

var _was_pressed: Dictionary = {}
var _state_label: Label = null
var _meta_label: Label = null
var _active_label: Label = null
var _fade_label: Label = null
var _event_log_label: Label = null
var _meter_bars: Dictionary = {} # StringName -> ColorRect
var _meter_tracks: Dictionary = {} # StringName -> ColorRect
var _meter_db_labels: Dictionary = {} # StringName -> Label
var _meter_badges: Dictionary = {} # StringName -> Label
var _speaker_bars: Array[MeshInstance3D] = []
var _event_history: Array[String] = []


func _ready() -> void:
	_setup_backdrop_3d()
	_build_mixer_hud()
	_record_event("INIT -> AMBIENCE (outside fights)")
	_refresh_hud()


func _physics_process(_delta: float) -> void:
	if _action_rising_edge(&"mode_pistol"):
		_show_ambience()
	elif _action_rising_edge(&"mode_rifle"):
		_show_wave(1)
	elif _action_rising_edge(&"mode_volley"):
		_show_wave(2)
	elif _action_rising_edge(&"grapple"):
		_show_wave(3)
	elif _action_rising_edge(&"rage"):
		_show_wave_with_rage(3)
	elif _action_rising_edge(&"reload"):
		_end_rage()


func _process(_delta: float) -> void:
	_refresh_hud()
	_update_3d_visualizer()


func _action_rising_edge(action: StringName) -> bool:
	if not InputMap.has_action(action):
		return false
	var pressed: bool = Input.is_action_pressed(action)
	var prev: bool = bool(_was_pressed.get(action, false))
	_was_pressed[action] = pressed
	return pressed and not prev


func _show_ambience() -> void:
	if _music.is_rage_active():
		Events.rage_ended.emit()
	if _music.is_in_combat():
		Events.arena_cleared.emit(PROOF_ARENA_ID)
	else:
		_music.reset_to_ambience(true)
	_music.advance_fades(1.0)
	_record_event("Events.arena_cleared(&\"%s\") -> [ambience]" % String(PROOF_ARENA_ID))


func _show_wave(target_wave: int) -> void:
	if _music.is_rage_active():
		Events.rage_ended.emit()
	if not _music.is_in_combat():
		Events.arena_started.emit(PROOF_ARENA_ID)
	for w: int in range(1, target_wave + 1):
		Events.wave_started.emit(PROOF_ARENA_ID, w)
	_music.advance_fades(1.0)
	_record_event("Events.wave_started(&\"%s\", %d) -> %s" % [
		String(PROOF_ARENA_ID),
		target_wave,
		_format_layer_list(_music.get_active_layers()),
	])


func _show_wave_with_rage(target_wave: int) -> void:
	if not _music.is_in_combat():
		Events.arena_started.emit(PROOF_ARENA_ID)
	for w: int in range(1, target_wave + 1):
		Events.wave_started.emit(PROOF_ARENA_ID, w)
	if not _music.is_rage_active():
		Events.rage_activated.emit()
	_music.advance_fades(1.0)
	_record_event("Events.rage_activated() @ Wave %d -> %s" % [
		target_wave,
		_format_layer_list(_music.get_active_layers()),
	])


func _end_rage() -> void:
	if _music.is_rage_active():
		Events.rage_ended.emit()
		_music.advance_fades(1.0)
		_record_event("Events.rage_ended() -> %s" % _format_layer_list(_music.get_active_layers()))


func _record_event(line: String) -> void:
	_event_history.append(line)
	if _event_history.size() > 3:
		_event_history.pop_front()


func _format_layer_list(layers: Array[StringName]) -> String:
	var parts := PackedStringArray()
	for layer_name: StringName in layers:
		parts.append(String(layer_name))
	return "[%s]" % ", ".join(parts)


func _setup_backdrop_3d() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = SKY_TOP
	sky_mat.sky_horizon_color = SKY_HORIZON
	sky_mat.ground_horizon_color = RUST
	sky_mat.ground_bottom_color = CHARCOAL
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = SAND
	env.ambient_light_energy = 0.45

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30.0, -32.0, 0.0)
	sun.light_color = Color("#ffdfb5")
	sun.light_energy = 1.6
	add_child(sun)

	var floor_mi := MeshInstance3D.new()
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(30.0, 0.4, 24.0)
	floor_mi.mesh = floor_mesh
	floor_mi.position = Vector3(5.0, -0.2, -4.0)
	floor_mi.material_override = _flat_mat(SAND, false)
	add_child(floor_mi)

	# Five physical scrap-metal speaker monoliths in the right third of the viewport.
	var names: Array[StringName] = _music.get_layer_names()
	for i: int in range(names.size()):
		var layer_name: StringName = names[i]
		var meta: Array = LAYER_META.get(layer_name, [String(layer_name).to_upper(), "", SAND])
		var bar_color: Color = meta[2] as Color
		var x_pos: float = 7.4 + float(i) * 1.05

		var base_mi := MeshInstance3D.new()
		var base_box := BoxMesh.new()
		base_box.size = Vector3(0.92, 0.36, 0.92)
		base_mi.mesh = base_box
		base_mi.position = Vector3(x_pos, 0.18, -6.5)
		base_mi.material_override = _flat_mat(CHARCOAL, false)
		add_child(base_mi)

		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.74, 3.6, 0.74)
		mi.mesh = box
		mi.position = Vector3(x_pos, 2.16, -6.5)
		mi.material_override = _flat_mat(bar_color, true)
		add_child(mi)
		_speaker_bars.append(mi)


func _update_3d_visualizer() -> void:
	if _music == null:
		return
	var names: Array[StringName] = _music.get_layer_names()
	for i: int in range(mini(_speaker_bars.size(), names.size())):
		var gain: float = _music.get_layer_gain(names[i])
		var height_scale: float = 0.08 + gain * 1.02
		var bar: MeshInstance3D = _speaker_bars[i]
		bar.scale = Vector3(1.0, height_scale, 1.0)
		bar.position.y = 0.36 + height_scale * 1.8


func _build_mixer_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "MusicMixerHud"
	hud.layer = 10
	add_child(hud)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	var panel := PanelContainer.new()
	panel.position = Vector2(28.0, 20.0)
	panel.custom_minimum_size = Vector2(720.0, 0.0)
	panel.add_theme_stylebox_override(&"panel", _make_box(PANEL_BG, INK, 4, 14))
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 7)
	panel.add_child(vbox)

	var header := _make_label("ANOMALY · LAYERED METAL COMBAT MUSIC (#244)", 14, SAND)
	vbox.add_child(header)

	_state_label = _make_label("STATE: AMBIENCE (OUTSIDE FIGHT)", 24, CYAN)
	vbox.add_child(_state_label)

	_meta_label = _make_label("", 13, PAPER)
	vbox.add_child(_meta_label)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 2.0)
	sep.color = INK
	vbox.add_child(sep)

	for layer_name: StringName in _music.get_layer_names():
		_build_layer_row(vbox, layer_name)

	var sep2 := ColorRect.new()
	sep2.custom_minimum_size = Vector2(0.0, 2.0)
	sep2.color = INK
	vbox.add_child(sep2)

	_active_label = _make_label("ACTIVE LAYERS: [ambience]", 15, AMBER)
	vbox.add_child(_active_label)

	_fade_label = _make_label("CROSSFADE CEILING: <= 1.00 s | LAST FADE: 0.00 s", 13, PAPER)
	vbox.add_child(_fade_label)

	_event_log_label = _make_label("", 13, SAND)
	vbox.add_child(_event_log_label)

	var footer := PanelContainer.new()
	footer.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	footer.offset_left = 28.0
	footer.offset_top = -54.0
	footer.offset_right = 768.0
	footer.offset_bottom = -16.0
	footer.add_theme_stylebox_override(&"panel", _make_box(PANEL_BG, INK, 3, 8))
	root.add_child(footer)
	footer.add_child(_make_label(
		"[1] Ambience   [2] Wave 1   [3] Wave 2   [E] Wave 3   [Q] Wave 3 + Rage Peak   [R] End Rage",
		13,
		PAPER,
	))


func _build_layer_row(parent: VBoxContainer, layer_name: StringName) -> void:
	var meta: Array = LAYER_META.get(layer_name, [String(layer_name).to_upper(), "", SAND])
	var title_text: String = String(meta[0])
	var desc_text: String = String(meta[1])
	var accent: Color = meta[2] as Color

	var card := PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", _make_box(CARD_BG, INK, 2, 7))
	parent.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 4)
	card.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 8)
	col.add_child(top)

	var title_lbl := _make_label(title_text, 15, accent)
	title_lbl.custom_minimum_size = Vector2(165.0, 0.0)
	top.add_child(title_lbl)

	var desc_lbl := _make_label(desc_text, 12, SAND)
	desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(desc_lbl)

	var badge := _make_label("MUTED", 13, CHARCOAL)
	badge.custom_minimum_size = Vector2(68.0, 0.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(badge)
	_meter_badges[layer_name] = badge

	var db_lbl := _make_label("-60.0 dB", 13, PAPER)
	db_lbl.custom_minimum_size = Vector2(74.0, 0.0)
	db_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(db_lbl)
	_meter_db_labels[layer_name] = db_lbl

	var track := ColorRect.new()
	track.custom_minimum_size = Vector2(660.0, 12.0)
	track.color = TRACK_BG
	col.add_child(track)
	_meter_tracks[layer_name] = track

	var fill := ColorRect.new()
	fill.color = accent
	fill.position = Vector2(2.0, 2.0)
	fill.size = Vector2(0.0, 8.0)
	track.add_child(fill)
	_meter_bars[layer_name] = fill


func _refresh_hud() -> void:
	if _music == null or _state_label == null:
		return

	_state_label.text = "STATE: %s" % _music.last_event_label
	if _music.is_rage_active():
		_state_label.add_theme_color_override(&"font_color", RAGE_RED)
	elif _music.is_in_combat():
		_state_label.add_theme_color_override(&"font_color", AMBER)
	else:
		_state_label.add_theme_color_override(&"font_color", CYAN)

	var ts: Resource = _music.get_track_set()
	var bpm_val: float = float(ts.get("bpm")) if ts != null else 140.0
	var is_ph: bool = bool(ts.get("is_placeholder")) if ts != null else true
	_meta_label.text = "BUS: %s -> Master  |  SYNC: AudioStreamSynchronized (5 stems)  |  %.0f BPM D-Phrygian (%s)" % [
		String(_music.get_music_bus()),
		bpm_val,
		"Placeholder Synth · CC0-1.0" if is_ph else "Licensed AI Stems",
	]

	for layer_name: StringName in _music.get_layer_names():
		var gain: float = _music.get_layer_gain(layer_name)
		var active: bool = _music.is_layer_active(layer_name)
		var db_val: float = _music.get_layer_volume_db(layer_name)
		var track: ColorRect = _meter_tracks[layer_name]
		var fill: ColorRect = _meter_bars[layer_name]
		var w: float = maxf(track.size.x, 660.0) - 4.0
		fill.size.x = clampf(gain, 0.0, 1.0) * w

		var badge: Label = _meter_badges[layer_name]
		badge.text = "ACTIVE" if active else "MUTED"
		badge.add_theme_color_override(&"font_color", ACID_GREEN if active else Color("#7c7275"))

		var db_lbl: Label = _meter_db_labels[layer_name]
		db_lbl.text = "%.1f dB" % db_val

	_active_label.text = "ACTIVE LAYERS: %s   |   AUDIBLE: %s" % [
		_format_layer_list(_music.get_active_layers()),
		_format_layer_list(_music.get_audible_layers()),
	]
	_fade_label.text = "CROSSFADE CAP: <= %.2f s   |   LAST FADE: %.2f s   |   ENTER %.2f s · WAVE %.2f s · RAGE %.2f/%.2f s · CLEAR %.2f s" % [
		CombatMusicScript.HARD_MAX_CROSSFADE_S,
		_music.last_fade_duration_s,
		Tune.data.music_combat_enter_fade_s,
		Tune.data.music_wave_add_fade_s,
		Tune.data.music_rage_enter_fade_s,
		Tune.data.music_rage_exit_fade_s,
		Tune.data.music_arena_clear_fade_s,
	]
	_event_log_label.text = "SIGNAL LOG:\n  " + "\n  ".join(_event_history)


func _make_box(fill: Color, border: Color, border_w: int, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_content_margin_all(margin)
	box.set_corner_radius_all(2)
	return box


func _make_label(text_value: String, size_px: int, color_v: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text_value
	lbl.add_theme_font_size_override(&"font_size", size_px)
	lbl.add_theme_color_override(&"font_color", color_v)
	lbl.add_theme_color_override(&"font_outline_color", INK)
	lbl.add_theme_constant_override(&"outline_size", 3)
	return lbl


func _flat_mat(color_v: Color, emissive: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color_v
	mat.roughness = 0.92
	if emissive:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat
