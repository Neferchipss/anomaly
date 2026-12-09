class_name EnemyAudioSynth
extends RefCounted
## Procedural 16-bit mono 22.05 kHz PCM loop synthesizer for enemy positional presence cues (#231).
## Produces deterministic, seamless, clip-free `AudioStreamWAV` loops tuned against
## `kb/references/enemy-audio-cues.md` (Left 4 Dead, DOOM Eternal, ULTRAKILL):
## - `jackal_claw`: low-mid guttural feral pant + rhythmic scrap-claw skitter (~450-750 Hz ZCR)
## - `jackal_pouncer`: high-mid pressurized back-bottle valve hiss + hollow canister resonance (~2000-3200 Hz ZCR)
##
## Mono streams are required for true 3D spatialization/panning in `AudioStreamPlayer3D`.

const SAMPLE_RATE := 22050
const MAX_INT16 := 32767.0
const LOOP_CROSSFADE_S := 0.045

const CUE_JACKAL_CLAW := &"jackal_claw"
const CUE_JACKAL_POUNCER := &"jackal_pouncer"

static var _cache: Dictionary = {} # StringName -> AudioStreamWAV


## Returns the cached seamless mono looping `AudioStreamWAV` for `cue_id` (or null if unknown).
static func get_cue_stream(cue_id: StringName) -> AudioStreamWAV:
	if cue_id.is_empty():
		return null
	if _cache.has(cue_id):
		return _cache[cue_id] as AudioStreamWAV
	var stream: AudioStreamWAV = null
	match cue_id:
		CUE_JACKAL_CLAW:
			stream = build_jackal_claw_loop()
		CUE_JACKAL_POUNCER:
			stream = build_jackal_pouncer_loop()
		_:
			return null
	if stream != null:
		_cache[cue_id] = stream
	return stream


## Builds the Jackal Claw presence loop (1.60 s): low-mid feral pant/growl + rhythmic scrap-claw skitter.
## Integer cycle counts across 1.60 s plus wrap crossfade keep the loop completely click-free.
static func build_jackal_claw_loop() -> AudioStreamWAV:
	var duration_s: float = 1.60
	var count: int = int(round(duration_s * SAMPLE_RATE))
	var fade_samples: int = int(round(LOOP_CROSSFADE_S * SAMPLE_RATE))
	var total: int = count + fade_samples
	var raw := PackedFloat32Array()
	raw.resize(total)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x434C4157 # "CLAW"
	var lp1: float = 0.0
	var lp2: float = 0.0
	var click_lp: float = 0.0
	# One-pole coefficient for ~520 Hz low-pass breathy rasp at 22.05 kHz.
	var breath_alpha: float = 0.135
	var click_alpha: float = 0.24

	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var stride_hz: float = 6.0 / duration_s # 3.75 Hz = 6 exact cycles per loop
	var breath_hz: float = 3.0 / duration_s # 1.875 Hz = 3 heavy feral breaths per loop

	for i: int in total:
		var t: float = float(i) * inv_sr
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp1 += breath_alpha * (noise - lp1)
		lp2 += breath_alpha * (lp1 - lp2)
		click_lp += click_alpha * (noise - click_lp)

		# Heavy rhythmic feral breathing envelope (3 cycles per 1.6 s).
		var breath_wave: float = 0.5 + 0.5 * sin(TAU * breath_hz * t)
		var breath_env: float = 0.34 + 0.66 * pow(breath_wave, 1.8)

		# Low guttural throat fundamental + 2nd harmonic + nasal formant rasp (all integer cycles in 1.6 s).
		var vibrato: float = 0.06 * sin(TAU * (12.0 / duration_s) * t)
		var growl: float = (
			sin(TAU * 115.0 * t + vibrato) * 0.46
			+ sin(TAU * 230.0 * t + vibrato * 1.5) * 0.28
			+ sin(TAU * 345.0 * t) * 0.14
		) * breath_env

		# Breathy low-mid snarl texture (460 Hz nasal formant + band-limited breath noise).
		var snarl_carrier: float = sin(TAU * 460.0 * t) * 0.55 + sin(TAU * 575.0 * t) * 0.45
		var rasp: float = (lp2 * 1.65 + lp2 * snarl_carrier * 0.95) * (0.25 + 0.75 * pow(breath_wave, 2.2))

		# Rhythmic scrap-claw ground skitter micro-taps (6 evenly spaced strides per 1.6 s).
		var stride_phase: float = fposmod(t * stride_hz, 1.0)
		var tap_t: float = stride_phase / stride_hz
		var tap_env: float = exp(-tap_t / 0.011) * minf(tap_t / 0.0012, 1.0)
		var claw_tap: float = (
			sin(TAU * 760.0 * tap_t) * 0.35
			+ click_lp * 0.65
		) * tap_env * 0.28

		raw[i] = tanh((growl + rasp * 0.72 + claw_tap) * 1.15)

	return _finalize_loop(raw, count, fade_samples, 0.78)


