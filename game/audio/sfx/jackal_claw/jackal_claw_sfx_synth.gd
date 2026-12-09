extends RefCounted
## Deterministic synth for the Jackal Claw's voice and metal foley (#366,
## `kb/references/jackal-claw-audio.md`). The game plays the baked WAVs next to this file;
## rebake with `godot --headless --path game --script res://audio/sfx/jackal_claw/bake.gd`.

const SAMPLE_RATE := 44100

## cue -> number of takes. File names are `<cue>_<take>.wav`.
const TAKES := {
	&"snarl": 3,
	&"windup": 2,
	&"swipe": 2,
	&"hit": 2,
	&"parried": 1,
	&"pain": 3,
	&"pain_weak": 2,
	&"death": 2,
}


static func build(cue: StringName, take: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s_%d" % [cue, take])
	var shift: float = 1.0 + 0.09 * float(take - 1)
	match cue:
		&"snarl":
			return _snarl(rng, shift, 0.55 + 0.15 * float(take))
		&"windup":
			return _windup(rng, shift)
		&"swipe":
			return _swipe(rng, shift, false)
		&"hit":
			return _swipe(rng, shift, true)
		&"parried":
			return _parried(rng)
		&"pain":
			return _pain(rng, shift, false)
		&"pain_weak":
			return _pain(rng, shift, true)
		&"death":
			return _death(rng, shift)
	return null


## Growl: low rough voice with a throat flutter.
static func _snarl(rng: RandomNumberGenerator, shift: float, dur: float) -> AudioStreamWAV:
	var out := _buffer(dur)
	var f0: float = 96.0 * shift
	_voice(out, rng, 0.0, dur, [f0, f0 * 1.35, f0 * 1.2, f0 * 0.85], [430.0, 1050.0, 2300.0],
		0.9, rng.randf_range(34.0, 55.0), 0.30, 0.07, 0.12)
	return _finish(out, 0.80)


## Servo whine + blade scrape + bark, all rising: loudest just before the swipe lands.
static func _windup(rng: RandomNumberGenerator, shift: float) -> AudioStreamWAV:
	var dur: float = 0.52
	var out := _buffer(dur)
	var phase: float = 0.0
	var gear: float = 0.0
	var scrape_a := _Resonator.new(2100.0 * shift, 0.992)
	var scrape_b := _Resonator.new(3350.0 * shift, 0.990)
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var x: float = t / dur
		var env: float = minf(t / 0.004, 1.0) * (0.55 + 0.45 * x)
		var f: float = lerpf(310.0, 1180.0, x * x) * shift
		phase += TAU * f / SAMPLE_RATE
		gear += TAU * lerpf(38.0, 92.0, x) / SAMPLE_RATE
		var servo: float = (sin(phase) + 0.5 * sin(2.0 * phase) + 0.33 * sin(3.0 * phase)) \
			* (0.72 + 0.28 * signf(sin(gear)))
		var grit: float = rng.randf_range(-1.0, 1.0) * (1.0 if sin(gear * 2.7) > -0.2 else 0.15)
		scrape_a.retune(lerpf(1900.0, 2700.0, x) * shift)
		var scrape: float = scrape_a.step(grit) * 3.0 + scrape_b.step(grit) * 2.0
		out[i] = (servo * 0.30 + scrape * 0.9) * env
	_voice(out, rng, 0.0, dur, [150.0 * shift, 190.0 * shift, 250.0 * shift, 340.0 * shift],
		[700.0, 1400.0, 2700.0], 0.75, 62.0, 0.22, 0.05, 0.02)
	return _finish(out, 0.92)


## Claw through air and a clack; `hit` adds a low thud and a tearing rasp.
static func _swipe(rng: RandomNumberGenerator, shift: float, hit: bool) -> AudioStreamWAV:
	var dur: float = 0.30 if hit else 0.22
	var out := _buffer(dur)
	var air := _Resonator.new(700.0, 0.93)
	var tear := _Resonator.new(1500.0 * shift, 0.975)
	var thud_phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var x: float = minf(t / 0.18, 1.0)
		air.retune((600.0 + 2600.0 * sin(PI * x)) * shift)
		var noise: float = rng.randf_range(-1.0, 1.0)
		var s: float = air.step(noise) * 2.4 * sin(PI * x)
		s += _clack(t - 0.004, 1240.0 * shift) * 0.35
		if hit:
			var h: float = t - 0.045
			if h >= 0.0:
				thud_phase += TAU * lerpf(150.0, 55.0, minf(h / 0.06, 1.0)) / SAMPLE_RATE
				s += sin(thud_phase) * exp(-h / 0.055) * 1.3
				var stutter: float = 1.0 if fmod(h, 0.017) < 0.011 else 0.2
				s += tear.step(noise) * 3.2 * stutter * exp(-h / 0.07)
		out[i] = tanh(s)
	return _finish(out, 0.90 if hit else 0.75)


## Motor stalls and drops, with a choked yip.
static func _parried(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = 0.35
	var out := _buffer(dur)
	var phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		phase += TAU * lerpf(820.0, 130.0, sqrt(t / dur)) / SAMPLE_RATE
		var judder: float = 1.0 if fmod(t, 0.045) < 0.028 else 0.25
		out[i] = (sin(phase) + 0.45 * sin(3.0 * phase)) * judder * exp(-t / 0.16) * 0.5
	_voice(out, rng, 0.0, 0.16, [620.0, 520.0, 300.0], [900.0, 1700.0, 3000.0], 0.7, 70.0, 0.1, 0.03, 0.005)
	return _finish(out, 0.75)


## Up-down yip. Weakpoint: higher, longer, with the mask cracking.
static func _pain(rng: RandomNumberGenerator, shift: float, weak: bool) -> AudioStreamWAV:
	var dur: float = 0.34 if weak else 0.20
	var out := _buffer(dur)
	var peak_f: float = (1380.0 if weak else 900.0) * shift
	_voice(out, rng, 0.0, dur, [peak_f * 0.65, peak_f, peak_f * 0.8, peak_f * 0.45],
		[1000.0, 2000.0, 3300.0], 1.0, 80.0, 0.10, 0.04, 0.006)
	if weak:
		var crack := _Resonator.new(2900.0 * shift, 0.985)
		for i: int in out.size():
			var t: float = float(i) / SAMPLE_RATE
			out[i] = tanh(out[i] * 1.4 + crack.step(rng.randf_range(-1.0, 1.0)) * 5.0 * exp(-t / 0.03)
				+ _clack(t, 1750.0) * 0.5)
	return _finish(out, 0.93 if weak else 0.78)


## Four falling laugh notes, servo spinning down, scrap hitting the ground.
static func _death(rng: RandomNumberGenerator, shift: float) -> AudioStreamWAV:
	var dur: float = 1.05
	var out := _buffer(dur)
	var starts: Array[float] = [0.0, 0.17, 0.33, 0.50]
	var lengths: Array[float] = [0.15, 0.14, 0.15, 0.42]
	for n: int in starts.size():
		var f: float = 860.0 * shift * pow(0.76, float(n))
		_voice(out, rng, starts[n], lengths[n], [f * 0.85, f, f * 0.8, f * (0.35 if n == 3 else 0.65)],
			[850.0, 1600.0, 2800.0], 0.95 - 0.12 * float(n), 48.0, 0.12 + 0.05 * float(n), 0.05, 0.008)
	var phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		phase += TAU * lerpf(520.0, 45.0, t / dur) / SAMPLE_RATE
		out[i] += sin(phase) * (1.0 - t / dur) * 0.14
		out[i] += _clack(t - 0.58, 820.0) * 0.45 + _clack(t - 0.70, 1310.0) * 0.30 + _clack(t - 0.77, 610.0) * 0.22
	return _finish(out, 0.90)


## Adds an animal voice to `out`: a pulsed source following `pitch` (evenly spaced points), throat
## flutter at `flutter_hz`, `breath` noise, pitch `jitter`, then three formants.
static func _voice(out: PackedFloat32Array, rng: RandomNumberGenerator, start_s: float, dur: float,
		pitch: Array, formants: Array, gain: float, flutter_hz: float, breath: float,
		jitter: float, attack_s: float) -> void:
	var first: int = int(start_s * SAMPLE_RATE)
	var count: int = mini(int(dur * SAMPLE_RATE), out.size() - first)
	var filters: Array[_Resonator] = []
	for f: float in formants:
		filters.append(_Resonator.new(f, 0.975))
	var cycle: float = 0.0
	var wobble: float = 1.0
	var odd: bool = false
	for i: int in count:
		var t: float = float(i) / SAMPLE_RATE
		var x: float = float(i) / float(count)
		var at: float = x * float(pitch.size() - 1)
		var k: int = mini(int(at), pitch.size() - 2)
		cycle += lerpf(pitch[k], pitch[k + 1], at - float(k)) * wobble / SAMPLE_RATE
		if cycle >= 1.0:
			cycle -= 1.0
			wobble = 1.0 + rng.randf_range(-jitter, jitter)
			odd = not odd
		# a weaker every-other pulse puts a subharmonic under it: that is the rasp
		var pulse: float = ((1.0 - 2.0 * cycle) * (1.0 - cycle)) * (0.65 if odd else 1.0)
		var src: float = pulse + rng.randf_range(-1.0, 1.0) * breath
		var s: float = filters[0].step(src) * 3.0 + filters[1].step(src) * 2.2 + filters[2].step(src) * 1.3
		var env: float = minf(t / attack_s, 1.0) * minf((dur - t) / (dur * 0.3), 1.0)
		var flutter: float = 0.7 + 0.3 * sin(TAU * flutter_hz * t)
		out[first + i] += tanh((s + src * 0.2) * 1.3) * env * flutter * gain


static func _clack(t: float, freq: float) -> float:
	if t < 0.0:
		return 0.0
	return (sin(TAU * freq * t) + 0.6 * sin(TAU * freq * 2.37 * t) + 0.35 * sin(TAU * freq * 3.91 * t)) \
		* exp(-t / 0.025) * minf(t / 0.0008, 1.0)


static func _buffer(dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(dur * SAMPLE_RATE))
	return out


static func _finish(samples: PackedFloat32Array, target_peak: float) -> AudioStreamWAV:
	var fade: int = int(0.012 * SAMPLE_RATE)
	var peak: float = 0.00001
	for i: int in samples.size():
		samples[i] *= minf(float(samples.size() - 1 - i) / float(fade), 1.0)
		peak = maxf(peak, absf(samples[i]))
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i: int in samples.size():
		pcm.encode_s16(i * 2, int(round(samples[i] * (target_peak / peak) * 32767.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = pcm
	return wav


## Two-pole band-pass.
class _Resonator:
	var _r: float
	var _a1: float
	var _y1: float = 0.0
	var _y2: float = 0.0

	func _init(freq: float, r: float) -> void:
		_r = r
		retune(freq)

	func retune(freq: float) -> void:
		_a1 = 2.0 * _r * cos(TAU * freq / SAMPLE_RATE)

	func step(x: float) -> float:
		var y: float = x * (1.0 - _r) + _a1 * _y1 - _r * _r * _y2
		_y2 = _y1
		_y1 = y
		return y
