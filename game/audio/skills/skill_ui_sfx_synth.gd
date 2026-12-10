class_name SkillUiSfxSynth
extends RefCounted
## Deterministic procedural synth for the four skill-tree sounds (#525), and the baker for
## `game/audio/skills/*.wav`. Recipe and references: `kb/references/skill-tree-audio.md`.
##
## buy         heavy iron clunk: crack + dropping body + inharmonic steel ring   (down, heavy)
## refund      three descending pawl clicks + a loose spring thunk                  (stepped down)
## point_earned two struck-pipe chimes, the second a fifth up                       (up)
## denied      two dull low knocks, no ring                                         (flat, low)
##
## 44.1 kHz 16-bit mono. Every sound is peak-normalised to TARGET_PEAK_DBFS and <= MAX_DURATION_S.
## Bake with: godot --headless --path game --script res://audio/skills/bake.gd

const WeaponSynth := preload("res://audio/weapons/weapon_sfx_synth.gd")

const SAMPLE_RATE: int = 44100
const MAX_DURATION_S: float = 0.6
const TARGET_PEAK_DBFS: float = -3.0

const SOUND_BUY := &"buy"
const SOUND_REFUND := &"refund"
const SOUND_POINT_EARNED := &"point_earned"
const SOUND_DENIED := &"denied"
const SOUND_IDS: Array[StringName] = [SOUND_BUY, SOUND_REFUND, SOUND_POINT_EARNED, SOUND_DENIED]

const WAV_DIR := "res://audio/skills"
const SEEDS: Dictionary = {
	SOUND_BUY: 0x5251A01,
	SOUND_REFUND: 0x5251A02,
	SOUND_POINT_EARNED: 0x5251A03,
	SOUND_DENIED: 0x5251A04,
}


static func wav_path(sound_id: StringName) -> String:
	return "%s/%s.wav" % [WAV_DIR, String(sound_id)]


static func synthesize_samples(sound_id: StringName) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(SEEDS.get(sound_id, 0x5251A00))
	var samples: PackedFloat32Array
	match sound_id:
		SOUND_BUY:
			samples = _synth_buy(rng)
		SOUND_REFUND:
			samples = _synth_refund(rng)
		SOUND_POINT_EARNED:
			samples = _synth_point_earned(rng)
		SOUND_DENIED:
			samples = _synth_denied(rng)
		_:
			return PackedFloat32Array()
	_fade_edges(samples, 0.0005, 0.02)
	_normalize_peak_db(samples, TARGET_PEAK_DBFS)
	return samples


static func build_stream(sound_id: StringName) -> AudioStreamWAV:
	return WeaponSynth.samples_to_stream(synthesize_samples(sound_id), SAMPLE_RATE)


static func measure(sound_id: StringName) -> Dictionary:
	var samples: PackedFloat32Array = synthesize_samples(sound_id)
	var peak: float = 0.0
	var sum_sq: float = 0.0
	for s: float in samples:
		peak = maxf(peak, absf(s))
		sum_sq += s * s
	var rms: float = sqrt(sum_sq / maxf(1.0, float(samples.size())))
	return {
		"duration_s": float(samples.size()) / float(SAMPLE_RATE),
		"peak_dbfs": 20.0 * log(maxf(peak, 1e-9)) / log(10.0),
		"rms_dbfs": 20.0 * log(maxf(rms, 1e-9)) / log(10.0),
	}


static func bake_all() -> Dictionary:
	var report: Dictionary = {}
	for sound_id: StringName in SOUND_IDS:
		var path: String = wav_path(sound_id)
		var err: Error = WeaponSynth.save_wav(path, synthesize_samples(sound_id), SAMPLE_RATE)
		report[sound_id] = {"path": path, "error": err, "stats": measure(sound_id)}
	return report


# --- sounds -------------------------------------------------------------------------------------

static func _alloc(duration_s: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(roundf(duration_s * float(SAMPLE_RATE))))
	return buf


## One-pole low-pass helper: returns new state.
static func _lp(state: float, input: float, cutoff_hz: float) -> float:
	var a: float = 1.0 - exp(-TAU * cutoff_hz / float(SAMPLE_RATE))
	return state + a * (input - state)


