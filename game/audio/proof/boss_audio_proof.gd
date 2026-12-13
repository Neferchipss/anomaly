extends Control
## Proof sheet (#559, recorded takes #877): every boss cue's first take as its real waveform, decoded
## by the engine, with trigger, take count, length and level. Cyan rows are the parry family.

const BossAudioScript := preload("res://audio/boss_audio.gd")

const TRIGGERS: Dictionary = {
	&"slam_windup": "arm attack_started(slam)", &"slam_impact": "slam + tell time",
	&"sweep_horn": "arm attack_started(sweep)", &"arm_sweep_whoosh": "arm strike_started(sweep)",
	&"jab_chime": "arm attack_started(jab)", &"arm_jab_hit": "arm attack_landed(jab)",
	&"arm_hurt": "knuckle damaged", &"arm_tear": "arm destroyed", &"petals_drop": "core petals_dropped",
	&"geyser_crack": "geyser_started", &"geyser_erupt": "geyser column_started",
	&"plasma_chime": "core attack_started(plasma)", &"plasma_bolt_fly": "core bolt_fired (loop)",
	&"plasma_impact": "bolt impacted", &"flame_roar": "core attack_started(breath)",
	&"cable_groan": "cable taut_changed(true)", &"lash_chime": "cable lashed",
	&"lash_crack": "lashed + tell time", &"cable_cut": "cable cut", &"iris_open": "core iris_opened",
	&"core_hurt": "valve / iris damaged", &"core_crash": "last anchor cut",
	&"phase_horn": "boss_phase_changed", &"end_silence": "boss_defeated", &"intro_wake": "boss_started",
	&"window_open": "boss_window", &"slag_flood_loop": "stage slag_changed (loop)",
	&"supply_drop": "stage refill_dropped",
}
const ROW_H := 29.0
const TOP := 66.0
const WAVE_X := 560.0
const WAVE_W := 1020.0
const LONGEST_S := 4.0
const CHIME_COLOR := Color(0.2, 0.9, 1.0)
const OTHER_COLOR := Color(0.93, 0.87, 0.74)


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var rate: float = AudioServer.get_mix_rate()
	draw_rect(Rect2(Vector2.ZERO, Vector2(1600.0, 900.0)), Color(0.08, 0.07, 0.07))
	_text(font, Vector2(20.0, 28.0), "Boss sound set (#877): %d recorded cues on the SFX bus. Cyan = parry chime family. One 4 s time axis." % BossAudioScript.SOUND_IDS.size(), Color.WHITE, 20)
	_text(font, Vector2(20.0, 54.0), "cue", Color.GRAY)
	_text(font, Vector2(170.0, 54.0), "plays on", Color.GRAY)
	_text(font, Vector2(390.0, 54.0), "takes / length / dB", Color.GRAY)
	var row: int = 0
	for cue: StringName in BossAudioScript.SOUND_IDS:
		var takes: Array = BossAudioScript.takes_of(cue)
		var color: Color = CHIME_COLOR if cue in BossAudioScript.CHIME_CUES else OTHER_COLOR
		var mid: float = TOP + ROW_H * row + ROW_H * 0.5
		row += 1
		_text(font, Vector2(20.0, mid + 5.0), String(cue), color, 14)
		_text(font, Vector2(170.0, mid + 5.0), TRIGGERS.get(cue, "?"), color, 13)
		if takes.is_empty():
			_text(font, Vector2(390.0, mid + 5.0), "NO FILE", Color.RED, 14)
			continue
		var stream := takes[0] as AudioStream
		_text(font, Vector2(390.0, mid + 5.0), "%d   %.2f s   %+.0f" % [takes.size(), stream.get_length(),
				BossAudioScript.CUE_DB[cue]], color, 14)
		var playback: AudioStreamPlayback = stream.instantiate_playback()
		playback.start()
		var frames: PackedVector2Array = playback.mix_audio(1.0, int(minf(stream.get_length(), LONGEST_S) * rate))
		var per_px: int = int(LONGEST_S * rate / WAVE_W)
		var x: int = 0
		for start: int in range(0, frames.size(), per_px):
			var top_v: float = 0.0
			for i: int in range(start, mini(start + per_px, frames.size())):
				top_v = maxf(top_v, absf(frames[i].x))
			var h: float = maxf(top_v * ROW_H * 0.48, 0.5)
			draw_line(Vector2(WAVE_X + x, mid - h), Vector2(WAVE_X + x, mid + h), color)
			x += 1


func _text(font: Font, at: Vector2, text: String, color: Color, size_px: int = 16) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size_px, color)
