class_name ArenaPropSfxSynth
extends RefCounted
## Procedural DSP synthesizer for arena prop SFX (`AudioStreamWAV`, 22.05 kHz 16-bit mono PCM).
## Statically caches two industrial cues routed onto the `SFX` bus:
##   1. BlastShutter hiss: pneumatic lock release clunk + pressurized hydraulic hiss + track slide.
##   2. SpawnChute clang: heavy steel chute-latch slam + resonant hollow duct ring + dust vent puff.

const SAMPLE_RATE: int = 22050
const SHUTTER_HISS_DURATION_S: float = 0.56
const CHUTE_CLANG_DURATION_S: float = 0.46
const PEAK_TARGET: float = 0.88

static var _cached_shutter_hiss: AudioStreamWAV = null
static var _cached_chute_clang: AudioStreamWAV = null


## Returns the cached hydraulic hiss stream played when a BlastShutter opens.
static func get_shutter_hiss_stream() -> AudioStreamWAV:
	if _cached_shutter_hiss == null:
		_cached_shutter_hiss = _build_shutter_hiss_stream()
	return _cached_shutter_hiss


## Returns the cached hydraulic warning clang stream played at the start of a SpawnChute tell.
static func get_chute_clang_stream() -> AudioStreamWAV:
	if _cached_chute_clang == null:
		_cached_chute_clang = _build_chute_clang_stream()
	return _cached_chute_clang


## Measures peak linear amplitude, RMS amplitude, and duration of a 16-bit mono AudioStreamWAV.
static func measure_stream(stream: AudioStreamWAV) -> Dictionary:
	if stream == null or stream.data.is_empty():
		return {"peak": 0.0, "rms": 0.0, "duration_s": 0.0, "sample_count": 0}
	var bytes: PackedByteArray = stream.data
	@warning_ignore("integer_division")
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


