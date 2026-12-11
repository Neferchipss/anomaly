class_name BossCoreAudio
extends RefCounted
## The Core's two tell cues: the rising plasma chime and the furnace roar. Gameplay preloads the baked
## WAVs below; `build_chime` / `build_roar` are for `audio/sfx/boss/bake.gd` only (never called in game).

## Baked at the default tell lengths (`boss_core_plasma_tell_s` 0.9 s, `boss_core_breath_tell_s` 1.0 s).
## The one place to point at other files (the ElevenLabs pass, #732, swaps them here).
const CHIME_WAV: AudioStreamWAV = preload("res://audio/sfx/boss/core_chime.wav")
const ROAR_WAV: AudioStreamWAV = preload("res://audio/sfx/boss/core_roar.wav")

const SAMPLE_RATE := 22050


## Cyan tell chime: a bright sine climbing ~500 -> ~1500 Hz over `duration_s`, ending loudest.
static func build_chime(duration_s: float = 0.9) -> AudioStreamWAV:
	var n: int = int(duration_s * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / float(n)
		phase += TAU * lerpf(500.0, 1500.0, t * t) / float(SAMPLE_RATE)
		var tone: float = sin(phase) * 0.6 + sin(phase * 2.0) * 0.25 + sin(phase * 3.0) * 0.1
		var env: float = clampf(t * 12.0, 0.0, 1.0) * (0.35 + 0.65 * t)
		data.encode_s16(i * 2, int(clampf(tone * env, -1.0, 1.0) * 32767.0 * 0.7))
	return _wav(data)


## Furnace roar: low growl plus rough noise, swelling over `duration_s`.
static func build_roar(duration_s: float = 1.0) -> AudioStreamWAV:
	var n: int = int(duration_s * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 555
	var phase: float = 0.0
	var smooth: float = 0.0
	for i: int in n:
		var t: float = float(i) / float(n)
		phase += TAU * lerpf(48.0, 80.0, t) / float(SAMPLE_RATE)
		smooth = lerpf(smooth, rng.randf_range(-1.0, 1.0), 0.35)
		var growl: float = signf(sin(phase)) * 0.35 + sin(phase * 1.5) * 0.25
		var env: float = clampf(t * 8.0, 0.0, 1.0) * (0.4 + 0.6 * sin(t * PI * 0.5))
		data.encode_s16(i * 2, int(clampf((growl + smooth * 0.5) * env, -1.0, 1.0) * 32767.0 * 0.8))
	return _wav(data)


static func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
