extends RefCounted
## Procedural sounds of the dead outskirts (#328): looping wind-over-sand bed, loose sheet
## metal knocks, debris skitters and the distant wreck groan. Deterministic 16-bit mono PCM.
## Breakdown: `kb/references/traversal-ambience.md`.

const RATE: int = 22050
const WIND_LOOP_S: float = 16.0
const WIND_SEAM_S: float = 1.5
const KNOCK_VARIANTS: int = 3
const SKITTER_VARIANTS: int = 3
const GROAN_VARIANTS: int = 2

static var _cache: Dictionary = {} # StringName kind -> Array[AudioStreamWAV]


## `kind`: `&"wind"`, `&"knock"`, `&"skitter"` or `&"groan"`. Built once, then cached.
static func streams(kind: StringName) -> Array:
	if not _cache.has(kind):
		var out: Array = []
		match kind:
			&"wind":
				out.append(_to_wav(_wind(), 0.7, true))
			&"knock":
				for i: int in range(KNOCK_VARIANTS):
					out.append(_to_wav(_knock(i), 0.75, false))
			&"skitter":
				for i: int in range(SKITTER_VARIANTS):
					out.append(_to_wav(_skitter(i), 0.55, false))
			&"groan":
				for i: int in range(GROAN_VARIANTS):
					out.append(_to_wav(_groan(i), 0.8, false))
		_cache[kind] = out
	return _cache[kind]


## Samples of a stream built here, as floats in -1..1.
static func samples(wav: AudioStreamWAV) -> PackedFloat32Array:
	var data: PackedByteArray = wav.data
	var out := PackedFloat32Array()
	out.resize(data.size() >> 1)
	for i: int in range(out.size()):
		out[i] = float(data.decode_s16(i * 2)) / 32767.0
	return out


## Low rumble plus a gusting sand hiss. The extra tail is crossfaded over the head so it loops.
static func _wind() -> PackedFloat32Array:
	var rng := _rng(3280)
	var loop_n: int = int(WIND_LOOP_S * RATE)
	var seam_n: int = int(WIND_SEAM_S * RATE)
	var raw := PackedFloat32Array()
	raw.resize(loop_n + seam_n)
	var rumble: float = 0.0
	var low: float = 0.0
	var band: float = 0.0
	var hiss_low: float = 0.0
	for i: int in range(raw.size()):
		# Whole numbers of cycles per loop, so gusts line up across the seam.
		var phase: float = TAU * float(i) / float(loop_n)
		var gust: float = 0.6 + 0.25 * sin(phase * 2.0) + 0.15 * sin(phase * 5.0 + 1.7)
		var white: float = rng.randf_range(-1.0, 1.0)
		rumble += (white - rumble) * 0.025
		# Resonant band-pass whose pitch follows the gusts (the "howl").
		var f: float = 2.0 * sin(PI * (260.0 + 420.0 * gust * gust) / RATE)
		low += f * band
		band += f * (white - low - 0.45 * band)
		hiss_low += (white - hiss_low) * 0.45
		var grain: float = 0.7 + 0.3 * sin(phase * 23.0) * sin(phase * 7.0 + 0.4)
		var hiss: float = (white - hiss_low) * gust * gust * grain
		raw[i] = rumble * 1.8 + band * 0.22 * gust + hiss * 0.16
	var out := raw.slice(0, loop_n)
	for i: int in range(seam_n):
		var t: float = float(i) / float(seam_n)
		out[i] = raw[i] * sin(t * PI * 0.5) + raw[loop_n + i] * cos(t * PI * 0.5)
	return out


## One to three hits of a loose steel sheet: inharmonic modes plus a contact click.
static func _knock(variant: int) -> PackedFloat32Array:
	var rng := _rng(3290 + variant)
	var out := _buffer(1.8)
	var base: float = [150.0, 205.0, 118.0][variant]
	var hits: int = [1, 3, 2][variant]
	var ratios: Array[float] = [1.0, 2.31, 3.89, 6.12, 9.4]
	var at: float = 0.0
	var level: float = 1.0
	for _hit: int in range(hits):
		for m: int in range(ratios.size()):
			var freq: float = base * ratios[m] * rng.randf_range(0.97, 1.03)
			var decay: float = rng.randf_range(3.5, 5.0) * (1.0 + m * 0.6)
			_add_mode(out, at, freq, level / (1.0 + m * 0.7), decay)
		_add_noise(out, at, 0.012, level * 0.9, 0.6, rng)
		at += rng.randf_range(0.16, 0.34)
		level *= rng.randf_range(0.45, 0.75)
	return out


