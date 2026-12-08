class_name CombatSfxSynth
extends RefCounted
## Procedural 16-bit 44.1 kHz PCM synthesizer for Anomaly's combat audio cues (#229).
## Produces deterministic, clip-free `AudioStreamWAV` assets tuned against
## `kb/references/combat-audio-feedback.md` (DOOM Eternal, ULTRAKILL, Sekiro):
## - Parry clang: 4-layer metallic steel clash (crack + 2–5 kHz steel ring + weight thump + spark tail)
## - Parryable chime: bright rising metallic shing + crystalline G6/D7/G7 triad
## - Weakpoint hit: DOOM Eternal cork-pop chirp + ULTRAKILL A6/E7 precision ping + tight punch
## - Body hit: dry, muted low-mid thud for unmistakable spectral contrast

const SAMPLE_RATE := 44100
const MAX_INT16 := 32767.0
const FADE_OUT_S := 0.012


## Builds the parry success clang (Sekiro/ULTRAKILL 4-layer metallic deflect, ~0.56 s).
static func build_parry_clang() -> AudioStreamWAV:
	var duration_s: float = 0.56
	var count: int = int(round(duration_s * SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x50415259 # "PARY"
	var prev_noise: float = 0.0

	# Inharmonic steel-bar partials centered in the 2–5 kHz clang sweet spot.
	var freqs := PackedFloat32Array([780.0, 2153.0, 2161.0, 3175.0, 4212.0, 5320.0])
	var amps := PackedFloat32Array([0.30, 0.42, 0.16, 0.36, 0.24, 0.14])
	var decays := PackedFloat32Array([0.24, 0.28, 0.26, 0.21, 0.14, 0.09])

	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var sub_f0: float = 145.0
	var sub_f1: float = 54.0
	var sub_tau: float = 0.024

	for i: int in count:
		var t: float = float(i) * inv_sr
		var attack: float = minf(t / 0.0012, 1.0)

		var raw_noise: float = rng.randf_range(-1.0, 1.0)
		var hp_noise: float = (raw_noise - prev_noise) * 0.5
		prev_noise = raw_noise

		# Layer A: instantaneous metallic transient crack + high ping spike.
		var crack_env: float = exp(-t / 0.0024)
		var crack: float = (
			hp_noise * 0.65
			+ sin(TAU * 4250.0 * t) * 0.45
			+ sin(TAU * 6820.0 * t) * 0.30
		) * crack_env * 0.55

		# Layer B: singing inharmonic steel body with brief metallic FM bite.
		var fm_index: float = 1.35 * exp(-t / 0.032)
		var fm_mod: float = sin(TAU * 1340.0 * t) * fm_index
		var body: float = 0.0
		for p: int in freqs.size():
			var p_env: float = exp(-t / decays[p])
			body += sin(TAU * freqs[p] * t + fm_mod * (0.45 if p > 0 else 0.15)) * amps[p] * p_env

		# Layer C: kinetic low-end weight thump (integrated pitch drop, zero bass mud).
		var sub_phase: float = TAU * (sub_f1 * t + (sub_f0 - sub_f1) * sub_tau * (1.0 - exp(-t / sub_tau)))
		var sub_env: float = exp(-t / 0.036)
		var sub: float = tanh(sin(sub_phase) * 1.4) * sub_env * 0.56

		# Layer D: cyan spark shimmer noise tail.
		var spark_mod: float = 0.65 + 0.35 * sin(TAU * 92.0 * t)
		var spark: float = hp_noise * exp(-t / 0.052) * spark_mod * 0.24

		var mix: float = tanh((crack + body + sub + spark) * 1.15) * attack
		samples[i] = mix

	return _finalize_stream(samples, 0.90)


## Builds the parryable cyan-tell chime (ULTRAKILL bright rising glint + crystalline triad, ~0.30 s).
static func build_parry_chime() -> AudioStreamWAV:
	var duration_s: float = 0.30
	var count: int = int(round(duration_s * SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x4348494D # "CHIM"
	var prev_noise: float = 0.0

	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var sweep_f0: float = 1180.0
	var sweep_f1: float = 2760.0
	var sweep_dur: float = 0.024
	var sweep_phase: float = 0.0

	for i: int in count:
		var t: float = float(i) * inv_sr
		var attack: float = minf(t / 0.0018, 1.0)

		var raw_noise: float = rng.randf_range(-1.0, 1.0)
		var hp_noise: float = (raw_noise - prev_noise) * 0.5
		prev_noise = raw_noise

		# Layer A: urgent upward metallic shing sweep.
		var frac: float = clampf(t / sweep_dur, 0.0, 1.0)
		var inst_f: float = lerpf(sweep_f0, sweep_f1, frac)
		sweep_phase += TAU * inst_f * inv_sr
		var sweep: float = sin(sweep_phase) * exp(-t / 0.020) * 0.42

		# Layer B: bright crystalline G6 / D7 / G7 bell triad (zero low-end mud).
		var shimmer: float = 0.88 + 0.12 * sin(TAU * 18.0 * t)
		var triad: float = (
			sin(TAU * 1568.0 * t) * 0.44 * exp(-t / 0.115)
			+ sin(TAU * 2349.3 * t) * 0.38 * exp(-t / 0.095)
			+ sin(TAU * 3136.0 * t) * 0.26 * exp(-t / 0.072)
			+ sin(TAU * 4704.0 * t) * 0.12 * exp(-t / 0.042)
		) * shimmer

		# Layer C: sharp initial glint tick.
		var tick: float = hp_noise * exp(-t / 0.0032) * 0.18

		samples[i] = (sweep + triad + tick) * attack

	return _finalize_stream(samples, 0.84)


## Builds the weakpoint hit sound (DOOM Eternal precision pop chirp + ULTRAKILL crystalline ping).
## When `is_rage_shot` is true, adds heavier sub-harmonic bite and brighter shimmer.
static func build_weakpoint_hit(is_rage_shot: bool = false) -> AudioStreamWAV:
	var duration_s: float = 0.23 if is_rage_shot else 0.19
	var count: int = int(round(duration_s * SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x52414745 if is_rage_shot else 0x574B5054 # "RAGE" / "WKPT"
	var prev_noise: float = 0.0

	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var chirp_phase: float = 0.0
	var punch_phase: float = 0.0
	var rage_sub_phase: float = 0.0

	for i: int in count:
		var t: float = float(i) * inv_sr
		var attack: float = minf(t / 0.0010, 1.0)

		var raw_noise: float = rng.randf_range(-1.0, 1.0)
		var hp_noise: float = (raw_noise - prev_noise) * 0.5
		prev_noise = raw_noise

		# Layer A: DOOM Eternal cork-pop resonant chirp (480 -> 1520 -> 960 Hz).
		var chirp_f: float
		if t < 0.010:
			chirp_f = lerpf(480.0, 1520.0, t / 0.010)
		else:
			chirp_f = lerpf(1520.0, 960.0, clampf((t - 0.010) / 0.018, 0.0, 1.0))
		chirp_phase += TAU * chirp_f * inv_sr
		var pop: float = sin(chirp_phase) * exp(-t / 0.014) * 0.56
		var click: float = hp_noise * exp(-t / 0.0020) * 0.30

		# Layer B: ULTRAKILL high-frequency crystalline reward ping (A6 / E7 / A7).
		var ping_decay: float = 0.088 if is_rage_shot else 0.072
		var ping: float = (
			sin(TAU * 1760.0 * t) * 0.44 * exp(-t / ping_decay)
			+ sin(TAU * 2637.0 * t) * 0.36 * exp(-t / (ping_decay * 0.82))
			+ sin(TAU * 3520.0 * t) * 0.20 * exp(-t / (ping_decay * 0.55))
		)

		# Layer C: tight tactile mid-low body snap so it reads chunky.
		var punch_f: float = lerpf(240.0, 125.0, clampf(t / 0.024, 0.0, 1.0))
		punch_phase += TAU * punch_f * inv_sr
		var punch: float = sin(punch_phase) * exp(-t / 0.016) * 0.34

		var mix: float = pop + click + ping + punch
		if is_rage_shot:
			var sub_f: float = lerpf(160.0, 68.0, clampf(t / 0.045, 0.0, 1.0))
			rage_sub_phase += TAU * sub_f * inv_sr
			var rage_sub: float = tanh(sin(rage_sub_phase) * 1.5) * exp(-t / 0.042) * 0.42
			var rage_air: float = sin(TAU * 3951.1 * t) * exp(-t / 0.095) * 0.16
			mix = tanh((mix + rage_sub + rage_air) * 1.2)

		samples[i] = mix * attack

	return _finalize_stream(samples, 0.92 if is_rage_shot else 0.88)


## Builds the standard non-weakpoint body hit sound (short, dry low-mid thud, ~0.085 s).
## Intentionally dark and band-limited so weakpoint hits sound unmistakably distinct.
static func build_body_hit() -> AudioStreamWAV:
	var duration_s: float = 0.085
	var count: int = int(round(duration_s * SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x424F4459 # "BODY"
	var lp1: float = 0.0
	var lp2: float = 0.0
	# One-pole coefficient for ~480 Hz cutoff at 44.1 kHz.
	var lp_alpha: float = 0.064

	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var thud_f0: float = 118.0
	var thud_f1: float = 48.0
	var thud_tau: float = 0.020

	for i: int in count:
		var t: float = float(i) * inv_sr
		var attack: float = minf(t / 0.0020, 1.0)

		var raw_noise: float = rng.randf_range(-1.0, 1.0)
		lp1 += lp_alpha * (raw_noise - lp1)
		lp2 += lp_alpha * (lp1 - lp2)

		var phase: float = TAU * (thud_f1 * t + (thud_f0 - thud_f1) * thud_tau * (1.0 - exp(-t / thud_tau)))
		var thud: float = sin(phase) * exp(-t / 0.024) * 0.68
		var muffled_impact: float = lp2 * exp(-t / 0.015) * 0.90

		samples[i] = tanh((thud + muffled_impact) * 1.1) * attack

	return _finalize_stream(samples, 0.68)


## Decodes a 16-bit mono `AudioStreamWAV` into normalized floats (-1..1) and acoustic metrics
## (`sample_count`, `duration_s`, `peak`, `rms`, `zero_crossing_hz`, `envelope_bins`).
static func analyze_stream(stream: AudioStreamWAV, bin_count: int = 64) -> Dictionary:
	var result: Dictionary = {
		"sample_count": 0,
		"duration_s": 0.0,
		"peak": 0.0,
		"rms": 0.0,
		"zero_crossing_hz": 0.0,
		"envelope_bins": PackedFloat32Array(),
	}
	if stream == null or stream.data.is_empty():
		return result

	var bytes: PackedByteArray = stream.data
	var sample_count: int = bytes.size() / 2
	if sample_count <= 0:
		return result

	var sr: float = float(maxi(stream.mix_rate, 1))
	var peak: float = 0.0
	var sum_sq: float = 0.0
	var crossings: int = 0
	var prev_sign: int = 0

	var safe_bins: int = maxi(bin_count, 1)
	var bins := PackedFloat32Array()
	bins.resize(safe_bins)
	bins.fill(0.0)

	for i: int in sample_count:
		var s16: int = bytes.decode_s16(i * 2)
		var v: float = float(s16) / MAX_INT16
		var av: float = absf(v)
		if av > peak:
			peak = av
		sum_sq += v * v

		var cur_sign: int = 1 if v > 0.0 else (-1 if v < 0.0 else 0)
		if cur_sign != 0:
			if prev_sign != 0 and cur_sign != prev_sign:
				crossings += 1
			prev_sign = cur_sign

		var bin_idx: int = mini(int((float(i) / float(sample_count)) * float(safe_bins)), safe_bins - 1)
		if av > bins[bin_idx]:
			bins[bin_idx] = av

	var duration_s: float = float(sample_count) / sr
	var rms: float = sqrt(sum_sq / float(sample_count))
	var zcr_hz: float = (float(crossings) * 0.5) / maxf(duration_s, 0.0001)

	result["sample_count"] = sample_count
	result["duration_s"] = duration_s
	result["peak"] = peak
	result["rms"] = rms
	result["zero_crossing_hz"] = zcr_hz
	result["envelope_bins"] = bins
	return result


static func _finalize_stream(samples: PackedFloat32Array, target_peak: float) -> AudioStreamWAV:
	var count: int = samples.size()
	var fade_samples: int = mini(int(round(FADE_OUT_S * SAMPLE_RATE)), count)
	var fade_start: int = count - fade_samples
	for i: int in fade_samples:
		var t: float = float(i) / float(maxi(fade_samples - 1, 1))
		var env: float = 0.5 * (1.0 + cos(PI * t))
		samples[fade_start + i] *= env

	var peak: float = 0.0
	for i: int in count:
		var av: float = absf(samples[i])
		if av > peak:
			peak = av

	var gain: float = clampf(target_peak, 0.0, 0.95) / peak if peak > 0.00001 else 0.0

	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i: int in count:
		var scaled: float = clampf(samples[i] * gain, -1.0, 1.0)
		var s16: int = clampi(int(round(scaled * MAX_INT16)), -32767, 32767)
		pcm.encode_s16(i * 2, s16)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav
