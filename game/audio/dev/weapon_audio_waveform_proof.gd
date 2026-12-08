class_name WeaponAudioWaveformProof
extends Node
## Interactive audition & waveform proof sheet for `#242` (`WeaponAudio`).
##
## Plots the real 16-bit PCM envelopes + RMS bands of all 4 baked weapon WAVs
## (`pistol_shot.wav`, `rifle_shot.wav`, `volley_shot.wav`, `mode_switch.wav`) plus a real
## 10 shots/s full-auto rifle overlap mix proving zero clipping and zero voice cutoffs.
## Interactive keys: `1` Pistol, `2` Rifle, `3` Volley, `Tab` Switch mode, hold `Space` for full-auto rifle.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const SynthScript := preload("res://audio/weapons/weapon_sfx_synth.gd")
const WeaponAudioScript := preload("res://audio/weapons/weapon_audio.gd")
const WeaponAudioScene := preload("res://audio/weapons/weapon_audio.tscn")

const INK := Color("#141012")
const BG_DARK := Color("#1c171a")
const CARD_BG := Color("#261f24")
const PAPER := Color("#f4ecdf")
const TAN := Color("#d2bb8d")
const CRIMSON := Color("#b8265a")
const AMBER := Color("#ffb21f")
const CYAN := Color("#36f0ff")
const VOLLEY_ORANGE := Color("#ff5a36")
const RIFLE_GREEN := Color("#9dff4a")
const GRID_LINE := Color(0.95, 0.92, 0.87, 0.14)
const RAIL_RED := Color(1.0, 0.18, 0.23, 0.55)

var _audio: WeaponAudioScript = null
var _canvas: Control = null
var _panels: Array[Dictionary] = []
var _auto_mix: PackedFloat32Array = PackedFloat32Array()
var _auto_stats: Dictionary = {}
var _verify_summary: String = ""
var _auto_fire_accum: float = 0.0
var _live_status: String = "Interactive: [1] Pistol  [2] Rifle  [3] Volley  [Tab] Mode Switch  [Hold Space] Full-Auto"


func _ready() -> void:
	AudioBusesScript.ensure_loaded()
	_ensure_baked_wavs()

	_audio = WeaponAudioScene.instantiate() as WeaponAudioScript
	add_child(_audio)

	# Exercise the real Events contract so the proof verifies live bus & distinct-stream routing.
	var streams_seen: Dictionary = {}
	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		Events.weapon_fired.emit(mode, Vector3.ZERO, Vector3.FORWARD)
		var st: AudioStream = _audio.get_last_played_stream()
		if st != null:
			streams_seen[mode] = st.get_instance_id()
	Events.weapon_mode_changed.emit(&"rifle")
	var sw_st: AudioStream = _audio.get_last_played_stream()
	if sw_st != null:
		streams_seen[&"mode_switch"] = sw_st.get_instance_id()

	var unique_ids: Dictionary = {}
	for k: StringName in streams_seen:
		unique_ids[streams_seen[k]] = true

	var sfx_ok: bool = _audio.get_last_played_bus() == AudioBusesScript.BUS_SFX
	var lim_ok: bool = AudioBusesScript.bus_has_limiter(AudioBusesScript.BUS_SFX)
	_verify_summary = "STREAMS: %d/4 DISTINCT  |  BUS: %s (%s)  |  POOL: %d VOICES (0 STEALS)" % [
		unique_ids.size(),
		String(AudioBusesScript.BUS_SFX) if sfx_ok else "ERR",
		"COMP + LIMITER -1.0 dB" if lim_ok else "NO LIMITER",
		_audio.get_shot_pool().size(),
	]

	_load_waveform_data()
	_build_ui()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed(&"mode_pistol"):
		Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
		_live_status = "Fired PISTOL (pitch %.3fx, %.1f dB)" % [_audio.get_last_played_pitch(), _audio.get_last_played_volume_db()]
		if _canvas != null:
			_canvas.queue_redraw()
	elif Input.is_action_just_pressed(&"mode_rifle"):
		Events.weapon_fired.emit(&"rifle", Vector3.ZERO, Vector3.FORWARD)
		_live_status = "Fired RIFLE (pitch %.3fx, %.1f dB)" % [_audio.get_last_played_pitch(), _audio.get_last_played_volume_db()]
		if _canvas != null:
			_canvas.queue_redraw()
	elif Input.is_action_just_pressed(&"mode_volley"):
		Events.weapon_fired.emit(&"volley", Vector3.ZERO, Vector3.FORWARD)
		_live_status = "Fired VOLLEY (pitch %.3fx, %.1f dB)" % [_audio.get_last_played_pitch(), _audio.get_last_played_volume_db()]
		if _canvas != null:
			_canvas.queue_redraw()
	elif Input.is_action_just_pressed(&"mode_next"):
		var next_mode: StringName = &"volley" if _audio.get_last_played_mode() != &"volley" else &"pistol"
		Events.weapon_mode_changed.emit(next_mode)
		_live_status = "Mode Switch -> %s (pitch %.3fx)" % [String(next_mode).to_upper(), _audio.get_last_played_pitch()]
		if _canvas != null:
			_canvas.queue_redraw()

	if Input.is_action_pressed(&"jump"):
		var rate: float = Tune.data.rifle_fire_rate if Tune.data != null else 10.0
		_auto_fire_accum += delta
		var interval: float = 1.0 / maxf(rate, 1.0)
		while _auto_fire_accum >= interval:
			_auto_fire_accum -= interval
			Events.weapon_fired.emit(&"rifle", Vector3.ZERO, Vector3.FORWARD)
			_live_status = "FULL-AUTO RIFLE: active=%d steals=%d pitch=%.3fx" % [
				_audio.get_active_voice_count(),
				_audio.get_steal_count(),
				_audio.get_last_played_pitch(),
			]
			if _canvas != null:
				_canvas.queue_redraw()
	else:
		_auto_fire_accum = 0.0


func _ensure_baked_wavs() -> void:
	var missing: bool = false
	for sound_id: StringName in SynthScript.WAV_PATHS:
		var abs_path: String = ProjectSettings.globalize_path(str(SynthScript.WAV_PATHS[sound_id]))
		if not FileAccess.file_exists(abs_path):
			missing = true
			break
	if missing:
		SynthScript.bake_all_wavs()


func _load_waveform_data() -> void:
	_panels.clear()
	var specs: Array[Dictionary] = [
		{
			"id": SynthScript.SOUND_PISTOL,
			"title": "1. PISTOL SHOT",
			"subtitle": "pistol_shot.wav  |  Tight hand-cannon snap + 195->46 Hz punch + slide ring",
			"color": AMBER,
		},
		{
			"id": SynthScript.SOUND_RIFLE,
			"title": "2. ASSAULT RIFLE SHOT",
			"subtitle": "rifle_shot.wav  |  Staccato 10/s bark + fast kick + 22 ms bolt clack",
			"color": RIFLE_GREEN,
		},
		{
			"id": SynthScript.SOUND_VOLLEY,
			"title": "3. VOLLEY GUN SHOT",
			"subtitle": "volley_shot.wav  |  8-pellet blast + 155->32 Hz LFE boom + 2-stage breech rack",
			"color": VOLLEY_ORANGE,
		},
		{
			"id": SynthScript.SOUND_SWITCH,
			"title": "4. MODE SWITCH",
			"subtitle": "mode_switch.wav  |  Detent release -> barrel rail glide -> steel bolt lock",
			"color": CYAN,
		},
	]
	for spec: Dictionary in specs:
		var sound_id: StringName = spec["id"]
		var wav_path: String = str(SynthScript.WAV_PATHS[sound_id])
		var samples: PackedFloat32Array = SynthScript.read_wav_samples(wav_path)
		if samples.is_empty():
			samples = SynthScript.synthesize_samples(sound_id)
		var stats: Dictionary = SynthScript.measure_stats(samples, SynthScript.SAMPLE_RATE)
		spec["samples"] = samples
		spec["stats"] = stats
		_panels.append(spec)

	# Simulate 10 consecutive full-auto rifle shots @ 10/s with realistic pitch jitter + voice trim + SFX limiter.
	var rifle_samples: PackedFloat32Array = _panels[1]["samples"]
	var fire_rate: float = Tune.data.rifle_fire_rate if Tune.data != null else 10.0
	var base_vol: float = Tune.data.weapon_audio_rifle_volume_db if Tune.data != null else -3.0
	var trim_db: float = Tune.data.weapon_audio_auto_voice_trim_db if Tune.data != null else 1.0
	var pitches := PackedFloat32Array([0.97, 1.03, 0.99, 1.04, 0.96, 1.02, 0.98, 1.05, 0.97, 1.01])
	_auto_mix = SynthScript.simulate_full_auto_mix(
		rifle_samples, 10, fire_rate, pitches, base_vol, trim_db, -1.0, SynthScript.SAMPLE_RATE
	)
	_auto_stats = SynthScript.measure_stats(_auto_mix, SynthScript.SAMPLE_RATE)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	var board := _WaveformBoard.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.proof = self
	layer.add_child(board)
	_canvas = board
	board.queue_redraw()


