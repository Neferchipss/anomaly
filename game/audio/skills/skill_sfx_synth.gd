class_name SkillSfxSynth
extends RefCounted
## Procedural SFX for the four skill-tree effects (#526): 22.05 kHz 16-bit mono `AudioStreamWAV`,
## built once and cached (no WAV files, like the other lane:feel synths).
##   deadeye_tick(count) : bright glass tick, pitch climbs with the streak; the 3rd adds a chime
##   deadeye_pierce      : rising zip + sharp crack
##   domino_ripple       : two low thumps with a gritty skitter
##   comet_slam          : sub drop + crack + short debris rattle
##   second_round_load   : metal clack-clack + warm hot swell

const SAMPLE_RATE: int = 22050
const PEAK_TARGET: float = 0.85

static var _cache: Dictionary = {}


static func deadeye_tick(count: int) -> AudioStreamWAV:
	var c: int = clampi(count, 1, 3)
	return _cached("tick%d" % c, func() -> AudioStreamWAV: return _build_tick(c))


static func deadeye_pierce() -> AudioStreamWAV:
	return _cached("pierce", _build_pierce)


static func domino_ripple() -> AudioStreamWAV:
	return _cached("domino", _build_domino)


static func comet_slam() -> AudioStreamWAV:
	return _cached("comet", _build_comet)


static func second_round_load() -> AudioStreamWAV:
	return _cached("second_round", _build_second_round)


static func measure(stream: AudioStreamWAV) -> Dictionary:
	var n: int = stream.data.size() / 2
	var peak: float = 0.0
	for i: int in range(n):
		peak = maxf(peak, absf(float(stream.data.decode_s16(i * 2)) / 32768.0))
	return {"peak": peak, "duration_s": float(n) / float(stream.mix_rate), "sample_count": n}


static func _cached(key: String, builder: Callable) -> AudioStreamWAV:
	if not _cache.has(key):
		_cache[key] = builder.call()
	return _cache[key] as AudioStreamWAV


static func _buffer(duration_s: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(duration_s * SAMPLE_RATE))
	return buf


static func _env(i: int, attack_s: float, decay_s: float) -> float:
	var s: float = float(i) / float(SAMPLE_RATE)
	return minf(s / maxf(attack_s, 0.0002), 1.0) * exp(-s / decay_s)


## Adds a decaying tone burst starting at `at_s`.
static func _tone(buf: PackedFloat32Array, at_s: float, freq0: float, freq1: float, len_s: float, decay_s: float, gain: float, square_mix: float = 0.0) -> void:
	var start: int = int(at_s * SAMPLE_RATE)
	var n: int = int(len_s * SAMPLE_RATE)
	var phase: float = 0.0
	for k: int in range(n):
		var i: int = start + k
		if i >= buf.size():
			break
		var f: float = lerpf(freq0, freq1, float(k) / float(maxi(n, 1)))
		phase += TAU * f / float(SAMPLE_RATE)
		var s: float = sin(phase)
		s = lerpf(s, signf(s), square_mix)
		buf[i] += s * _env(k, 0.002, decay_s) * gain


## Adds a decaying noise burst (one-pole low-pass `smooth` 0..1, higher = darker).
static func _noise(buf: PackedFloat32Array, at_s: float, len_s: float, decay_s: float, gain: float, smooth: float, rng: RandomNumberGenerator) -> void:
	var start: int = int(at_s * SAMPLE_RATE)
	var n: int = int(len_s * SAMPLE_RATE)
	var lp: float = 0.0
	for k: int in range(n):
		var i: int = start + k
		if i >= buf.size():
			break
		lp = lerpf(rng.randf_range(-1.0, 1.0), lp, smooth)
		buf[i] += lp * _env(k, 0.0008, decay_s) * gain


static func _to_stream(buf: PackedFloat32Array) -> AudioStreamWAV:
	var peak: float = 0.0001
	for v: float in buf:
		peak = maxf(peak, absf(v))
	var norm: float = PEAK_TARGET / peak
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i: int in range(buf.size()):
		bytes.encode_s16(i * 2, int(clampf(tanh(buf[i] * norm * 1.2) / tanh(1.2), -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


static func _build_tick(count: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5260 + count
	var buf: PackedFloat32Array = _buffer(0.34 if count >= 3 else 0.16)
	var f: float = 1500.0 * pow(1.1892, float(count - 1))
	_tone(buf, 0.0, f, f * 0.98, 0.14, 0.03, 0.8, 0.15)
	_noise(buf, 0.0, 0.01, 0.003, 0.5, 0.2, rng)
	if count >= 3:
		_tone(buf, 0.05, f * 1.5, f * 1.5, 0.28, 0.09, 0.55)
		_tone(buf, 0.05, f * 2.0, f * 2.0, 0.28, 0.07, 0.3)
	return _to_stream(buf)


static func _build_pierce() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5261
	var buf: PackedFloat32Array = _buffer(0.30)
	_tone(buf, 0.0, 700.0, 3600.0, 0.16, 0.07, 0.55, 0.3)
	_noise(buf, 0.0, 0.2, 0.05, 0.45, 0.25, rng)
	_noise(buf, 0.0, 0.02, 0.006, 0.9, 0.0, rng)
	_tone(buf, 0.0, 180.0, 60.0, 0.12, 0.04, 0.6)
	return _to_stream(buf)


static func _build_domino() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5262
	var buf: PackedFloat32Array = _buffer(0.46)
	_tone(buf, 0.0, 130.0, 52.0, 0.2, 0.07, 0.9)
	_tone(buf, 0.11, 110.0, 44.0, 0.22, 0.08, 0.7)
	_noise(buf, 0.0, 0.05, 0.015, 0.5, 0.55, rng)
	_noise(buf, 0.11, 0.05, 0.015, 0.4, 0.55, rng)
	for j: int in range(5):
		_noise(buf, 0.16 + 0.05 * float(j), 0.03, 0.01, 0.18, 0.1, rng)
	return _to_stream(buf)


static func _build_comet() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5263
	var buf: PackedFloat32Array = _buffer(0.62)
	_tone(buf, 0.0, 150.0, 34.0, 0.4, 0.15, 1.0)
	_noise(buf, 0.0, 0.03, 0.008, 0.9, 0.05, rng)
	_noise(buf, 0.0, 0.3, 0.1, 0.5, 0.7, rng)
	for j: int in range(6):
		_noise(buf, 0.12 + 0.06 * float(j), 0.04, 0.012, 0.2 * (1.0 - float(j) * 0.12), 0.15, rng)
	return _to_stream(buf)


static func _build_second_round() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5264
	var buf: PackedFloat32Array = _buffer(0.40)
	_tone(buf, 0.0, 900.0, 520.0, 0.06, 0.015, 0.8, 0.5)
	_noise(buf, 0.0, 0.02, 0.005, 0.7, 0.1, rng)
	_tone(buf, 0.09, 620.0, 360.0, 0.07, 0.018, 0.9, 0.5)
	_noise(buf, 0.09, 0.02, 0.005, 0.8, 0.1, rng)
	_tone(buf, 0.17, 220.0, 520.0, 0.22, 0.12, 0.45)
	_tone(buf, 0.17, 440.0, 1040.0, 0.22, 0.09, 0.25)
	return _to_stream(buf)
