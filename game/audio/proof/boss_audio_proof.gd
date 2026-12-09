extends Control
## Proof sheet (#559): every boss cue as its real waveform with trigger, length, peak, level and the
## share of its energy on the parry-chime pitches. Cyan rows are the parry family.

const SynthScript := preload("res://audio/sfx/boss/boss_sfx_synth.gd")
const BossAudioScript := preload("res://audio/boss_audio.gd")

const TRIGGERS: Dictionary = {
	&"slam_windup": "arm attack_started(slam)", &"slam_impact": "slam + tell time",
	&"sweep_horn": "arm attack_started(sweep)", &"jab_chime": "arm attack_started(jab)",
	&"arm_tear": "arm destroyed", &"petals_drop": "core petals_dropped",
	&"geyser_crack": "geyser_started", &"plasma_chime": "core attack_started(plasma)",
	&"flame_roar": "core attack_started(breath)", &"cable_groan": "cable taut_changed(true)",
	&"lash_chime": "cable lashed", &"lash_crack": "lashed + tell time",
	&"cable_cut": "cable cut", &"iris_open": "core iris_opened",
	&"core_crash": "last anchor cut", &"phase_horn": "boss_phase_changed",
	&"end_silence": "boss_defeated",
}
const ROW_H := 48.0
const TOP := 70.0
const WAVE_X := 600.0
const WAVE_W := 970.0
const LONGEST_S := 3.0
const CHIME_COLOR := Color(0.2, 0.9, 1.0)
const OTHER_COLOR := Color(0.93, 0.87, 0.74)


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, Vector2(1600.0, 900.0)), Color(0.08, 0.07, 0.07))
	_text(font, Vector2(20.0, 32.0), "Boss sound set (#559): 17 cues on the SFX bus. Cyan = parry chime family. Waveforms share one 3 s time axis.", Color.WHITE, 20)
	_text(font, Vector2(20.0, 60.0), "cue", Color.GRAY)
	_text(font, Vector2(150.0, 60.0), "plays on", Color.GRAY)
	_text(font, Vector2(360.0, 60.0), "length / peak / dB / chime share", Color.GRAY)
	for row: int in SynthScript.CUES.size():
		var cue: StringName = SynthScript.CUES[row]
		var wav: AudioStreamWAV = SynthScript.get_stream(cue)
		var color: Color = CHIME_COLOR if cue in SynthScript.CHIME_FAMILY else OTHER_COLOR
		var mid: float = TOP + ROW_H * row + ROW_H * 0.5
		var data: PackedByteArray = wav.data
		var count: int = data.size() >> 1
		var peak: float = 0.0
		var per_px: int = int(LONGEST_S * wav.mix_rate / WAVE_W)
		var x: int = 0
		for start: int in range(0, count, per_px):
			var top_v: float = 0.0
			for i: int in range(start, mini(start + per_px, count)):
				top_v = maxf(top_v, absf(data.decode_s16(i * 2) / 32768.0))
			peak = maxf(peak, top_v)
			var h: float = maxf(top_v * ROW_H * 0.46, 0.5)
			draw_line(Vector2(WAVE_X + x, mid - h), Vector2(WAVE_X + x, mid + h), color)
			x += 1
		_text(font, Vector2(20.0, mid + 5.0), String(cue), color)
		_text(font, Vector2(150.0, mid + 5.0), TRIGGERS.get(cue, "?"), color, 14)
		_text(font, Vector2(360.0, mid + 5.0), "%.2f s   %.2f   %+.0f   %.2f" % [
			wav.get_length(), peak, BossAudioScript.CUE_DB[cue], SynthScript.chime_ratio(wav)], color)


func _text(font: Font, at: Vector2, text: String, color: Color, size_px: int = 16) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size_px, color)
