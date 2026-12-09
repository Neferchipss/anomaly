extends RefCounted
## Synthesised player movement sounds (#607): two footstep variants on dust/rock and on metal,
## a jump boot-and-clank and a landing thump. Mono 22.05 kHz, built once and cached, normalised to
## a 0.9 peak: the level is set by `PlayerMovementAudio` from `Tune.data`.

const SAMPLE_RATE := 22050
const PEAK := 0.9

const STEP_S := 0.14
const JUMP_S := 0.2
const LAND_S := 0.34

static var _cache: Dictionary = {}


## Footstep `variant` (0 or 1) on `metal` or dust/rock.
static func get_step(variant: int, metal: bool) -> AudioStreamWAV:
	var key: String = "step_%d_%s" % [variant, "metal" if metal else "dust"]
	if not _cache.has(key):
		_cache[key] = _make(_step_samples(variant, metal))
	return _cache[key]


static func get_jump() -> AudioStreamWAV:
	if not _cache.has("jump"):
		_cache["jump"] = _make(_jump_samples())
	return _cache["jump"]


static func get_landing() -> AudioStreamWAV:
	if not _cache.has("land"):
		_cache["land"] = _make(_land_samples())
	return _cache["land"]


## Float samples of each sound, for the waveform sheet.
static func samples_of(cue: String) -> PackedFloat32Array:
	match cue:
		"step_0_dust": return _step_samples(0, false)
		"step_1_dust": return _step_samples(1, false)
		"step_0_metal": return _step_samples(0, true)
		"step_1_metal": return _step_samples(1, true)
		"jump": return _jump_samples()
	return _land_samples()


static func _noise_lp(rng: RandomNumberGenerator, state: float, k: float) -> float:
	return state + (rng.randf_range(-1.0, 1.0) - state) * k


static func _step_samples(variant: int, metal: bool) -> PackedFloat32Array:
	var n: int = int(STEP_S * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5350 + variant * 17 + (101 if metal else 0)
	var body_hz: float = 92.0 if variant == 0 else 118.0
	var lp: float = 0.0
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		lp = _noise_lp(rng, lp, 0.22 if variant == 0 else 0.3)
		var scuff: float = lp * exp(-t * 55.0)
		var click: float = rng.randf_range(-1.0, 1.0) * exp(-t * 700.0) * 0.5
		phase += TAU * lerpf(body_hz * 1.6, body_hz, minf(t / 0.03, 1.0)) / SAMPLE_RATE
		var body: float = sin(phase) * exp(-t * 38.0) * 0.8
		var s: float = scuff * 0.9 + click + body
		if metal:
			var f1: float = 880.0 if variant == 0 else 1040.0
			s = s * 0.7 + (sin(TAU * f1 * t) * 0.35 + sin(TAU * f1 * 2.31 * t) * 0.2) * exp(-t * 48.0)
		out[i] = s
	return out


static func _jump_samples() -> PackedFloat32Array:
	var n: int = int(JUMP_S * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x4A554D50
	var lp: float = 0.0
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		lp = _noise_lp(rng, lp, 0.25)
		# boot push-off: low thump + scuff, then a short metal clank of the kit at 45 ms
		phase += TAU * lerpf(150.0, 80.0, minf(t / 0.05, 1.0)) / SAMPLE_RATE
		var thump: float = sin(phase) * exp(-t * 32.0)
		var scuff: float = lp * exp(-t * 40.0) * 0.8
		var tc: float = maxf(t - 0.045, 0.0)
		var clank: float = 0.0
		if t >= 0.045:
			clank = (sin(TAU * 1250.0 * tc) * 0.5 + sin(TAU * 2900.0 * tc) * 0.3 \
					+ sin(TAU * 540.0 * tc) * 0.4) * exp(-tc * 45.0)
		out[i] = thump + scuff + clank * 0.8
	return out


static func _land_samples() -> PackedFloat32Array:
	var n: int = int(LAND_S * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x4C414E44
	var lp: float = 0.0
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		lp = _noise_lp(rng, lp, 0.12)
		phase += TAU * lerpf(110.0, 42.0, minf(t / 0.12, 1.0)) / SAMPLE_RATE
		var thump: float = sin(phase) * exp(-t * 14.0)
		var crunch: float = lp * exp(-t * 22.0) * 1.1
		var rattle: float = 0.0
		if t >= 0.02:
			rattle = sin(TAU * 420.0 * (t - 0.02)) * exp(-(t - 0.02) * 30.0) * 0.25
		out[i] = thump + crunch + rattle
	return out


static func _make(samples: PackedFloat32Array) -> AudioStreamWAV:
	var peak: float = 0.0001
	for s: float in samples:
		peak = maxf(peak, absf(s))
	var n: int = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i: int in n:
		# short fade-out so there is no click at the cut
		var fade: float = clampf(float(n - i) / 64.0, 0.0, 1.0)
		bytes.encode_s16(i * 2, int(clampf(samples[i] / peak * PEAK * fade, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav
