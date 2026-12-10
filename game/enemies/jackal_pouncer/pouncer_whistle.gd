extends AudioStreamPlayer3D
## Placeholder crouch cue (lane `feel` replaces it): a synthesised whistle rising two octaves over
## exactly the tell duration. The parry cue is the short thwip + chime of `play_chime()`, which the
## Pouncer calls 0.15 s before predicted contact, so the parry is timed by that, not by the whistle.

const MIX_RATE := 22050
const START_HZ := 500.0
const END_HZ := 2000.0


func play_rising(duration_s: float) -> void:
	stream = _make_sweep(duration_s)
	play()


func _make_sweep(duration_s: float) -> AudioStreamWAV:
	var count: int = int(duration_s * MIX_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i: int in count:
		var t: float = float(i) / float(count)
		phase += TAU * START_HZ * pow(END_HZ / START_HZ, t) / float(MIX_RATE)
		var envelope: float = clampf(t * 12.0, 0.0, 1.0) * lerpf(0.35, 1.0, t)
		data.encode_s16(i * 2, int(sin(phase) * envelope * 12000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.data = data
	return wav


## Short "thwip" (downward chirp) plus a bell-like chime, ~0.2 s: the parry cue.
func play_chime() -> void:
	stream = build_chime()
	play()


static func build_chime() -> AudioStreamWAV:
	var count: int = int(0.2 * MIX_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var chirp_phase: float = 0.0
	for i: int in count:
		var t: float = float(i) / float(MIX_RATE)
		chirp_phase += TAU * lerpf(3200.0, 1200.0, minf(t / 0.06, 1.0)) / float(MIX_RATE)
		var thwip: float = sin(chirp_phase) * exp(-t * 55.0) * 0.6
		var chime: float = (sin(TAU * 1760.0 * t) + 0.5 * sin(TAU * 2637.0 * t)) * exp(-t * 18.0) * clampf(t * 400.0, 0.0, 1.0) * 0.5
		data.encode_s16(i * 2, int(clampf(thwip + chime, -1.0, 1.0) * 12000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.data = data
	return wav
