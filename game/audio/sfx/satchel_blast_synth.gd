class_name SatchelBlastSynth
extends RefCounted
## Procedural DSP synthesizer for the layered comic satchel blast SFX
## (`res://audio/sfx/satchel_blast.wav`).
##
## Architecture (per `kb/references/comic-explosion.md`, inspired by Borderlands 3's
## 3-tier punchy explosion mix):
##   1. 0-45 ms   : Crisp detonation crack + rapid FM metallic snap (cuts through gunplay/music)
##   2. 0-320 ms  : Exponential sub-bass chest thump (155 Hz -> 34 Hz + soft-clipped 2nd harmonic)
##   3. 8-650 ms  : Swept low-pass turbulent fireball roar with comic crackle flutter
##   4. 28-190 ms : Shockwave slapback mid-punch ("KA-BOOM" weight)
##   5. 110-790 ms: Staggered scrap/gravel debris clatter tail

const SAMPLE_RATE := 44100
const DURATION_S := 0.85
const SYNTH_SEED := 0x5A7C4E1B
const WAV_PATH := "res://audio/sfx/satchel_blast.wav"

static var _cached_stream: AudioStreamWAV = null


## Returns a cached procedural `AudioStreamWAV` (builds once per process).
static func get_cached_stream() -> AudioStreamWAV:
	if _cached_stream == null:
		_cached_stream = build_stream()
	return _cached_stream


