extends RefCounted
## Deterministic synth for the Herald's sounds (#474, `kb/references/enemy-audio-cues.md`).
## Built once at first use and cached (like the Brute's, no asset files). Mono 22.05 kHz so
## `AudioStreamPlayer3D` can place them. `LOOPS` cues come back with `LOOP_FORWARD` already set.

const SAMPLE_RATE := 22050

const CUES: Array[StringName] = [&"presence", &"attach", &"removed", &"tell", &"blast", &"crown"]
const LOOPS: Array[StringName] = [&"presence"]

const PRESENCE_LENGTH_S := 2.4
const LOOP_BLEND_S := 0.06
## The tell stream is played at `length / duration_s` pitch so it always spans the real tell.
const TELL_LENGTH_S := 0.7

static var _cache: Dictionary = {}


static func get_stream(cue: StringName) -> AudioStreamWAV:
	if not _cache.has(cue):
		var wav: AudioStreamWAV = build(cue)
		if wav != null and cue in LOOPS:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = wav.data.size() / 2
		_cache[cue] = wav
	return _cache[cue]


static func build(cue: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("herald_%s" % cue)
	match cue:
		&"presence":
			return _presence(rng)
		&"attach":
			return _snap(rng, false)
		&"removed":
			return _snap(rng, true)
		&"tell":
			return _tell(rng)
		&"blast":
			return _blast(rng)
		&"crown":
			return _crown(rng)
	return null


## Piston stilts and a loudspeaker feedback hum. Three stilt steps per loop: a pneumatic hiss burst
## (4-6 kHz) plus a rusty creak sweep, over a 312.5 Hz horn hum that wobbles and a thin 2.08 kHz
## feedback whine. Hum and whine are whole cycles per loop so the seam is clean. It is mid-high and
## tonal: the Claw is a rasp, the Pouncer a hiss, the Kite a low creak and the Brute a sub-bass chug.
static func _presence(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = int(PRESENCE_LENGTH_S * SAMPLE_RATE)
	var blend: int = int(LOOP_BLEND_S * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n + blend)
	var steps: int = 3
	var hiss := _Resonator.new(4200.0, 0.95)
	var hiss_hi := _Resonator.new(6500.0, 0.95)
	var creak := _Resonator.new(520.0, 0.99)
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var tw: float = fposmod(t, PRESENCE_LENGTH_S)
		var noise: float = rng.randf_range(-1.0, 1.0)
		var wobble: float = sin(TAU * 5.0 * tw / PRESENCE_LENGTH_S)
		var hum: float = sin(TAU * 750.0 * tw / PRESENCE_LENGTH_S + 0.6 * wobble) * 0.34
		hum += sin(TAU * 1500.0 * tw / PRESENCE_LENGTH_S) * 0.14
		var whine: float = sin(TAU * 5000.0 * tw / PRESENCE_LENGTH_S) * 0.06 \
			* (0.6 + 0.4 * sin(TAU * 3.0 * tw / PRESENCE_LENGTH_S))
		var cyc: float = fposmod(tw * float(steps) / PRESENCE_LENGTH_S, 1.0) # 0..1 inside one step
		var puff: float = pow(maxf(0.0, 1.0 - cyc * 2.6), 1.6) * minf(cyc * 80.0, 1.0)
		var s: float = hum + whine
		s += (hiss.step(noise) * 3.5 + hiss_hi.step(noise) * 2.2) * puff * 0.55
		var creak_env: float = pow(maxf(0.0, sin(PI * clampf((cyc - 0.35) / 0.5, 0.0, 1.0))), 2.0)
		s += creak.step(noise) * 2.5 * creak_env * 0.5
		out[i] = tanh(s * 1.3)
	return _finish(_loop_from(out, n, blend), 0.85, false)


## An electric snap. Attach: a bright crack, a fast downward zap and a spark rattle. Removed
## (`slack`): the same family but duller and falling, a fizzling discharge. 0.24-0.35 s.
static func _snap(rng: RandomNumberGenerator, slack: bool) -> AudioStreamWAV:
	var dur: float = 0.35 if slack else 0.24
	var out := _buffer(dur)
	var crack := _Resonator.new(1800.0 if slack else 3600.0, 0.93)
	var buzz := _Resonator.new(1200.0, 0.97)
	var phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		var f: float = lerpf(1500.0, 160.0, minf(t / 0.25, 1.0)) if slack else lerpf(2600.0, 420.0, minf(t / 0.09, 1.0))
		phase += TAU * f / SAMPLE_RATE
		var s: float = crack.step(noise) * 9.0 * exp(-t / (0.03 if slack else 0.012))
		s += noise * exp(-t / 0.004) * 0.8
		s += sin(phase) * exp(-t / (0.11 if slack else 0.05)) * 0.7
		s += buzz.step(noise) * 3.0 * exp(-t / 0.06) * (0.6 + 0.4 * sin(TAU * 140.0 * t))
		if not slack:
			s += sin(TAU * 60.0 * t) * exp(-t / 0.03) * 0.5 # the thunk of the clamp
		out[i] = tanh(s * 1.1)
	return _finish(out, 0.9, true)


## Feedback howl before the blast: a PA squeal climbing from 450 Hz to ~2.4 kHz with a siren-like
## vibrato, a second voice a fifth above and a growing static hiss. Grows louder to the end.
static func _tell(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = TELL_LENGTH_S
	var out := _buffer(dur)
	var hiss := _Resonator.new(5200.0, 0.95)
	var p1: float = 0.0
	var p2: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var x: float = t / dur
		var f: float = lerpf(450.0, 2400.0, pow(x, 1.6)) * (1.0 + 0.025 * sin(TAU * 9.0 * t))
		p1 += TAU * f / SAMPLE_RATE
		p2 += TAU * f * 1.5 / SAMPLE_RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		var env: float = pow(x, 0.8) * 0.9 + 0.1
		var s: float = (sin(p1) + 0.35 * sin(p1 * 2.0) + 0.4 * sin(p2)) * env * 0.55
		s += sin(TAU * 62.0 * t) * x * 0.25 # a swelling low throb
		s += hiss.step(noise) * 3.0 * x * x * 0.4
		out[i] = tanh(s * 1.4)
	return _finish(out, 0.9, true)


## The horn blast: a hard onset, a huge falling air-raid horn (two detuned saws 230 -> 150 Hz),
## a crushing low boom and a ringing tail through the horns.
static func _blast(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = 1.1
	var out := _buffer(dur)
	var crack := _Resonator.new(2400.0, 0.94)
	var tail := _Resonator.new(1600.0, 0.99)
	var pa: float = 0.0
	var pb: float = 0.0
	var boom: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		var f: float = lerpf(230.0, 150.0, minf(t / 0.9, 1.0))
		pa += f / SAMPLE_RATE
		pb += f * 1.012 / SAMPLE_RATE
		var saw: float = (fposmod(pa, 1.0) * 2.0 - 1.0) + (fposmod(pb, 1.0) * 2.0 - 1.0)
		var env: float = minf(t / 0.004, 1.0) * exp(-t / 0.5)
		var s: float = saw * 0.38 * env
		s += crack.step(noise) * 9.0 * exp(-t / 0.02) + noise * exp(-t / 0.008)
		boom += TAU * lerpf(90.0, 38.0, minf(t / 0.3, 1.0)) / SAMPLE_RATE
		s += sin(boom) * exp(-t / 0.25) * 1.5
		s += tail.step(noise) * 3.0 * exp(-t / 0.35) * 0.5
		out[i] = tanh(s * 1.1)
	return _finish(out, 0.95, true)


## A blown speaker: a brutal rip of noise and a hard-clipped squeal that collapses into low flutter,
## a rattle of loose cone and a hissing short-circuit. ~1.4 s.
static func _crown(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = 1.4
	var out := _buffer(dur)
	var crack := _Resonator.new(3000.0, 0.93)
	var rip := _Resonator.new(1100.0, 0.96)
	var fizz := _Resonator.new(6000.0, 0.94)
	var rattle := _Resonator.new(850.0, 0.985)
	var ph: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		var f: float = lerpf(1900.0, 90.0, pow(minf(t / 0.9, 1.0), 0.5))
		ph += TAU * f / SAMPLE_RATE
		var clip: float = clampf(sin(ph) * 3.0, -1.0, 1.0)
		var env: float = exp(-t / 0.4) * minf(t / 0.003, 1.0)
		var s: float = clip * 0.5 * env
		s += crack.step(noise) * 10.0 * exp(-t / 0.02) + noise * exp(-t / 0.01)
		s += rip.step(noise) * 4.0 * exp(-t / 0.13)
		s += fizz.step(noise) * 3.0 * exp(-t / 0.5) * (0.5 + 0.5 * sin(TAU * 31.0 * t))
		var flutter: float = maxf(0.0, sin(TAU * 17.0 * t))
		s += rattle.step(noise) * 3.0 * flutter * exp(-t / 0.45)
		out[i] = tanh(s)
	return _finish(out, 0.95, true)


## Crossfades the extra tail onto the head so the first sample continues the last one.
static func _loop_from(buf: PackedFloat32Array, n: int, blend: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	for i: int in n:
		out[i] = buf[i]
	for i: int in blend:
		var w: float = float(i) / float(blend)
		out[i] = buf[i] * w + buf[n + i] * (1.0 - w)
	return out


static func _buffer(dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(dur * SAMPLE_RATE))
	return out


## Scales to `target_peak`; one-shots get a short fade-out so they never end on a click.
static func _finish(samples: PackedFloat32Array, target_peak: float, fade_out: bool) -> AudioStreamWAV:
	var fade: int = int(0.015 * SAMPLE_RATE)
	var peak: float = 0.00001
	for i: int in samples.size():
		if fade_out:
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
		_a1 = 2.0 * _r * cos(TAU * freq / SAMPLE_RATE)

	func step(x: float) -> float:
		var y: float = x * (1.0 - _r) + _a1 * _y1 - _r * _r * _y2
		_y2 = _y1
		_y1 = y
		return y
