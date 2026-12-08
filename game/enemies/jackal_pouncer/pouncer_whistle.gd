extends AudioStreamPlayer3D
## Placeholder crouch cue (lane `feel` replaces it): a synthesised whistle rising two octaves over
## exactly the tell duration, so the leap can be timed by ear.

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
