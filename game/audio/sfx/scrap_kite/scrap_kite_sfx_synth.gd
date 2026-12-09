extends RefCounted
## Deterministic synth for the Scrap Kite's sounds (#398, `kb/references/scrap-kite-audio.md`).
## The game plays the baked WAVs next to this file; rebake with
## `godot --headless --path game --script res://audio/sfx/scrap_kite/bake.gd`.

const SAMPLE_RATE := 44100

## Length of the harpoon tell the ratchet is built for (`kite_stop_s + kite_windup_s`).
## The controller stretches it with `pitch_scale` if the tuning changes.
const TELL_S := 0.9
## Where in the tell the winch latches shut (just before the throw).
const LATCH_S := 0.88
## Seamless loop length.
const LOOP_S := 2.4
const FLAP_PERIOD_S := 0.8

## cue -> file name (`<cue>.wav`). One take each: the controller adds pitch and level jitter.
const CUES: Array[StringName] = [
	&"circle", &"tell", &"throw", &"impact", &"clang", &"core_break", &"crash",
]


static func build(cue: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("scrap_kite_%s" % cue)
	match cue:
		&"circle":
			return _circle(rng)
		&"tell":
			return _tell(rng)
		&"throw":
			return _throw(rng)
		&"impact":
			return _impact(rng)
		&"clang":
			return _clang(rng)
		&"core_break":
			return _core_break(rng)
		&"crash":
			return _crash(rng)
	return null


## Rusted hinges and a flapping sail, seamless. Three wing beats (a low whoomp and a cloth snap)
## with a hinge squeal between them. Squeals are tonal and sit at 600-2500 Hz so the ear can place
## them; the Pouncer's circling hiss is broadband noise and the Claw's snarl is low and rough.
static func _circle(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var xf: int = int(0.12 * SAMPLE_RATE)
	var n: int = int(LOOP_S * SAMPLE_RATE)
	var raw := _buffer(LOOP_S + 0.12)
	var low := 0.0
	var cloth := _Resonator.new(1700.0, 0.97)
	var flutter := _Resonator.new(420.0, 0.96)
	var squeals: Array[Array] = [[0.20, 0.42, 560.0, 800.0], [0.98, 0.36, 900.0, 640.0], [1.62, 0.46, 700.0, 1010.0]]
	for i: int in raw.size():
		var t: float = float(i) / SAMPLE_RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.035)
		var beat: float = fposmod(t, FLAP_PERIOD_S)
		# whoomp of air under the wing
		var whoomp: float = (low * 5.5 + sin(TAU * lerpf(78.0, 44.0, minf(beat / 0.2, 1.0)) * beat) * 0.9) \
			* exp(-beat / 0.09) * minf(beat / 0.006, 1.0)
		# the sail cracks taut at the bottom of the stroke
		var snap_t: float = beat - 0.13
		var snap: float = 0.0
		if snap_t >= 0.0:
			snap = cloth.step(noise) * 6.0 * exp(-snap_t / 0.035)
		# sail flutter: soft band noise, swelling with each beat
		var swell: float = 0.25 * exp(-beat / 0.3) + 0.04
		var rustle: float = flutter.step(noise) * 3.0 * swell * (0.6 + 0.4 * sin(TAU * 11.0 * t))
		out_add(raw, i, whoomp * 0.75 + snap * 0.5 + rustle)
	# hinge squeals: stick-slip pulse train through two resonances, pitch gliding
	for s: Array in squeals:
		var start: int = int(float(s[0]) * SAMPLE_RATE)
		var count: int = int(float(s[1]) * SAMPLE_RATE)
		var ra := _Resonator.new(float(s[2]), 0.985)
		var rb := _Resonator.new(float(s[2]) * 2.35, 0.98)
		var cycle: float = 0.0
		for k: int in count:
			if start + k >= raw.size():
				break
			var x: float = float(k) / float(count)
			var f: float = lerpf(float(s[2]), float(s[3]), x)
			ra.retune(f)
			rb.retune(f * 2.35)
			cycle += (72.0 + 22.0 * sin(TAU * 5.0 * x)) / SAMPLE_RATE
			if cycle >= 1.0:
				cycle -= 1.0
			var src: float = (1.0 - 2.0 * cycle) * (0.8 + 0.2 * rng.randf_range(-1.0, 1.0))
			var env: float = sin(PI * x) * (0.7 + 0.3 * sin(TAU * 17.0 * x))
			out_add(raw, start + k, (ra.step(src) * 4.0 + rb.step(src) * 2.0) * env * 0.42)
	# wrap the tail onto the head so the loop has no seam
	var out := _buffer(LOOP_S)
	for i: int in n:
		if i < xf:
			var w: float = float(i) / float(xf)
			out[i] = raw[i] * w + raw[n + i] * (1.0 - w)
		else:
			out[i] = raw[i]
	var wav := _finish(out, 0.80, false)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


## Winch ratchet: a pawl clicking over a gear, slow then faster and faster, the cable rattling
## tighter, ending in a hard latch clank. It is a click train with no sustained tone, so it can't
## be mistaken for the Pouncer's rising whistle or the Claw's servo whine.
static func _tell(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = LATCH_S + 0.2
	var out := _buffer(dur)
	var chain := _Resonator.new(310.0, 0.95)
	var tick := _Resonator.new(2600.0, 0.9)
	var phase: float = 0.0
	var click_times: Array[float] = []
	var t_prev: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		if t >= LATCH_S:
			break
		var x: float = t / LATCH_S
		phase += lerpf(6.0, 40.0, pow(x, 1.7)) * (t - t_prev)
		t_prev = t
		if phase >= 1.0:
			phase -= 1.0
			click_times.append(t)
	for c: int in click_times.size():
		var ct: float = click_times[c]
		var x: float = ct / LATCH_S
		var amp: float = lerpf(0.45, 1.0, x)
		var pitch: float = lerpf(1180.0, 1700.0, x) * (1.0 + 0.06 * sin(float(c) * 2.1))
		var first: int = int(ct * SAMPLE_RATE)
		for k: int in int(0.035 * SAMPLE_RATE):
			if first + k >= out.size():
				break
			var age: float = float(k) / SAMPLE_RATE
			out[first + k] += _tick(age, pitch) * amp * 0.7
			out[first + k] += tick.step(rng.randf_range(-1.0, 1.0)) * 2.5 * exp(-age / 0.003) * amp
	# the cable under load: a dull rattle that rises with the tension
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		if t < LATCH_S:
			var x: float = t / LATCH_S
			out[i] += chain.step(rng.randf_range(-1.0, 1.0)) * 1.8 * x * x * (0.6 + 0.4 * sin(TAU * lerpf(18.0, 60.0, x) * t))
	# latch: iron on iron, two hits and a short ring
	var latch: int = int(LATCH_S * SAMPLE_RATE)
	for k: int in out.size() - latch:
		var age: float = float(k) / SAMPLE_RATE
		out[latch + k] += (_clack(age, 340.0) * 1.1 + _clack(age - 0.012, 920.0) * 0.8
			+ sin(TAU * 205.0 * age) * exp(-age / 0.07) * 0.8) * 0.9
	return _finish(out, 0.92)


## Harpoon leaving the winch: a release clack, a rushing whoosh and a thin cable zip.
static func _throw(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = 0.55
	var out := _buffer(dur)
	var air := _Resonator.new(600.0, 0.93)
	var zip := _Resonator.new(4200.0, 0.97)
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var x: float = t / dur
		var noise: float = rng.randf_range(-1.0, 1.0)
		air.retune(lerpf(500.0, 1900.0, sin(PI * minf(x * 1.3, 1.0) * 0.5 + 0.0)) * (1.0 - 0.45 * maxf(x - 0.4, 0.0)))
		var env: float = minf(t / 0.03, 1.0) * exp(-maxf(t - 0.14, 0.0) / 0.2)
		var s: float = air.step(noise) * 1.5 * env + zip.step(noise) * 0.7 * env * exp(-t / 0.12)
		s += _clack(t, 780.0) * 0.8 + _clack(t - 0.006, 1450.0) * 0.4
		out[i] = tanh(s)
	return _finish(out, 0.82)


## Harpoon biting into the player or a wall: a dull metallic thud, a short ring, scattering grit.
static func _impact(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = 0.5
	var out := _buffer(dur)
	var phase: float = 0.0
	var grit := _Resonator.new(1900.0, 0.96)
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		phase += TAU * lerpf(150.0, 52.0, minf(t / 0.09, 1.0)) / SAMPLE_RATE
		var s: float = sin(phase) * exp(-t / 0.07) * 1.5
		s += _clack(t, 410.0) * 0.9 + _clack(t - 0.002, 1130.0) * 0.5
		s += grit.step(rng.randf_range(-1.0, 1.0)) * 4.0 * exp(-t / 0.025)
		out[i] = tanh(s)
	return _finish(out, 0.88)


## The reflected harpoon rings the lift core: louder, longer and more bell-like than the impact.
static func _clang(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = 1.0
	var out := _buffer(dur)
	var partials: Array[Array] = [[520.0, 1.0, 0.32], [1190.0, 0.8, 0.24], [1870.0, 0.6, 0.18], [2690.0, 0.45, 0.12], [3720.0, 0.3, 0.08]]
	var crack := _Resonator.new(3300.0, 0.97)
	var phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var s: float = 0.0
		for p: Array in partials:
			s += sin(TAU * float(p[0]) * t) * float(p[1]) * exp(-t / float(p[2]))
		# slight beating so it sounds like struck metal, not a synth bell
		s += sin(TAU * 527.0 * t) * 0.7 * exp(-t / 0.3)
		phase += TAU * lerpf(130.0, 60.0, minf(t / 0.1, 1.0)) / SAMPLE_RATE
		s += sin(phase) * exp(-t / 0.09) * 1.4
		s += crack.step(rng.randf_range(-1.0, 1.0)) * 6.0 * exp(-t / 0.012)
		out[i] = tanh(s * 0.9) * minf(t / 0.0008, 1.0)
	return _finish(out, 0.95)


## The lift core breaks: a bright electric crack, then the motor sputtering and choking as it
## falls: gated bursts that get slower and lower.
static func _core_break(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = 1.3
	var out := _buffer(dur)
	var fizz := _Resonator.new(900.0, 0.96)
	var spark := _Resonator.new(4300.0, 0.95)
	var phase: float = 0.0
	var gate_phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var x: float = t / dur
		var noise: float = rng.randf_range(-1.0, 1.0)
		var s: float = spark.step(noise) * 7.0 * exp(-t / 0.03)
		s += sin(TAU * 140.0 * t) * exp(-t / 0.05) * 1.0
		gate_phase += lerpf(24.0, 5.0, x) / SAMPLE_RATE
		var gate: float = 1.0 if fposmod(gate_phase, 1.0) < lerpf(0.65, 0.3, x) else 0.0
		phase += TAU * lerpf(380.0, 70.0, x * x) / SAMPLE_RATE
		var motor: float = signf(sin(phase)) * 0.35 + sin(phase * 0.5) * 0.25
		fizz.retune(lerpf(1300.0, 500.0, x))
		var body: float = (motor + fizz.step(noise) * 4.0) * gate * (1.0 - x) * minf(t / 0.015, 1.0)
		# stray sparks
		if rng.randf() < 0.0012 * (1.0 - x):
			s += rng.randf_range(0.5, 1.0)
		out[i] = tanh((s + body * 1.1) * 1.1)
	return _finish(out, 0.90)


## Hitting the ground: a heavy low thud, a crunch, then loose scrap bouncing and settling.
static func _crash(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = 1.3
	var out := _buffer(dur)
	var crunch := _Resonator.new(520.0, 0.95)
	var phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		phase += TAU * lerpf(95.0, 34.0, minf(t / 0.25, 1.0)) / SAMPLE_RATE
		var s: float = sin(phase) * exp(-t / 0.18) * 1.7
		s += crunch.step(rng.randf_range(-1.0, 1.0)) * 7.0 * exp(-t / 0.07)
		out[i] = s
	# scrap clatter: ~14 clacks, spread out and thinning
	var at: float = 0.05
	for c: int in 14:
		var f: float = rng.randf_range(300.0, 1900.0)
		var amp: float = rng.randf_range(0.35, 0.8) * (1.0 - float(c) / 18.0)
		var first: int = int(at * SAMPLE_RATE)
		for k: int in int(0.12 * SAMPLE_RATE):
			if first + k >= out.size():
				break
			out[first + k] += _clack(float(k) / SAMPLE_RATE, f) * amp
		at += rng.randf_range(0.03, 0.09) * (1.0 + float(c) * 0.12)
	for i: int in out.size():
		out[i] = tanh(out[i])
	return _finish(out, 0.92)


static func out_add(buf: PackedFloat32Array, i: int, v: float) -> void:
	buf[i] += v


static func _clack(t: float, freq: float) -> float:
	if t < 0.0:
		return 0.0
	return (sin(TAU * freq * t) + 0.6 * sin(TAU * freq * 2.37 * t) + 0.35 * sin(TAU * freq * 3.91 * t)) \
		* exp(-t / 0.025) * minf(t / 0.0008, 1.0)


## A pawl click: much shorter than `_clack`, so 40 clicks a second stay separate.
static func _tick(t: float, freq: float) -> float:
	if t < 0.0:
		return 0.0
	return (sin(TAU * freq * t) + 0.5 * sin(TAU * freq * 2.37 * t)) * exp(-t / 0.005) * minf(t / 0.0004, 1.0)


static func _buffer(dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(dur * SAMPLE_RATE))
	return out


## Scales to `target_peak` and writes 16-bit PCM. `fade_tail` fades the last 12 ms (not for loops).
static func _finish(samples: PackedFloat32Array, target_peak: float, fade_tail: bool = true) -> AudioStreamWAV:
	var fade: int = int(0.012 * SAMPLE_RATE)
	var peak: float = 0.00001
	for i: int in samples.size():
		if fade_tail:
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
