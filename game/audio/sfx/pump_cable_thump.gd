extends RefCounted
## The cable's beat under your boots (#2138): a very low, soft double thump, built in code once and shared.

const RATE := 22050
const LENGTH_S := 0.62
## The second thud follows the first by this long (the wreck's double beat).
const SECOND_S := 0.34
const HZ := 46.0

static var _stream: AudioStreamWAV = null


static func stream() -> AudioStreamWAV:
	if _stream != null:
		return _stream
	var count: int = int(RATE * LENGTH_S)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		var t: float = float(i) / RATE
		var v: float = _thud(t) + 0.6 * _thud(t - SECOND_S)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	_stream = AudioStreamWAV.new()
	_stream.format = AudioStreamWAV.FORMAT_16_BITS
	_stream.mix_rate = RATE
	_stream.data = data
	return _stream


## A soft-edged sine that dies away in about a fifth of a second.
static func _thud(t: float) -> float:
	if t < 0.0:
		return 0.0
	return sin(TAU * HZ * t) * minf(t / 0.012, 1.0) * exp(-t * 16.0)