static func _build_shutter_hiss_stream() -> AudioStreamWAV:
	var n: int = int(round(SHUTTER_HISS_DURATION_S * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x42534853 # "BSHS"

	var svf_low: float = 0.0
	var svf_band: float = 0.0
	var air_low: float = 0.0
	var air_band: float = 0.0
	var thump_phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)

	for i: int in range(n):
		var t: float = float(i) * dt
		var u: float = t / SHUTTER_HISS_DURATION_S

		# Layer 1: pneumatic bolt unlatch clunk (0..70 ms)
		var unlatch: float = 0.0
		if t < 0.08:
			var env: float = exp(-t * 52.0)
			var m1: float = sin(TAU * 460.0 * t)
			var m2: float = sin(TAU * 1140.0 * t) * 0.55
			var click: float = rng.randf_range(-1.0, 1.0) * exp(-t * 280.0) * 0.75
			unlatch = (m1 + m2) * 0.36 * env + click

		var thump_freq: float = lerpf(165.0, 52.0, clampf(t / 0.075, 0.0, 1.0))
		thump_phase += TAU * thump_freq * dt
		var thump: float = sin(thump_phase) * exp(-t * 24.0) * 0.52

		# Layer 2: high-pressure hydraulic steam HISS (bandpass noise sweeping 3.4 kHz -> 1.1 kHz)
		var noise: float = rng.randf_range(-1.0, 1.0)
		var fc_hiss: float = lerpf(3400.0, 1150.0, pow(clampf(u, 0.0, 1.0), 0.75))
		var f_hiss: float = 2.0 * sin(PI * clampf(fc_hiss * dt, 0.002, 0.36))
		svf_low += f_hiss * svf_band
		var svf_high: float = noise - svf_low - 0.62 * svf_band
		svf_band += f_hiss * svf_high

		var hiss_attack: float = clampf((t - 0.01) / 0.03, 0.0, 1.0)
		var hiss_decay: float = exp(-maxf(t - 0.08, 0.0) * 4.4)
		var hiss: float = (svf_band * 0.85 + svf_high * 0.32) * hiss_attack * hiss_decay

		# Layer 3: heavy corrugated shutter track slide rumble (260 -> 420 Hz)
		var fc_slide: float = lerpf(260.0, 440.0, clampf(u, 0.0, 1.0))
		var f_slide: float = 2.0 * sin(PI * clampf(fc_slide * dt, 0.002, 0.30))
		air_low += f_slide * air_band
		var air_high: float = noise - air_low - 0.45 * air_band
		air_band += f_slide * air_high
		var slide_env: float = clampf((t - 0.04) / 0.08, 0.0, 1.0) * exp(-maxf(t - 0.22, 0.0) * 5.2)
		var slide: float = air_band * slide_env * 0.55

		var tail_fade: float = clampf((SHUTTER_HISS_DURATION_S - t) / 0.04, 0.0, 1.0)
		buf[i] = (unlatch + thump + hiss + slide) * tail_fade

	return _finalize_wav(buf)


static func _build_chute_clang_stream() -> AudioStreamWAV:
	var n: int = int(round(CHUTE_CLANG_DURATION_S * float(SAMPLE_RATE)))
	var buf := PackedFloat32Array()
	buf.resize(n)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5343434C # "SCCL"

	var svf_low: float = 0.0
	var svf_band: float = 0.0
	var body_phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)

	for i: int in range(n):
		var t: float = float(i) * dt
		var u: float = t / CHUTE_CLANG_DURATION_S

		# Layer 1: hard steel chute-latch CLANG (inharmonic FM metallic plate strike)
		var fm: float = sin(TAU * 295.0 * t) * 2.1 * exp(-t * 36.0)
		var p1: float = sin(TAU * 425.0 * t + fm) * exp(-t * 11.5)
		var p2: float = sin(TAU * 890.0 * t + fm * 0.8) * 0.72 * exp(-t * 15.0)
		var p3: float = sin(TAU * 1475.0 * t + fm * 0.5) * 0.50 * exp(-t * 22.0)
		var p4: float = sin(TAU * 2340.0 * t) * 0.32 * exp(-t * 34.0)
		var strike_click: float = rng.randf_range(-1.0, 1.0) * exp(-t * 220.0) * 0.90
		var clang: float = (p1 + p2 + p3 + p4) * 0.36 + strike_click

		# Layer 2: hollow industrial duct resonance THUMP (210 -> 96 Hz)
		var body_freq: float = lerpf(210.0, 96.0, clampf(t / 0.09, 0.0, 1.0))
		body_phase += TAU * body_freq * dt
		var duct_body: float = sin(body_phase) * exp(-t * 16.0) * 0.58

		# Layer 3: short hydraulic vent dust-puff burst (delayed ~25 ms after latch strike)
		var noise: float = rng.randf_range(-1.0, 1.0)
		var fc_puff: float = lerpf(1650.0, 520.0, clampf(u, 0.0, 1.0))
		var f_puff: float = 2.0 * sin(PI * clampf(fc_puff * dt, 0.002, 0.32))
		svf_low += f_puff * svf_band
		var svf_high: float = noise - svf_low - 0.54 * svf_band
		svf_band += f_puff * svf_high
		var puff_attack: float = clampf((t - 0.025) / 0.035, 0.0, 1.0)
		var puff_decay: float = exp(-maxf(t - 0.08, 0.0) * 7.2)
		var puff: float = svf_band * puff_attack * puff_decay * 0.62

		var tail_fade: float = clampf((CHUTE_CLANG_DURATION_S - t) / 0.035, 0.0, 1.0)
		buf[i] = (clang + duct_body + puff) * tail_fade

	return _finalize_wav(buf)


static func _finalize_wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var n: int = buf.size()
	var max_abs: float = 0.0
	for i: int in range(n):
		var a: float = absf(buf[i])
		if a > max_abs:
			max_abs = a

	var gain: float = PEAK_TARGET / maxf(max_abs, 0.0001)
	var soft_norm: float = tanh(1.2)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)

	for i: int in range(n):
		var scaled: float = buf[i] * gain
		var shaped: float = tanh(scaled * 1.2) / soft_norm
		var sample_i16: int = clampi(int(round(shaped * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, sample_i16)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav
