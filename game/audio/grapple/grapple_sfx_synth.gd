class_name GrappleSfxSynth
extends RefCounted
## Procedural DSP synthesizer for grapple SFX (`AudioStreamWAV`, 22.05 kHz 16-bit mono PCM).
## Generates and statically caches three distinct comic-action grapple cues per #103:
##   1. Launch: metallic winch latch clank + pneumatic kick + upward-sweeping air whoosh + cable zip
##   2. Flight loop: seamless crossfaded rushing air + taut cable whir (`LOOP_FORWARD`)
##   3. Arrival: crisp tether-detach metallic snap + vault-pop thump + downward air-brake whoosh

const SAMPLE_RATE: int = 22050
const LAUNCH_DURATION_S: float = 0.42
const LOOP_DURATION_S: float = 0.40
const ARRIVAL_DURATION_S: float = 0.30
const CLACK_DURATION_S: float = 0.06
const PEAK_TARGET: float = 0.88

static var _cached_launch: AudioStreamWAV = null
static var _cached_loop: AudioStreamWAV = null
static var _cached_arrival: AudioStreamWAV = null
static var _cached_clack: AudioStreamWAV = null


## Returns the cached dry failed-press clack (60 ms noise burst + 900 Hz click).
static func get_clack_stream() -> AudioStreamWAV:
	if _cached_clack == null:
		_cached_clack = _build_clack_stream()
	return _cached_clack


