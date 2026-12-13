class_name LedgerAudioSynth
extends RefCounted
## The old synth "Mark" stamp (#660). The Ledger sounds are recorded takes now (#890); this one is
## only still built by `ui/hud/tool_get_card.gd` for its sting, which `WorldSfx` silences in favour of
## `sfx_pickup_tool_unlock`. Delete this file with that line.

const SAMPLE_RATE := 44100
const FADE_OUT_S := 0.02

const SOUND_MARK := &"mark"
const DURATION_S := 0.8
const PEAK := 0.7

static var _cache: Dictionary = {}


static func build(sound_id: StringName) -> AudioStreamWAV:
	if sound_id != SOUND_MARK:
		return null
	if not _cache.has(sound_id):
		_cache[sound_id] = _finalize(_mark(), PEAK)
	return _cache[sound_id]


## Ink-stamp thump with a short ring-out (0.8 s).
static func _mark() -> PackedFloat32Array:
	var s := _blank()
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


static func _blank() -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(round(DURATION_S * SAMPLE_RATE)))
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
