class_name MetalLoopSynth
extends RefCounted
## Deterministic procedural industrial-metal loop synthesizer for placeholder stems (#244).
## Produces 5 sample-accurate, phase-locked, seamlessly looping 16-bit PCM `AudioStreamWAV`
## layers at 140 BPM in D Phrygian (Drop D):
##   - `&"ambience"`: sparse wasteland wind + brooding D1/A1 industrial drone
##   - `&"wave_1"`: driving kick/snare/hi-hat groove + palm-muted distorted bass chug
##   - `&"wave_2"`: heavy wall-of-sound Drop-D power-chord rhythm guitars
##   - `&"wave_3"`: double-time industrial percussion + dissonant octave/synth counterpoint
##   - `&"rage_peak"`: screaming Phrygian lead shred + relentless overdrive kick pulse
##
## Stems are cached per (sample_rate, bpm, bars) so runtime scenes and tests pay synthesis once.
## Authored by the Anomaly swarm (CC0-1.0 / project-owned placeholder); swap via `MusicTrackSet`.

const DEFAULT_SAMPLE_RATE: int = 22050
const DEFAULT_BPM: float = 140.0
const DEFAULT_BARS: int = 2
const STEPS_PER_BAR: int = 16
const EDGE_FADE_SAMPLES: int = 64

## D Phrygian / Drop-D frequency table (Hz).
const FREQ_C1: float = 32.703
const FREQ_D1: float = 36.708
const FREQ_EB1: float = 38.891
const FREQ_F1: float = 43.654
const FREQ_G1: float = 48.999
const FREQ_A1: float = 55.000
const FREQ_D2: float = 73.416
const FREQ_EB2: float = 77.782
const FREQ_F2: float = 87.307
const FREQ_G2: float = 97.999
const FREQ_A2: float = 110.000
const FREQ_BB2: float = 116.541
const FREQ_D3: float = 146.832
const FREQ_EB3: float = 155.563
const FREQ_F3: float = 174.614
const FREQ_G3: float = 195.998
const FREQ_AB3: float = 207.652
const FREQ_A3: float = 220.000
const FREQ_BB3: float = 233.082
const FREQ_D4: float = 293.665
const FREQ_EB4: float = 311.127
const FREQ_F4: float = 349.228
const FREQ_G4: float = 391.995
const FREQ_A4: float = 440.000
const FREQ_BB4: float = 466.164
const FREQ_D5: float = 587.330

static var _cache: Dictionary = {}


static func get_placeholder_stems(
	bpm: float = DEFAULT_BPM,
	bars: int = DEFAULT_BARS,
	sample_rate: int = DEFAULT_SAMPLE_RATE,
) -> Dictionary:
	var clamped_bpm: float = clampf(bpm, 60.0, 240.0)
	var clamped_bars: int = maxi(bars, 1)
	var clamped_rate: int = clampi(sample_rate, 8000, 48000)
	var key: String = "%d_%.2f_%d" % [clamped_rate, clamped_bpm, clamped_bars]
	if _cache.has(key):
		return _cache[key]

	var total_steps: int = clamped_bars * STEPS_PER_BAR
	var step_s: float = (60.0 / clamped_bpm) / 4.0
	var samples_per_step: int = maxi(int(round(float(clamped_rate) * step_s)), 64)
	var total_samples: int = samples_per_step * total_steps

	var stems: Dictionary = {
		&"ambience": _build_ambience(total_samples, samples_per_step, clamped_rate),
		&"wave_1": _build_wave_1(total_samples, samples_per_step, clamped_rate),
		&"wave_2": _build_wave_2(total_samples, samples_per_step, clamped_rate),
		&"wave_3": _build_wave_3(total_samples, samples_per_step, clamped_rate),
		&"rage_peak": _build_rage_peak(total_samples, samples_per_step, clamped_rate),
	}
	_cache[key] = stems
	return stems


static func clear_cache() -> void:
	_cache.clear()