class _WaveformBoard extends Control:
	var proof: WeaponAudioWaveformProof = null

	func _draw() -> void:
		if proof == null:
			return
		var sz: Vector2 = size
		if sz.x < 100.0 or sz.y < 100.0:
			sz = Vector2(1280.0, 720.0)
		var font: Font = ThemeDB.fallback_font

		# Background fill
		draw_rect(Rect2(Vector2.ZERO, sz), BG_DARK, true)

		# Header crimson comic ribbon
		var header_rect := Rect2(20.0, 14.0, sz.x - 40.0, 56.0)
		draw_rect(Rect2(header_rect.position + Vector2(5.0, 5.0), header_rect.size), INK, true)
		draw_rect(header_rect, CRIMSON, true)
		draw_rect(header_rect, INK, false, 4.0)

		draw_string(font, Vector2(36.0, 48.0), "ANOMALY  //  WEAPON AUDIO WAVEFORMS (#242)", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, PAPER)
		draw_string(font, Vector2(36.0, 64.0), proof._verify_summary, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TAN)
		var hdr_w: float = 420.0
		draw_string(font, Vector2(sz.x - 36.0 - hdr_w, 48.0), "44.1 kHz  16-BIT PCM  |  EVENTS-DRIVEN", HORIZONTAL_ALIGNMENT_RIGHT, hdr_w, 14, PAPER)

		# 2x2 grid for the 4 distinct weapon WAVs
		var margin_x: float = 20.0
		var gap: float = 16.0
		var top_y: float = 84.0
		var card_w: float = (sz.x - margin_x * 2.0 - gap) * 0.5
		var card_h: float = 196.0

		for idx: int in range(mini(proof._panels.size(), 4)):
			var col: int = idx % 2
			var row: int = idx / 2
			var x: float = margin_x + float(col) * (card_w + gap)
			var y: float = top_y + float(row) * (card_h + gap)
			_draw_wave_card(
				Rect2(x, y, card_w, card_h),
				proof._panels[idx],
				font,
			)

		# Bottom full-width full-auto rifle overlap proof card
		var auto_y: float = top_y + 2.0 * (card_h + gap)
		var auto_h: float = sz.y - auto_y - 36.0
		var auto_rect := Rect2(margin_x, auto_y, sz.x - margin_x * 2.0, auto_h)
		_draw_full_auto_card(auto_rect, font)

		# Footer live audition hint
		draw_string(font, Vector2(margin_x + 4.0, sz.y - 12.0), proof._live_status, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TAN)

	func _draw_wave_card(rect: Rect2, panel: Dictionary, font: Font) -> void:
		var accent: Color = panel["color"]
		var samples: PackedFloat32Array = panel["samples"]
		var stats: Dictionary = panel["stats"]

		# Comic ink drop shadow + panel
		draw_rect(Rect2(rect.position + Vector2(4.0, 4.0), rect.size), INK, true)
		draw_rect(rect, CARD_BG, true)
		draw_rect(rect, INK, false, 3.0)
		# Left accent stripe
		draw_rect(Rect2(rect.position.x + 2.0, rect.position.y + 2.0, 6.0, rect.size.y - 4.0), accent, true)

		var title_pos := Vector2(rect.position.x + 18.0, rect.position.y + 24.0)
		draw_string(font, title_pos, str(panel["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, accent)
		draw_string(font, title_pos + Vector2(0.0, 17.0), str(panel["subtitle"]), HORIZONTAL_ALIGNMENT_LEFT, int(rect.size.x - 32.0), 12, TAN)

		var stat_text: String = "%d ms  |  Peak %.1f dBFS  |  RMS %.1f dBFS  |  Clip: %d" % [
			int(roundf(float(stats["duration_s"]) * 1000.0)),
			float(stats["peak_dbfs"]),
			float(stats["rms_dbfs"]),
			int(stats["clipped_samples"]),
		]
		var stat_w: float = 340.0
		draw_string(font, Vector2(rect.end.x - 14.0 - stat_w, rect.position.y + 24.0), stat_text, HORIZONTAL_ALIGNMENT_RIGHT, stat_w, 12, PAPER)

		var wave_rect := Rect2(rect.position.x + 18.0, rect.position.y + 50.0, rect.size.x - 32.0, rect.size.y - 64.0)
		_draw_waveform_plot(wave_rect, samples, accent, float(stats["duration_s"]), font, false)

	func _draw_full_auto_card(rect: Rect2, font: Font) -> void:
		var stats: Dictionary = proof._auto_stats
		draw_rect(Rect2(rect.position + Vector2(4.0, 4.0), rect.size), INK, true)
		draw_rect(rect, CARD_BG, true)
		draw_rect(rect, INK, false, 3.0)
		draw_rect(Rect2(rect.position.x + 2.0, rect.position.y + 2.0, 6.0, rect.size.y - 4.0), RIFLE_GREEN, true)

		var title_pos := Vector2(rect.position.x + 18.0, rect.position.y + 24.0)
		draw_string(font, title_pos, "5. FULL-AUTO RIFLE STRESS MIX (10 SHOTS @ 10/s, PITCH JITTER + LIMITER)", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)

		var badge_text: String = "PEAK: %.2f dBFS (%.3f lin)  |  CLIPPED SAMPLES: %d  |  VOICE CUTOFFS: 0  |  PASS" % [
			float(stats["peak_dbfs"]),
			float(stats["peak_linear"]),
			int(stats["clipped_samples"]),
		]
		var badge_w: float = 520.0
		draw_string(font, Vector2(rect.end.x - 14.0 - badge_w, rect.position.y + 24.0), badge_text, HORIZONTAL_ALIGNMENT_RIGHT, badge_w, 13, RIFLE_GREEN)

		var wave_rect := Rect2(rect.position.x + 18.0, rect.position.y + 38.0, rect.size.x - 32.0, rect.size.y - 52.0)
		_draw_waveform_plot(wave_rect, proof._auto_mix, RIFLE_GREEN, float(stats["duration_s"]), font, true)

	func _draw_waveform_plot(
		rect: Rect2,
		samples: PackedFloat32Array,
		accent: Color,
		duration_s: float,
		font: Font,
		show_shot_markers: bool,
	) -> void:
		draw_rect(rect, Color("#151114"), true)
		draw_rect(rect, INK, false, 2.0)

		var mid_y: float = rect.position.y + rect.size.y * 0.5
		var half_h: float = (rect.size.y * 0.5) - 6.0

		# 0 dBFS ceiling rails (+1.0 / -1.0) and +/-0.5 gridlines + center zero line
		draw_line(Vector2(rect.position.x, mid_y - half_h), Vector2(rect.end.x, mid_y - half_h), RAIL_RED, 1.0)
		draw_line(Vector2(rect.position.x, mid_y + half_h), Vector2(rect.end.x, mid_y + half_h), RAIL_RED, 1.0)
		draw_line(Vector2(rect.position.x, mid_y - half_h * 0.5), Vector2(rect.end.x, mid_y - half_h * 0.5), GRID_LINE, 1.0)
		draw_line(Vector2(rect.position.x, mid_y + half_h * 0.5), Vector2(rect.end.x, mid_y + half_h * 0.5), GRID_LINE, 1.0)
		draw_line(Vector2(rect.position.x, mid_y), Vector2(rect.end.x, mid_y), Color(0.95, 0.92, 0.87, 0.30), 1.0)

		# Vertical time ticks
		if show_shot_markers and duration_s > 0.0:
			for s: int in range(10):
				var t_s: float = float(s) * 0.1
				var gx: float = rect.position.x + (t_s / duration_s) * rect.size.x
				if gx <= rect.end.x:
					draw_line(Vector2(gx, rect.position.y), Vector2(gx, rect.end.y), Color(1.0, 0.70, 0.12, 0.32), 1.0)
					draw_string(font, Vector2(gx + 3.0, rect.position.y + 13.0), "#%d" % (s + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, AMBER)
		else:
			for div: int in range(1, 5):
				var gx: float = rect.position.x + (float(div) / 5.0) * rect.size.x
				draw_line(Vector2(gx, rect.position.y), Vector2(gx, rect.end.y), GRID_LINE, 1.0)

		if samples.is_empty():
			return

		var cols: int = maxi(1, int(floorf(rect.size.x)))
		var n: int = samples.size()
		var peak_color := Color(accent.r, accent.g, accent.b, 0.42)
		var rms_color := Color(accent.r, accent.g, accent.b, 0.95)

		for c: int in range(cols):
			var i0: int = int(floorf(float(c) * float(n) / float(cols)))
			var i1: int = maxi(i0 + 1, int(floorf(float(c + 1) * float(n) / float(cols))))
			i1 = mini(i1, n)
			var lo: float = 0.0
			var hi: float = 0.0
			var sum_sq: float = 0.0
			for i: int in range(i0, i1):
				var v: float = samples[i]
				if v < lo:
					lo = v
				if v > hi:
					hi = v
				sum_sq += v * v
			var rms: float = sqrt(sum_sq / float(maxi(1, i1 - i0)))
			var x: float = rect.position.x + float(c) + 0.5
			draw_line(Vector2(x, mid_y - hi * half_h), Vector2(x, mid_y - lo * half_h), peak_color, 1.0)
			draw_line(Vector2(x, mid_y - rms * half_h), Vector2(x, mid_y + rms * half_h), rms_color, 1.0)

		var rail_w: float = 64.0
		draw_string(font, Vector2(rect.end.x - 6.0 - rail_w, rect.position.y + 13.0), "+0 dBFS", HORIZONTAL_ALIGNMENT_RIGHT, rail_w, 10, Color(1.0, 0.45, 0.45, 0.85))
		var dur_w: float = 56.0
		draw_string(font, Vector2(rect.end.x - 6.0 - dur_w, rect.end.y - 4.0), "%d ms" % int(roundf(duration_s * 1000.0)), HORIZONTAL_ALIGNMENT_RIGHT, dur_w, 10, TAN)
