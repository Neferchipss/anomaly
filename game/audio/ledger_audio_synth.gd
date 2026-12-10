class_name LedgerAudioSynth
extends RefCounted
## Procedural 16-bit 44.1 kHz mono PCM for the five Ledger sounds (#660). Same approach as
## `CombatSfxSynth`: deterministic, clip-free `AudioStreamWAV`, peak below -3 dBFS.
## Every sound is discreet: short, mostly above 600 Hz or very low, never louder than the smash sounds.

const SAMPLE_RATE := 44100
const FADE_OUT_S := 0.02

const SOUND_REMNANT := &"remnant"
const SOUND_SALVAGE := &"salvage"
const SOUND_SECRET := &"secret"
const SOUND_CONTRABAND := &"contraband"
const SOUND_MARK := &"mark"
const SOUND_IDS: Array[StringName] = [SOUND_REMNANT, SOUND_SALVAGE, SOUND_SECRET, SOUND_CONTRABAND, SOUND_MARK]

## Target duration (s) for each sound, from the task spec. `build()` produces exactly this length.
const DURATIONS := {
	SOUND_REMNANT: 0.4,
	SOUND_SALVAGE: 0.09,
	SOUND_SECRET: 0.6,
	SOUND_CONTRABAND: 0.9,
	SOUND_MARK: 0.8,
}
## Peak level (linear) per sound; salvage is the quietest by design.
const PEAKS := {
	SOUND_REMNANT: 0.55,
	SOUND_SALVAGE: 0.22,
	SOUND_SECRET: 0.6,
	SOUND_CONTRABAND: 0.55,
	SOUND_MARK: 0.7,
}

static var _cache: Dictionary = {}


static func build(sound_id: StringName) -> AudioStreamWAV:
	if _cache.has(sound_id):
		return _cache[sound_id]
	var samples: PackedFloat32Array
	match sound_id:
		SOUND_REMNANT:
			samples = _remnant()
		SOUND_SALVAGE:
			samples = _salvage()
		SOUND_SECRET:
			samples = _secret()
		SOUND_CONTRABAND:
			samples = _contraband()
		SOUND_MARK:
			samples = _mark()
		_:
			return null
	var wav: AudioStreamWAV = _finalize(samples, float(PEAKS[sound_id]))
	_cache[sound_id] = wav
	return wav