## Heavy iron clunk, 0.42 s.
static func _synth_buy(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _alloc(0.42)
	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var lp: float = 0.0
	var body_phase: float = 0.0
	for i: int in range(out.size()):
		var t: float = float(i) * inv_sr
		var white: float = rng.randf_range(-1.0, 1.0)
		lp = _lp(lp, white, 4200.0)
		var crack: float = (white - lp) * exp(-t / 0.0022) * 0.9
		var freq: float = 62.0 + 95.0 * exp(-t / 0.018)
		body_phase += TAU * freq * inv_sr
		var body: float = tanh(sin(body_phase) * 2.4) * exp(-t / 0.07) * 0.95
		var ring: float = (
			sin(TAU * 640.0 * t) * 0.30 * exp(-t / 0.11)
			+ sin(TAU * 1010.0 * t) * 0.20 * exp(-t / 0.085)
			+ sin(TAU * 1630.0 * t) * 0.10 * exp(-t / 0.05)
		)
		out[i] = crack + body + ring
	return out


## Pawl ratchet, 0.36 s: three clicks stepping down, then a loose spring thunk.
static func _synth_refund(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _alloc(0.36)
	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var click_times: Array[float] = [0.0, 0.065, 0.13]
	var click_freqs: Array[float] = [2300.0, 1850.0, 1450.0]
	var lp: float = 0.0
	for i: int in range(out.size()):
		var t: float = float(i) * inv_sr
		var white: float = rng.randf_range(-1.0, 1.0)
		lp = _lp(lp, white, 3000.0)
		var hp_noise: float = white - lp
		var v: float = 0.0
		for k: int in range(click_times.size()):
			var tk: float = t - click_times[k]
			if tk < 0.0:
				continue
			v += hp_noise * exp(-tk / 0.0035) * 0.55
			v += sin(TAU * click_freqs[k] * tk) * exp(-tk / 0.012) * 0.5
		var tt: float = t - 0.2
		if tt >= 0.0:
			var spring: float = sin(TAU * (118.0 - 30.0 * tt / 0.15) * tt)
			v += tanh(spring * 1.8) * exp(-tt / 0.05) * 0.85
		out[i] = v
	return out


## Two struck-pipe chimes rising a fifth, 0.5 s.
static func _synth_point_earned(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _alloc(0.5)
	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var lp: float = 0.0
	var notes: Array[float] = [740.0, 1110.0]
	var starts: Array[float] = [0.0, 0.1]
	for i: int in range(out.size()):
		var t: float = float(i) * inv_sr
		var white: float = rng.randf_range(-1.0, 1.0)
		lp = _lp(lp, white, 5000.0)
		var v: float = 0.0
		for k: int in range(notes.size()):
			var tk: float = t - starts[k]
			if tk < 0.0:
				continue
			var f: float = notes[k]
			var decay: float = 0.16 if k == 0 else 0.24
			v += (white - lp) * exp(-tk / 0.003) * 0.25
			v += sin(TAU * f * tk) * exp(-tk / decay) * 0.6
			v += sin(TAU * f * 2.76 * tk) * exp(-tk / 0.05) * 0.2
			v += sin(TAU * f * 0.5 * tk) * exp(-tk / 0.09) * 0.25
		out[i] = v
	return out


## Dull deny, 0.17 s: two low-passed knocks, the second lower. No ring.
static func _synth_denied(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _alloc(0.17)
	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var lp: float = 0.0
	var phase1: float = 0.0
	var phase2: float = 0.0
	for i: int in range(out.size()):
		var t: float = float(i) * inv_sr
		var white: float = rng.randf_range(-1.0, 1.0)
		lp = _lp(lp, white, 700.0)
		phase1 += TAU * (110.0 + 40.0 * exp(-t / 0.01)) * inv_sr
		var v: float = (lp * 2.0 + sin(phase1) * 0.8) * exp(-t / 0.032)
		var t2: float = t - 0.075
		if t2 >= 0.0:
			phase2 += TAU * (82.0 + 30.0 * exp(-t2 / 0.01)) * inv_sr
			v += (lp * 2.0 + sin(phase2) * 0.8) * exp(-t2 / 0.04) * 0.9
		out[i] = v
	return out


# --- post ---------------------------------------------------------------------------------------

static func _fade_edges(samples: PackedFloat32Array, fade_in_s: float, fade_out_s: float) -> void:
	var n: int = samples.size()
	var fi: int = mini(n, int(fade_in_s * float(SAMPLE_RATE)))
	var fo: int = mini(n, int(fade_out_s * float(SAMPLE_RATE)))
	for i: int in range(fi):
		samples[i] *= float(i) / float(maxi(1, fi))
	for i: int in range(fo):
		samples[n - 1 - i] *= float(i) / float(maxi(1, fo))


static func _normalize_peak_db(samples: PackedFloat32Array, target_dbfs: float) -> void:
	var peak: float = 0.0
	for s: float in samples:
		peak = maxf(peak, absf(s))
	if peak <= 1e-9:
		return
	var gain: float = pow(10.0, target_dbfs / 20.0) / peak
	for i: int in range(samples.size()):
		samples[i] *= gain