## Builds the Jackal Pouncer presence loop (1.50 s): high-mid pressurized gas-bottle valve hiss
## plus hollow metallic canister shimmer. Deliberately >2.5x higher ZCR than Jackal Claw.
static func build_jackal_pouncer_loop() -> AudioStreamWAV:
	var duration_s: float = 1.50
	var count: int = int(round(duration_s * SAMPLE_RATE))
	var fade_samples: int = int(round(LOOP_CROSSFADE_S * SAMPLE_RATE))
	var total: int = count + fade_samples
	var raw := PackedFloat32Array()
	raw.resize(total)

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x504E4352 # "PNCR"
	var prev1: float = 0.0
	var prev2: float = 0.0
	var bp_lp: float = 0.0
	var bp_alpha: float = 0.58

	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var valve_hz: float = 4.0 / duration_s # 2.667 Hz = 4 exact valve-flutter pulses per loop
	var chitter_hz: float = 16.0 / duration_s # 10.667 Hz = tense micro-flutter

	for i: int in total:
		var t: float = float(i) * inv_sr
		var noise: float = rng.randf_range(-1.0, 1.0)
		# Two-stage high-pass difference removes low-mid mud, then soft low-pass tames harsh Nyquist fizz.
		var hp1: float = (noise - prev1) * 0.5
		var hp2: float = (hp1 - prev2) * 0.5
		prev1 = noise
		prev2 = hp1
		bp_lp += bp_alpha * (hp2 - bp_lp)

		# Pressurized valve breathing + subtle chitter pulse.
		var valve_wave: float = 0.5 + 0.5 * sin(TAU * valve_hz * t)
		var chitter: float = 0.84 + 0.16 * sin(TAU * chitter_hz * t)
		var hiss_env: float = (0.36 + 0.64 * pow(valve_wave, 1.5)) * chitter

		# Layer A: pressurized gas leak hiss (high-mid band ~2.2-4.8 kHz).
		var hiss: float = bp_lp * hiss_env * 1.45

		# Layer B: thin-walled pressurized canister resonance (exact integer cycles in 1.50 s).
		var tank_shimmer: float = 0.72 + 0.28 * sin(TAU * (8.0 / duration_s) * t)
		var canister: float = (
			sin(TAU * 1180.0 * t) * 0.24
			+ sin(TAU * 1770.0 * t) * 0.30
			+ sin(TAU * 2950.0 * t) * 0.18
			+ sin(TAU * 3540.0 * t) * 0.10
		) * (0.45 + 0.55 * valve_wave) * tank_shimmer

		# Layer C: faint rhythmic nozzle tick on each valve peak (distinct from Claw's low skitter).
		var pulse_phase: float = fposmod(t * valve_hz, 1.0)
		var tick_t: float = pulse_phase / valve_hz
		var tick_env: float = exp(-tick_t / 0.008) * minf(tick_t / 0.0008, 1.0)
		var nozzle_tick: float = (
			sin(TAU * 2360.0 * tick_t) * 0.45
			+ bp_lp * 0.55
		) * tick_env * 0.30

		raw[i] = tanh((hiss + canister * 0.72 + nozzle_tick) * 1.1)

	return _finalize_loop(raw, count, fade_samples, 0.76)


## Decodes a 16-bit mono `AudioStreamWAV` into acoustic and loop-seam metrics for tests and HUD plots.
static func analyze_stream(stream: AudioStreamWAV, bin_count: int = 64) -> Dictionary:
	var result: Dictionary = {
		"sample_count": 0,
		"duration_s": 0.0,
		"peak": 0.0,
		"rms": 0.0,
		"zero_crossing_hz": 0.0,
		"seam_delta": 0.0,
		"max_step": 0.0,
		"loop_mode": AudioStreamWAV.LOOP_DISABLED,
		"loop_end": 0,
		"stereo": false,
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
	var first_sample: float = 0.0
	var last_sample: float = 0.0
	var prev_sample: float = 0.0
	var max_step: float = 0.0

	var safe_bins: int = maxi(bin_count, 1)
	var bins := PackedFloat32Array()
	bins.resize(safe_bins)
	bins.fill(0.0)

	for i: int in sample_count:
		var v: float = float(bytes.decode_s16(i * 2)) / MAX_INT16
		if i == 0:
			first_sample = v
		else:
			var step_delta: float = absf(v - prev_sample)
			if step_delta > max_step:
				max_step = step_delta
		prev_sample = v
		last_sample = v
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
	result["sample_count"] = sample_count
	result["duration_s"] = duration_s
	result["peak"] = peak
	result["rms"] = sqrt(sum_sq / float(sample_count))
	result["zero_crossing_hz"] = (float(crossings) * 0.5) / maxf(duration_s, 0.0001)
	result["seam_delta"] = absf(last_sample - first_sample)
	result["max_step"] = max_step
	result["loop_mode"] = stream.loop_mode
	result["loop_end"] = stream.loop_end
	result["stereo"] = stream.stereo
	result["envelope_bins"] = bins
	return result


## Wraps the extra `fade_samples` tail into the head with an equal-power crossfade so the loop seam is silent,
## removes DC offset, normalizes below `target_peak`, and encodes as looping mono 16-bit PCM.
static func _finalize_loop(
	raw: PackedFloat32Array,
	count: int,
	fade_samples: int,
	target_peak: float,
) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i: int in count:
		samples[i] = raw[i]

	var xfade: int = mini(fade_samples, mini(count, raw.size() - count))
	for i: int in xfade:
		var t: float = float(i) / float(maxi(xfade, 1))
		var w_head: float = sin(t * PI * 0.5)
		var w_tail: float = cos(t * PI * 0.5)
		samples[i] = samples[i] * w_head + raw[count + i] * w_tail

	# Remove any DC bias so looping never clicks on speaker cones.
	var mean: float = 0.0
	for i: int in count:
		mean += samples[i]
	mean /= float(maxi(count, 1))

	var peak: float = 0.0
	for i: int in count:
		var centered: float = samples[i] - mean
		samples[i] = centered
		var av: float = absf(centered)
		if av > peak:
			peak = av

	var gain: float = clampf(target_peak, 0.0, 0.94) / peak if peak > 0.00001 else 0.0

	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i: int in count:
		var scaled: float = clampf(samples[i] * gain, -1.0, 1.0)
		pcm.encode_s16(i * 2, clampi(int(round(scaled * MAX_INT16)), -32767, 32767))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = pcm
	return wav