## Decodes a built stream into floats (-1..1) for plots and tests.
static func decode(stream: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if stream == null:
		return out
	var n: int = stream.data.size() / 2
	out.resize(n)
	for i: int in n:
		out[i] = float(stream.data.decode_s16(i * 2)) / 32767.0
	return out


## Soft bone-tick plus a low, short bell (0.4 s).
static func _remnant() -> PackedFloat32Array:
	var s := _blank(SOUND_REMNANT)
	var rng := _rng(0x52454D4E)
	var prev: float = 0.0
	for i: int in s.size():
		var t: float = float(i) / SAMPLE_RATE
		var n: float = rng.randf_range(-1.0, 1.0)
		var hp: float = n - prev
		prev = n
		# Bone tick: a dry, band-limited click with a hollow 1.9 kHz body.
		var tick: float = (hp * 0.5 + sin(TAU * 1900.0 * t) * 0.5) * exp(-t / 0.006) * 0.9
		# Low bell: 330 Hz with an inharmonic 2.4x partial, ~0.12 s decay.
		var bell: float = (sin(TAU * 330.0 * t) * 0.8 + sin(TAU * 792.0 * t) * 0.25) * exp(-t / 0.11)
		s[i] = tanh(tick + bell * 0.8) * minf(t / 0.001, 1.0)
	return s


## A very light tick, 90 ms (the break sound itself is #631's).
static func _salvage() -> PackedFloat32Array:
	var s := _blank(SOUND_SALVAGE)
	var rng := _rng(0x53414C56)
	var prev: float = 0.0
	for i: int in s.size():
		var t: float = float(i) / SAMPLE_RATE
		var n: float = rng.randf_range(-1.0, 1.0)
		var hp: float = n - prev
		prev = n
		var tick: float = (hp * 0.35 + sin(TAU * 3100.0 * t) * 0.65) * exp(-t / 0.009)
		s[i] = tick * minf(t / 0.0006, 1.0)
	return s


## Latch click, then a dry wooden creak (0.6 s).
static func _secret() -> PackedFloat32Array:
	var s := _blank(SOUND_SECRET)
	var rng := _rng(0x53454352)
	var prev: float = 0.0
	var creak_phase: float = 0.0
	for i: int in s.size():
		var t: float = float(i) / SAMPLE_RATE
		var n: float = rng.randf_range(-1.0, 1.0)
		var hp: float = n - prev
		prev = n
		# Latch: two metal clicks 38 ms apart (catch, then release), brief 2.4 kHz ring.
		var click1: float = (hp * 0.6 + sin(TAU * 2400.0 * t) * 0.4) * exp(-t / 0.004)
		var t2: float = t - 0.038
		var click2: float = 0.0
		if t2 > 0.0:
			click2 = (hp * 0.5 + sin(TAU * 1700.0 * t2) * 0.5) * exp(-t2 / 0.005) * 0.8
		# Creak: a dry sawtooth-ish tone gliding 210 -> 140 Hz with jittered pulses, from 0.12 s.
		var t3: float = t - 0.12
		var creak: float = 0.0
		if t3 > 0.0:
			var f: float = lerpf(210.0, 140.0, clampf(t3 / 0.4, 0.0, 1.0)) * (1.0 + 0.06 * sin(TAU * 31.0 * t3))
			creak_phase += TAU * f / SAMPLE_RATE
			var saw: float = fmod(creak_phase / TAU, 1.0) * 2.0 - 1.0
			var gate: float = 0.55 + 0.45 * sin(TAU * 47.0 * t3 + 4.0 * sin(TAU * 9.0 * t3))
			var env: float = minf(t3 / 0.06, 1.0) * exp(-t3 / 0.22)
			creak = (saw * 0.5 + hp * 0.12) * gate * env * 0.55
		s[i] = tanh(click1 * 0.9 + click2 + creak)
	return s


## Sparse low stinger (0.9 s): two spaced sub thuds and a detuned minor-second drone. Nothing else is this low.
static func _contraband() -> PackedFloat32Array:
	var s := _blank(SOUND_CONTRABAND)
	for i: int in s.size():
		var t: float = float(i) / SAMPLE_RATE
		var thump1: float = sin(TAU * (62.0 - 14.0 * minf(t / 0.12, 1.0)) * t) * exp(-t / 0.13)
		var t2: float = t - 0.32
		var thump2: float = 0.0
		if t2 > 0.0:
			thump2 = sin(TAU * 46.0 * t2) * exp(-t2 / 0.2) * 0.9
		# Drone: A1 plus a flat minor second, slow swell and fade; unsettling, not loud.
		var swell: float = minf(t / 0.25, 1.0) * exp(-maxf(t - 0.25, 0.0) / 0.35)
		var drone: float = (sin(TAU * 55.0 * t) + sin(TAU * 58.3 * t) * 0.8 + sin(TAU * 110.0 * t) * 0.18) * 0.35 * swell
		s[i] = tanh((thump1 + thump2 + drone) * 1.1) * minf(t / 0.004, 1.0)
	return s


## Ink-stamp thump with a short ring-out (0.8 s).
static func _mark() -> PackedFloat32Array:
	var s := _blank(SOUND_MARK)
	var rng := _rng(0x4D41524B)
	var prev: float = 0.0
	var phase: float = 0.0
	for i: int in s.size():
		var t: float = float(i) / SAMPLE_RATE
		var n: float = rng.randf_range(-1.0, 1.0)
		var lp: float = prev + (n - prev) * 0.12
		prev = lp
		# Thump: pitch-dropping body 140 -> 62 Hz, plus a low-passed paper/ink slap.
		phase += TAU * (62.0 + 78.0 * exp(-t / 0.03)) / SAMPLE_RATE
		var thump: float = tanh(sin(phase) * 1.5) * exp(-t / 0.07)
		var slap: float = lp * 3.0 * exp(-t / 0.012)
		# Ring-out: the wooden handle and plate, 880 Hz + 1317 Hz, 0.25 s tail.
		var ring: float = (sin(TAU * 880.0 * t) * 0.3 + sin(TAU * 1317.0 * t) * 0.16) * exp(-t / 0.2) * minf(t / 0.003, 1.0)
		s[i] = tanh((thump + slap * 0.5 + ring) * 1.15) * minf(t / 0.0008, 1.0)
	return s


static func _blank(sound_id: StringName) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(round(float(DURATIONS[sound_id]) * SAMPLE_RATE)))
	return s


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


static func _finalize(samples: PackedFloat32Array, target_peak: float) -> AudioStreamWAV:
	var count: int = samples.size()
	var fade: int = mini(int(round(FADE_OUT_S * SAMPLE_RATE)), count)
	for i: int in fade:
		var u: float = float(i) / float(maxi(fade - 1, 1))
		samples[count - fade + i] *= 0.5 * (1.0 + cos(PI * u))
	var peak: float = 0.0
	for i: int in count:
		peak = maxf(peak, absf(samples[i]))
	var gain: float = target_peak / peak if peak > 0.00001 else 0.0
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i: int in count:
		pcm.encode_s16(i * 2, clampi(int(round(samples[i] * gain * 32767.0)), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav
