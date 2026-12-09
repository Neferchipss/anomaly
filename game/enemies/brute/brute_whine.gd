class_name BruteWhine
extends RefCounted
## Synthesized rising gatling spin-up whine (no asset files). Pitch climbs ~90 -> ~1100 Hz over
## `duration_s` with a growing harmonic and a ratchet flutter that speeds up, ending loudest, so it
## reads as "spooling" and never as the decaying parry chime.

const SAMPLE_RATE := 22050


static func build(duration_s: float = 1.0) -> AudioStreamWAV:
	var n: int = int(duration_s * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase: float = 0.0
	var flutter_phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / float(n)
		var freq: float = lerpf(90.0, 1100.0, t * t)
		phase += TAU * freq / float(SAMPLE_RATE)
		flutter_phase += TAU * lerpf(8.0, 40.0, t) / float(SAMPLE_RATE)
		var tone: float = sin(phase) * 0.55 + sin(phase * 2.01) * 0.25 * t + sin(phase * 3.0) * 0.1 * t
		var flutter: float = 0.8 + 0.2 * sin(flutter_phase)
		var env: float = clampf(t * 6.0, 0.0, 1.0) * (0.25 + 0.75 * t)
		var sample: int = int(clampf(tone * flutter * env, -1.0, 1.0) * 32767.0 * 0.8)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