static func _build_ambience(total_samples: int, samples_per_step: int, sample_rate: int) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var inv_sr: float = 1.0 / float(sample_rate)
	var loop_s: float = float(total_samples) * inv_sr
	# Ensure whole cycles across the loop so the drone wraps with zero phase jump.
	var drone_cycles_1: float = maxf(round(FREQ_D1 * loop_s), 1.0)
	var drone_cycles_2: float = maxf(round(FREQ_A1 * loop_s), 1.0)
	var drone_cycles_3: float = maxf(round(FREQ_D2 * loop_s), 1.0)
	var noise_state: int = 0x51A7F31
	var wind_lp: float = 0.0

	for i: int in range(total_samples):
		var frac: float = float(i) / float(total_samples)
		var lfo: float = 0.72 + 0.28 * sin(TAU * frac)
		var sub: float = sin(TAU * drone_cycles_1 * frac) * 0.42
		var fifth: float = sin(TAU * drone_cycles_2 * frac) * 0.16 * lfo
		var oct: float = sin(TAU * drone_cycles_3 * frac) * 0.08 * (0.5 + 0.5 * cos(TAU * 2.0 * frac))

		# Deterministic LCG filtered wind hiss.
		noise_state = (noise_state * 1664525 + 1013904223) & 0x7FFFFFFF
		var white: float = (float(noise_state) / 1073741824.0) - 1.0
		wind_lp += (white - wind_lp) * 0.035
		var wind: float = wind_lp * (0.20 + 0.10 * sin(TAU * frac + 1.1))

		# Subtle distant industrial heartbeat pulse at bar starts.
		var bar_step: int = (i / samples_per_step) % STEPS_PER_BAR
		var pulse: float = 0.0
		if bar_step == 0:
			var local_t: float = float(i % samples_per_step) * inv_sr
			pulse = sin(TAU * 52.0 * local_t) * exp(-local_t * 14.0) * 0.22

		var sample: float = (sub + fifth + oct + wind + pulse) * 0.65
		sample *= _edge_window(i, total_samples)
		_write_pcm16(pcm, i, sample)

	return _make_loop_wav(pcm, total_samples, sample_rate)


static func _build_wave_1(total_samples: int, samples_per_step: int, sample_rate: int) -> AudioStreamWAV:
	# Wave 1: Industrial drums (kick/snare/8th hat) + palm-muted Drop-D distorted bass riff.
	var bass_pattern: PackedFloat32Array = PackedFloat32Array([
		FREQ_D1, FREQ_D1, 0.0, FREQ_D1, FREQ_EB1, 0.0, FREQ_D1, FREQ_D1,
		FREQ_F1, 0.0, FREQ_D1, FREQ_D1, FREQ_EB1, 0.0, FREQ_C1, 0.0,
		FREQ_D1, FREQ_D1, 0.0, FREQ_D1, FREQ_G1, 0.0, FREQ_F1, 0.0,
		FREQ_EB1, FREQ_D1, 0.0, FREQ_D1, FREQ_F1, FREQ_EB1, FREQ_C1, 0.0,
	])
	var kick_mask: PackedByteArray = PackedByteArray([
		1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 1, 0, 0, 0, 1, 0,
		1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 0, 1, 0, 1, 0, 0,
	])
	var snare_mask: PackedByteArray = PackedByteArray([
		0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0,
		0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1,
	])

	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var inv_sr: float = 1.0 / float(sample_rate)
	var bass_phase: float = 0.0
	var bass_lp: float = 0.0
	var noise_state: int = 0x1337C0DE

	for i: int in range(total_samples):
		@warning_ignore("integer_division")
		var step: int = (i / samples_per_step) % 32
		var step_pos: int = i % samples_per_step
		var st: float = float(step_pos) * inv_sr

		noise_state = (noise_state * 1664525 + 1013904223) & 0x7FFFFFFF
		var white: float = (float(noise_state) / 1073741824.0) - 1.0

		# Kick drum (pitch-swept sine + click).
		var kick: float = 0.0
		if kick_mask[step] == 1:
			var k_env: float = exp(-st * 24.0)
			var k_freq: float = 42.0 + 115.0 * exp(-st * 55.0)
			kick = sin(TAU * k_freq * st) * k_env * 0.72

		# Industrial snare (body tone + snappy noise).
		var snare: float = 0.0
		if snare_mask[step] == 1:
			var s_env: float = exp(-st * 26.0)
			snare = (sin(TAU * 185.0 * st) * 0.35 + white * 0.65) * s_env * 0.56

		# Crisp 8th-note hi-hat.
		var hat: float = 0.0
		if (step % 2) == 0:
			hat = white * exp(-st * 90.0) * 0.14

		# Palm-muted distorted Drop-D bass.
		var bass: float = 0.0
		var bf: float = bass_pattern[step]
		if bf > 0.0:
			bass_phase = fmod(bass_phase + bf * inv_sr, 1.0)
			var b_env: float = exp(-st * 12.0)
			var raw_b: float = (2.0 * bass_phase - 1.0) * 0.6 + sin(TAU * bass_phase) * 0.4
			var driven: float = clampf(raw_b * 3.8, -1.0, 1.0)
			bass_lp += (driven - bass_lp) * 0.24
			bass = bass_lp * b_env * 0.52
		else:
			bass_lp *= 0.96

		var sample: float = clampf((kick + snare + hat + bass) * 0.78, -1.0, 1.0)
		sample *= _edge_window(i, total_samples)
		_write_pcm16(pcm, i, sample)

	return _make_loop_wav(pcm, total_samples, sample_rate)


static func _build_wave_2(total_samples: int, samples_per_step: int, sample_rate: int) -> AudioStreamWAV:
	# Wave 2: Heavy wall-of-sound Drop-D rhythm guitar power chords (root + 5th + octave).
	var chord_roots: PackedFloat32Array = PackedFloat32Array([
		FREQ_D2, FREQ_D2, 0.0, FREQ_D2, FREQ_EB2, FREQ_EB2, 0.0, FREQ_D2,
		FREQ_F2, FREQ_F2, 0.0, FREQ_D2, FREQ_EB2, 0.0, FREQ_D2, 0.0,
		FREQ_D2, FREQ_D2, 0.0, FREQ_D2, FREQ_G2, FREQ_G2, FREQ_F2, 0.0,
		FREQ_EB2, FREQ_EB2, 0.0, FREQ_D2, FREQ_F2, FREQ_EB2, FREQ_D2, 0.0,
	])

	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var inv_sr: float = 1.0 / float(sample_rate)
	var p1: float = 0.0
	var p2: float = 0.0
	var p3: float = 0.0
	var cab_lp: float = 0.0

	for i: int in range(total_samples):
		@warning_ignore("integer_division")
		var step: int = (i / samples_per_step) % 32
		var st: float = float(i % samples_per_step) * inv_sr
		var root: float = chord_roots[step]
		var gtr: float = 0.0
		if root > 0.0:
			p1 = fmod(p1 + root * inv_sr, 1.0)
			p2 = fmod(p2 + (root * 1.4983) * inv_sr, 1.0) # Perfect 5th
			p3 = fmod(p3 + (root * 2.005) * inv_sr, 1.0)  # Slightly detuned octave for thickness
			var env: float = minf(st * 180.0, 1.0) * exp(-st * 8.5)
			var s1: float = 2.0 * p1 - 1.0
			var s2: float = 2.0 * p2 - 1.0
			var s3: float = 1.0 if p3 < 0.5 else -1.0
			var mix: float = (s1 * 0.50 + s2 * 0.34 + s3 * 0.24)
			# High-gain metal amp waveshaper + 1-pole cabinet filter.
			var clipped: float = clampf(mix * 5.2, -1.0, 1.0)
			cab_lp += (clipped - cab_lp) * 0.22
			gtr = cab_lp * env * 0.54
		else:
			cab_lp *= 0.92

		var sample: float = clampf(gtr, -1.0, 1.0) * _edge_window(i, total_samples)
		_write_pcm16(pcm, i, sample)

	return _make_loop_wav(pcm, total_samples, sample_rate)


static func _build_wave_3(total_samples: int, samples_per_step: int, sample_rate: int) -> AudioStreamWAV:
	# Wave 3: Relentless 16th-note double-kick accents + aggressive industrial synth/octave counterpoint.
	var riff_notes: PackedFloat32Array = PackedFloat32Array([
		FREQ_D3, 0.0, FREQ_EB3, FREQ_D3, FREQ_F3, 0.0, FREQ_A3, FREQ_BB3,
		FREQ_A3, 0.0, FREQ_F3, FREQ_EB3, FREQ_D3, FREQ_F3, FREQ_EB3, 0.0,
		FREQ_D3, FREQ_D3, FREQ_G3, 0.0, FREQ_A3, FREQ_BB3, FREQ_A3, FREQ_G3,
		FREQ_F3, FREQ_EB3, FREQ_D3, FREQ_EB3, FREQ_F3, FREQ_A3, FREQ_BB3, FREQ_A3,
	])

	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var inv_sr: float = 1.0 / float(sample_rate)
	var p_lead: float = 0.0
	var p_sub: float = 0.0
	var synth_lp: float = 0.0
	var noise_state: int = 0x7A91E2D

	for i: int in range(total_samples):
		@warning_ignore("integer_division")
		var step: int = (i / samples_per_step) % 32
		var st: float = float(i % samples_per_step) * inv_sr

		noise_state = (noise_state * 1664525 + 1013904223) & 0x7FFFFFFF
		var white: float = (float(noise_state) / 1073741824.0) - 1.0

		# Relentless 16th-note double-kick accents on off-beats + crash accent on bar downbeats.
		var dbl_kick: float = 0.0
		if (step % 2) == 1:
			dbl_kick = sin(TAU * (46.0 + 95.0 * exp(-st * 60.0)) * st) * exp(-st * 30.0) * 0.34
		var crash: float = 0.0
		if step == 0 or step == 16:
			crash = white * exp(-st * 14.0) * 0.24

		# Polivoks-inspired snarling industrial synth counterpoint.
		var synth: float = 0.0
		var nf: float = riff_notes[step]
		if nf > 0.0:
			p_lead = fmod(p_lead + nf * inv_sr, 1.0)
			p_sub = fmod(p_sub + (nf * 0.502) * inv_sr, 1.0)
			var env: float = minf(st * 220.0, 1.0) * exp(-st * 11.0)
			var saw: float = (2.0 * p_lead - 1.0) * 0.65 + (1.0 if p_sub < 0.35 else -1.0) * 0.35
			var gritty: float = clampf(saw * 4.0, -1.0, 1.0)
			synth_lp += (gritty - synth_lp) * 0.30
			synth = synth_lp * env * 0.44
		else:
			synth_lp *= 0.92

		var sample: float = clampf(dbl_kick + crash + synth, -1.0, 1.0) * _edge_window(i, total_samples)
		_write_pcm16(pcm, i, sample)

	return _make_loop_wav(pcm, total_samples, sample_rate)