## Small stones running over sheet and sand: ticks that thin out and get quieter.
static func _skitter(variant: int) -> PackedFloat32Array:
	var rng := _rng(3300 + variant)
	var out := _buffer(1.5)
	var at: float = 0.0
	var gap: float = 0.025 + 0.012 * variant
	var level: float = 1.0
	while at < 1.3 and level > 0.08:
		_add_noise(out, at, rng.randf_range(0.006, 0.022), level * rng.randf_range(0.4, 1.0), rng.randf_range(0.25, 0.8), rng)
		_add_mode(out, at, rng.randf_range(900.0, 2600.0), level * 0.18, 55.0)
		at += gap * rng.randf_range(0.5, 1.8)
		gap *= 1.09
		level *= 0.88
	return out


## A huge hull bending far away: slowly sagging low tone, stick-slip creak, echo, muffled.
static func _groan(variant: int) -> PackedFloat32Array:
	var rng := _rng(3310 + variant)
	var out := _buffer(5.5)
	var base: float = [58.0, 47.0][variant]
	var phase: float = 0.0
	var creak_phase: float = 0.0
	var low_a: float = 0.0
	var band_a: float = 0.0
	var low_b: float = 0.0
	var band_b: float = 0.0
	var jitter: float = 0.0
	var voiced_s: float = 4.0
	for i: int in range(int(voiced_s * RATE)):
		var t: float = float(i) / RATE
		var u: float = t / voiced_s
		var env: float = pow(maxf(sin(PI * pow(u, 0.7)), 0.0), 1.5)
		jitter += (rng.randf_range(-1.0, 1.0) - jitter) * 0.004
		var freq: float = base * (1.18 - 0.34 * u + 0.05 * sin(TAU * 0.9 * t) + jitter * 0.6)
		phase = fposmod(phase + freq / RATE, 1.0)
		creak_phase = fposmod(creak_phase + (11.0 + 9.0 * u + jitter * 60.0) / RATE, 1.0)
		var source: float = (phase * 2.0 - 1.0) * (0.65 + 0.35 * pow(1.0 - creak_phase, 3.0))
		var f_a: float = 2.0 * sin(PI * (175.0 + 60.0 * u) / RATE)
		low_a += f_a * band_a
		band_a += f_a * (source - low_a - 0.12 * band_a)
		var f_b: float = 2.0 * sin(PI * (430.0 - 90.0 * u) / RATE)
		low_b += f_b * band_b
		band_b += f_b * (source - low_b - 0.08 * band_b)
		out[i] = env * (source * 0.35 + band_a * 0.22 + band_b * 0.09)
	# Echo off the dunes, then air absorption (one-pole low-pass near 900 Hz).
	var delay_n: int = int(0.43 * RATE)
	for i: int in range(delay_n, out.size()):
		out[i] += out[i - delay_n] * 0.38
	var lp: float = 0.0
	for i: int in range(out.size()):
		lp += (out[i] - lp) * 0.23
		out[i] = lp
	return out


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


static func _buffer(length_s: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length_s * RATE))
	return out


## Decaying sine starting at `at_s`; `decay` is the exponential rate in 1/s.
static func _add_mode(out: PackedFloat32Array, at_s: float, freq: float, amp: float, decay: float) -> void:
	var start: int = int(at_s * RATE)
	for i: int in range(start, out.size()):
		var t: float = float(i - start) / RATE
		var env: float = exp(-decay * t)
		if env < 0.002:
			break
		out[i] += sin(TAU * freq * t) * env * amp * minf(t / 0.002, 1.0)


## Short decaying noise burst; `brightness` 0..1 is the low-pass coefficient.
static func _add_noise(out: PackedFloat32Array, at_s: float, length_s: float, amp: float, brightness: float, rng: RandomNumberGenerator) -> void:
	var start: int = int(at_s * RATE)
	var count: int = mini(int(length_s * RATE), out.size() - start)
	var lp: float = 0.0
	for i: int in range(count):
		lp += (rng.randf_range(-1.0, 1.0) - lp) * brightness
		out[start + i] += lp * amp * (1.0 - float(i) / float(count))


## Normalises to `peak` and packs to 16-bit. One-shots get a 20 ms fade at the end.
static func _to_wav(buf: PackedFloat32Array, peak: float, loop: bool) -> AudioStreamWAV:
	var top: float = 0.0001
	for v: float in buf:
		top = maxf(top, absf(v))
	var tail_n: int = int(0.02 * RATE)
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i: int in range(buf.size()):
		var v: float = buf[i] / top * peak
		if not loop:
			v *= minf(1.0, float(buf.size() - 1 - i) / float(tail_n))
		data.encode_s16(i * 2, int(round(v * 32767.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = buf.size()
	return wav