## Synthesizes the deterministic 44.1 kHz 16-bit mono comic blast `AudioStreamWAV`.
static func build_stream() -> AudioStreamWAV:
	var sample_count: int = int(round(float(SAMPLE_RATE) * DURATION_S))
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	samples.fill(0.0)

	var rng := RandomNumberGenerator.new()
	rng.seed = SYNTH_SEED

	var dt: float = 1.0 / float(SAMPLE_RATE)
	var sub_phase: float = 0.0
	var snap_phase: float = 0.0
	var snap_mod_phase: float = 0.0
	var slap_phase: float = 0.0

	# State variables for lightweight resonant/1-pole filters.
	var hp_prev_in: float = 0.0
	var hp_prev_out: float = 0.0
	var roar_lp1: float = 0.0
	var roar_lp2: float = 0.0
	var pink_b0: float = 0.0
	var pink_b1: float = 0.0
	var pink_b2: float = 0.0
	var slap_lp: float = 0.0

	# Staggered scrap debris micro-impacts: [time_s, amp, f1_hz, f2_hz, decay_s]
	var debris_hits: Array = [
		[0.125, 0.20, 940.0, 1520.0, 0.048],
		[0.195, 0.18, 1280.0, 2110.0, 0.042],
		[0.275, 0.16, 780.0, 1390.0, 0.055],
		[0.355, 0.14, 1540.0, 2460.0, 0.040],
		[0.455, 0.12, 860.0, 1620.0, 0.052],
		[0.570, 0.09, 1180.0, 1940.0, 0.044],
		[0.680, 0.06, 980.0, 1710.0, 0.040],
	]

	for i: int in range(sample_count):
		var t: float = float(i) * dt
		var white: float = rng.randf_range(-1.0, 1.0)

		# Simple 3-stage pink/brownish noise approximation for rich explosive body.
		pink_b0 = 0.997 * pink_b0 + white * 0.029
		pink_b1 = 0.985 * pink_b1 + white * 0.032
		pink_b2 = 0.950 * pink_b2 + white * 0.048
		var pink: float = (pink_b0 + pink_b1 + pink_b2 + white * 0.18) * 1.45

		# 1. Instant comic crack + rapid FM metallic snap (0..45 ms).
		var crack: float = 0.0
		if t < 0.055:
			var hp: float = 0.86 * (hp_prev_out + white - hp_prev_in)
			hp_prev_in = white
			hp_prev_out = hp
			var crack_env: float = exp(-t / 0.0085)
			var impulse: float = 1.0 if i < 18 else 0.0
			var snap_freq: float = 260.0 + 1650.0 * exp(-t / 0.011)
			snap_mod_phase += TAU * 640.0 * dt
			snap_phase += TAU * snap_freq * dt
			var fm_snap: float = sin(snap_phase + 2.2 * exp(-t / 0.014) * sin(snap_mod_phase))
			crack = (hp * 0.95 + fm_snap * 0.65 + impulse * 0.55) * crack_env * 0.92

		# 2. Sub-bass chest thump (0..380 ms): smooth exponential pitch drop 155 -> 34 Hz.
		var sub_env: float = minf(t / 0.0018, 1.0) * exp(-t / 0.145)
		var sub_freq: float = 34.0 + 121.0 * exp(-t / 0.046)
		sub_phase += TAU * sub_freq * dt
		var sub_raw: float = sin(sub_phase) + 0.28 * sin(sub_phase * 2.0) + 0.12 * sin(sub_phase * 3.0)
		var sub: float = tanh(sub_raw * 1.85) * sub_env * 0.98

		# 3. Swept low-pass turbulent fireball roar (8..680 ms).
		var roar_attack: float = clampf(t / 0.016, 0.0, 1.0)
		var roar_env: float = roar_attack * exp(-maxf(t - 0.032, 0.0) / 0.21)
		var cutoff_hz: float = 185.0 + 2400.0 * exp(-t / 0.14)
		var lp_alpha: float = clampf(TAU * cutoff_hz * dt / (1.0 + TAU * cutoff_hz * dt), 0.002, 0.95)
		roar_lp1 += lp_alpha * (pink - roar_lp1)
		roar_lp2 += lp_alpha * (roar_lp1 - roar_lp2)
		var flutter: float = 0.72 + 0.28 * sin(TAU * 31.0 * t + 1.35 * sin(TAU * 14.0 * t))
		var roar: float = tanh(roar_lp2 * flutter * 3.2) * roar_env * 0.86

		# 4. Secondary shockwave slapback punch (26..210 ms) for big "KA-BOOM!" weight.
		var slap: float = 0.0
		if t >= 0.026 and t < 0.24:
			var ts: float = t - 0.026
			var slap_env: float = minf(ts / 0.006, 1.0) * exp(-ts / 0.055)
			var slap_freq: float = 78.0 + 260.0 * exp(-ts / 0.032)
			slap_phase += TAU * slap_freq * dt
			slap_lp += 0.14 * (white - slap_lp)
			slap = tanh((sin(slap_phase) * 0.55 + slap_lp * 1.65) * 1.8) * slap_env * 0.52

		# 5. Flying scrap & gravel debris clatter tail (110..790 ms).
		var debris: float = 0.0
		if t >= 0.11 and t < 0.80:
			for hit: Array in debris_hits:
				var h_t: float = float(hit[0])
				if t >= h_t and t < h_t + 0.12:
					var td: float = t - h_t
					var d_env: float = minf(td / 0.002, 1.0) * exp(-td / float(hit[4]))
					var ring: float = sin(TAU * float(hit[2]) * td) * 0.55 + sin(TAU * float(hit[3]) * td) * 0.45
					var grit: float = white * exp(-td / 0.015) * 0.65
					debris += (ring * 0.45 + grit) * d_env * float(hit[1])

		samples[i] = crack + sub + roar + slap + debris

	# DC offset removal.
	var mean: float = 0.0
	for i: int in range(sample_count):
		mean += samples[i]
	mean /= float(maxi(sample_count, 1))

	# Soft saturation limiter + peak measurement + smooth tail fade-out.
	var peak: float = 0.0001
	var fade_start_s: float = DURATION_S - 0.055
	var lim_norm: float = tanh(1.4)
	for i: int in range(sample_count):
		var t: float = float(i) * dt
		var s: float = tanh((samples[i] - mean) * 1.4) / lim_norm
		if t > fade_start_s:
			var u: float = clampf((t - fade_start_s) / (DURATION_S - fade_start_s), 0.0, 1.0)
			s *= 0.5 * (1.0 + cos(PI * u))
		samples[i] = s
		peak = maxf(peak, absf(s))

	var gain: float = 0.90 / peak
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for i: int in range(sample_count):
		var clamped: float = clampf(samples[i] * gain, -1.0, 1.0)
		var q: int = clampi(int(round(clamped * 32767.0)), -32768, 32767)
		if q < 0:
			q += 65536
		var offset: int = i * 2
		pcm[offset] = q & 0xFF
		pcm[offset + 1] = (q >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	stream.data = pcm
	return stream


## Saves the synthesized comic blast to `path` (default `res://audio/sfx/satchel_blast.wav`).
static func write_wav(path: String = WAV_PATH) -> Error:
	var stream: AudioStreamWAV = get_cached_stream()
	return stream.save_to_wav(path)