static func _build_rage_peak(total_samples: int, samples_per_step: int, sample_rate: int) -> AudioStreamWAV:
	# Rage Peak: Screaming high-register Phrygian dominant shred + aggressive sub-overdrive pulse.
	var shred_notes: PackedFloat32Array = PackedFloat32Array([
		FREQ_D4, FREQ_F4, FREQ_G4, FREQ_A4, FREQ_BB4, FREQ_A4, FREQ_G4, FREQ_F4,
		FREQ_D4, FREQ_EB4, FREQ_F4, FREQ_A4, FREQ_D5, FREQ_D5, FREQ_BB4, FREQ_A4,
		FREQ_D4, FREQ_F4, FREQ_A4, FREQ_D5, FREQ_BB4, FREQ_A4, FREQ_G4, FREQ_F4,
		FREQ_EB4, FREQ_F4, FREQ_A4, FREQ_BB4, FREQ_D5, FREQ_D5, FREQ_A4, FREQ_F4,
	])

	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var inv_sr: float = 1.0 / float(sample_rate)
	var p_main: float = 0.0
	var p_harm: float = 0.0
	var lead_lp: float = 0.0
	var noise_state: int = 0xCAFEBABE

	for i: int in range(total_samples):
		@warning_ignore("integer_division")
		var step: int = (i / samples_per_step) % 32
		var st: float = float(i % samples_per_step) * inv_sr
		var t: float = float(i) * inv_sr

		noise_state = (noise_state * 1664525 + 1013904223) & 0x7FFFFFFF
		var white: float = (float(noise_state) / 1073741824.0) - 1.0

		# High-register distorted lead shred with 6.5 Hz vibrato + harmonic octave scream.
		var nf: float = shred_notes[step]
		var vib: float = 1.0 + 0.012 * sin(TAU * 6.5 * t)
		p_main = fmod(p_main + (nf * vib) * inv_sr, 1.0)
		p_harm = fmod(p_harm + (nf * 1.4983 * vib) * inv_sr, 1.0)
		var env: float = minf(st * 260.0, 1.0) * (0.55 + 0.45 * exp(-st * 9.0))
		var raw: float = (2.0 * p_main - 1.0) * 0.65 + (1.0 if p_harm < 0.42 else -1.0) * 0.35
		var scream: float = clampf(raw * 6.5, -1.0, 1.0)
		lead_lp += (scream - lead_lp) * 0.36

		# Relentless Rage quarter-note overdrive sub-thump + snare rush.
		var pulse: float = 0.0
		if (step % 4) == 0:
			pulse = sin(TAU * (55.0 + 90.0 * exp(-st * 45.0)) * st) * exp(-st * 18.0) * 0.34
		var rush: float = white * exp(-st * 45.0) * 0.16

		var sample: float = clampf(lead_lp * env * 0.56 + pulse + rush, -1.0, 1.0)
		sample *= _edge_window(i, total_samples)
		_write_pcm16(pcm, i, sample)

	return _make_loop_wav(pcm, total_samples, sample_rate)


static func _edge_window(i: int, total_samples: int) -> float:
	if i < EDGE_FADE_SAMPLES:
		return 0.5 - 0.5 * cos(PI * float(i) / float(EDGE_FADE_SAMPLES))
	var tail: int = total_samples - 1 - i
	if tail < EDGE_FADE_SAMPLES:
		return 0.5 - 0.5 * cos(PI * float(tail) / float(EDGE_FADE_SAMPLES))
	return 1.0


static func _write_pcm16(pcm: PackedByteArray, sample_index: int, value: float) -> void:
	var s16: int = clampi(int(round(value * 32767.0)), -32768, 32767)
	var offset: int = sample_index * 2
	pcm[offset] = s16 & 0xFF
	pcm[offset + 1] = (s16 >> 8) & 0xFF


static func _make_loop_wav(pcm: PackedByteArray, total_samples: int, sample_rate: int) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = pcm
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total_samples
	return wav