static func _build_clack_stream() -> AudioStreamWAV:
	var n: int = int(round(CLACK_DURATION_S * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x47524B43 # "GRKC"
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(n):
		var t: float = float(i) * dt
		var noise: float = rng.randf_range(-1.0, 1.0) * exp(-t * 130.0) * 0.8
		var click: float = sin(TAU * 900.0 * t) * exp(-t * 90.0)
		var tail_fade: float = clampf((CLACK_DURATION_S - t) / 0.01, 0.0, 1.0)
		buf[i] = (noise + click) * tail_fade
	return _finalize_wav(buf, false)


## Returns the cached launch clank + pneumatic whoosh stream.
static func get_launch_stream() -> AudioStreamWAV:
	if _cached_launch == null:
		_cached_launch = _build_launch_stream()
	return _cached_launch


## Returns the cached seamless mid-flight cable-whir / air-rush loop stream.
static func get_flight_loop_stream() -> AudioStreamWAV:
	if _cached_loop == null:
		_cached_loop = _build_flight_loop_stream()
	return _cached_loop


## Returns the cached tether-detach snap + decelerating whoosh arrival stream.
static func get_arrival_stream() -> AudioStreamWAV:
	if _cached_arrival == null:
		_cached_arrival = _build_arrival_stream()
	return _cached_arrival


## Measures peak linear amplitude, RMS amplitude, and duration of a 16-bit mono AudioStreamWAV.
static func measure_stream(stream: AudioStreamWAV) -> Dictionary:
	if stream == null or stream.data.is_empty():
		return {"peak": 0.0, "rms": 0.0, "duration_s": 0.0, "sample_count": 0}
	var bytes: PackedByteArray = stream.data
	var sample_count: int = bytes.size() / 2
	var peak: float = 0.0
	var sum_sq: float = 0.0
	for i: int in range(sample_count):
		var s: float = float(bytes.decode_s16(i * 2)) / 32768.0
		var a: float = absf(s)
		if a > peak:
			peak = a
		sum_sq += s * s
	var rms: float = sqrt(sum_sq / float(maxi(sample_count, 1)))
	var duration_s: float = float(sample_count) / float(maxi(stream.mix_rate, 1))
	return {
		"peak": peak,
		"rms": rms,
		"duration_s": duration_s,
		"sample_count": sample_count,
	}


static func _build_launch_stream() -> AudioStreamWAV:
	var n: int = int(round(LAUNCH_DURATION_S * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x47524C43 # "GRLC"

	var svf_low: float = 0.0
	var svf_band: float = 0.0
	var thump_phase: float = 0.0
	var cable_phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)

	for i: int in range(n):
		var t: float = float(i) * dt
		var u: float = t / LAUNCH_DURATION_S

		# Layer 1: heavy scrap-metal winch latch CLANK (0..65 ms)
		var clank: float = 0.0
		if t < 0.09:
			var clank_env: float = exp(-t * 48.0)
			var fm: float = sin(TAU * 390.0 * t) * 1.4 * exp(-t * 55.0)
			var p1: float = sin(TAU * 710.0 * t + fm)
			var p2: float = sin(TAU * 1580.0 * t + fm * 0.7) * 0.65
			var p3: float = sin(TAU * 2840.0 * t) * 0.45 * exp(-t * 32.0)
			var p4: float = sin(TAU * 4310.0 * t) * 0.30 * exp(-t * 60.0)
			var click: float = rng.randf_range(-1.0, 1.0) * exp(-t * 340.0) * 0.85
			clank = (p1 + p2 + p3 + p4) * 0.34 * clank_env + click

		# Layer 2: pneumatic winch fire THUMP (210 -> 68 Hz downward punch)
		var thump_freq: float = lerpf(210.0, 68.0, clampf(t / 0.06, 0.0, 1.0))
		thump_phase += TAU * thump_freq * dt
		var thump: float = sin(thump_phase) * exp(-t * 28.0) * 0.72

		# Layer 3: upward-sweeping resonant bandpass air WHOOSH
		var noise: float = rng.randf_range(-1.0, 1.0)
		var sweep_up: float = clampf(t / 0.14, 0.0, 1.0)
		var sweep_tail: float = clampf((t - 0.14) / 0.28, 0.0, 1.0)
		var fc: float = lerpf(320.0, 2550.0, sweep_up * sweep_up)
		if t > 0.14:
			fc = lerpf(2550.0, 1080.0, sweep_tail)
		var f: float = 2.0 * sin(PI * clampf(fc * dt, 0.002, 0.30))
		var q_damp: float = 0.46
		svf_low += f * svf_band
		var svf_high: float = noise - svf_low - q_damp * svf_band
		svf_band += f * svf_high

		var whoosh_attack: float = clampf((t - 0.006) / 0.055, 0.0, 1.0)
		var whoosh_decay: float = exp(-maxf(t - 0.09, 0.0) * 5.6)
		var whoosh: float = svf_band * whoosh_attack * whoosh_decay * 0.88

		# Layer 4: rising taut-cable tension ZIP (480 -> 1420 Hz)
		var cable_freq: float = lerpf(480.0, 1420.0, clampf(u * 1.35, 0.0, 1.0))
		cable_phase += cable_freq * dt
		var tri: float = 1.0 - 4.0 * absf(fract(cable_phase) - 0.5)
		var cable_env: float = clampf(t / 0.03, 0.0, 1.0) * exp(-t * 6.5)
		var cable_zip: float = tri * cable_env * 0.14

		var tail_fade: float = clampf((LAUNCH_DURATION_S - t) / 0.032, 0.0, 1.0)
		buf[i] = (clank + thump + whoosh + cable_zip) * tail_fade

	return _finalize_wav(buf, false)


static func _build_flight_loop_stream() -> AudioStreamWAV:
	var n: int = int(round(LOOP_DURATION_S * float(SAMPLE_RATE)))
	var xfade: int = int(round(0.08 * float(SAMPLE_RATE)))
	var total: int = n + xfade
	var raw := PackedFloat32Array()
	raw.resize(total)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x47524C50 # "GRLP"

	var low_a: float = 0.0
	var band_a: float = 0.0
	var low_b: float = 0.0
	var band_b: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)

	for i: int in range(total):
		var t: float = float(i) * dt
		var noise: float = rng.randf_range(-1.0, 1.0)

		# Primary wind rush modulated at 1 cycle per LOOP_DURATION_S for seamless looping.
		var lfo: float = sin(TAU * (t / LOOP_DURATION_S))
		var fc_a: float = 880.0 + 130.0 * lfo
		var f_a: float = 2.0 * sin(PI * clampf(fc_a * dt, 0.002, 0.30))
		low_a += f_a * band_a
		var high_a: float = noise - low_a - 0.52 * band_a
		band_a += f_a * high_a

		# Secondary crisp high-speed cable-whir texture.
		var fc_b: float = 1750.0 + 200.0 * cos(TAU * 2.0 * (t / LOOP_DURATION_S))
		var f_b: float = 2.0 * sin(PI * clampf(fc_b * dt, 0.002, 0.30))
		low_b += f_b * band_b
		var high_b: float = noise - low_b - 0.36 * band_b
		band_b += f_b * high_b

		raw[i] = band_a * 0.72 + band_b * 0.28

	# Equal-power crossfade overlap tail into head for click-free looping.
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		if i < xfade:
			var a: float = float(i) / float(xfade)
			var w_head: float = sin(a * PI * 0.5)
			var w_tail: float = cos(a * PI * 0.5)
			buf[i] = raw[i] * w_head + raw[n + i] * w_tail
		else:
			buf[i] = raw[i]

	return _finalize_wav(buf, true)


static func _build_arrival_stream() -> AudioStreamWAV:
	var n: int = int(round(ARRIVAL_DURATION_S * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x47524152 # "GRAR"

	var svf_low: float = 0.0
	var svf_band: float = 0.0
	var pop_phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)

	for i: int in range(n):
		var t: float = float(i) * dt
		var u: float = t / ARRIVAL_DURATION_S

		# Layer 1: crisp tether-release metallic SNAP (0..45 ms)
		var snap: float = 0.0
		if t < 0.06:
			var snap_env: float = exp(-t * 82.0)
			var s1: float = sin(TAU * 1920.0 * t)
			var s2: float = sin(TAU * 3560.0 * t) * 0.60
			var click: float = rng.randf_range(-1.0, 1.0) * exp(-t * 240.0) * 0.90
			snap = (s1 + s2) * 0.32 * snap_env + click

		# Layer 2: upward vault-pop arrival THUMP (150 -> 56 Hz)
		var pop_freq: float = lerpf(150.0, 56.0, clampf(t / 0.065, 0.0, 1.0))
		pop_phase += TAU * pop_freq * dt
		var pop: float = sin(pop_phase) * exp(-t * 25.0) * 0.68

		# Layer 3: downward-sweeping air-brake WHOOSH (2200 -> 340 Hz)
		var noise: float = rng.randf_range(-1.0, 1.0)
		var fc: float = lerpf(2200.0, 340.0, pow(clampf(u * 1.15, 0.0, 1.0), 0.72))
		var f: float = 2.0 * sin(PI * clampf(fc * dt, 0.002, 0.30))
		svf_low += f * svf_band
		var svf_high: float = noise - svf_low - 0.50 * svf_band
		svf_band += f * svf_high

		var whoosh_attack: float = clampf(t / 0.016, 0.0, 1.0)
		var whoosh_decay: float = exp(-t * 10.5)
		var whoosh: float = svf_band * whoosh_attack * whoosh_decay * 0.85

		var tail_fade: float = clampf((ARRIVAL_DURATION_S - t) / 0.025, 0.0, 1.0)
		buf[i] = (snap + pop + whoosh) * tail_fade

	return _finalize_wav(buf, false)


static func _finalize_wav(buf: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var n: int = buf.size()
	var max_abs: float = 0.0
	for i: int in range(n):
		var a: float = absf(buf[i])
		if a > max_abs:
			max_abs = a

	var gain: float = PEAK_TARGET / maxf(max_abs, 0.0001)
	var soft_norm: float = tanh(1.15)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)

	for i: int in range(n):
		var scaled: float = buf[i] * gain
		var shaped: float = tanh(scaled * 1.15) / soft_norm
		var sample_i16: int = clampi(int(round(shaped * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, sample_i16)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	else:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav


static func fract(x: float) -> float:
	return x - floor(x)
