extends AudioStreamPlayer3D
## Placeholder crouch cue (lane `feel` replaces it): a synthesised whistle rising two octaves over
## exactly the tell duration. The parry cue is the short thwip + chime of `play_chime()`, which the
## Pouncer calls 0.15 s before predicted contact, so the parry is timed by that, not by the whistle.

const MIX_RATE := 22050
## Baked by `res://audio/sfx/jackal_pouncer/bake.gd`: tell length in seconds, stream.
const WHISTLES: Array[Array] = [
	[0.5, preload("res://audio/sfx/jackal_pouncer/whistle_short.wav")],
	[0.7, preload("res://audio/sfx/jackal_pouncer/whistle_normal.wav")],
	[1.0, preload("res://audio/sfx/jackal_pouncer/whistle_long.wav")],
]
const CHIME: AudioStreamWAV = preload("res://audio/sfx/jackal_pouncer/chime.wav")


func play_rising(duration_s: float) -> void:
	stream = nearest_whistle(duration_s)
	play()


## The baked whistle (#786) whose length is nearest `duration_s`; nothing is synthesized at the tell.
static func nearest_whistle(duration_s: float) -> AudioStreamWAV:
	var best: Array = WHISTLES[0]
	for entry: Array in WHISTLES:
		if absf(entry[0] - duration_s) < absf(best[0] - duration_s):
			best = entry
	return best[1]


## Short "thwip" (downward chirp) plus a bell-like chime, ~0.2 s: the parry cue.
func play_chime() -> void:
	stream = CHIME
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
