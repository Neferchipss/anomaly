extends RefCounted
## Deterministic synth for the smash sounds of Breakable props (#631, `kb/references/smash-feel.md`).
## The game plays the baked WAVs next to this file; rebake with
## `godot --headless --path game --script res://audio/sfx/breakables/bake.gd`.
## Each is one crunchy hit: a bright transient crack in the first 15 ms (the "crunch" the ear reads
## as a break), then the material's own body and debris tail.

const SAMPLE_RATE := 44100
const PEAK := 0.72

## material -> file `break_<material>.wav`
const MATERIALS: Array[StringName] = [&"wood", &"metal", &"glass", &"junk", &"cover"]

## Which material each Breakable `kind` breaks with.
const KIND_MATERIAL := {
	"crate": &"wood",
	"cover_crate": &"cover",
	"drum": &"metal",
	"lamp": &"glass",
	"jar": &"glass",
	"junk": &"junk",
}


static func material_for(kind: String) -> StringName:
	return KIND_MATERIAL.get(kind, &"junk")


static func build(material: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("break_%s" % material)
	var buf: PackedFloat32Array
	match material:
		&"wood":
			buf = _wood(rng, 0.45, false)
		&"cover":
			buf = _wood(rng, 0.6, true)
		&"metal":
			buf = _metal(rng)
		&"glass":
			buf = _glass(rng)
		&"junk":
			buf = _junk(rng)
		_:
			return null
	return _to_wav(buf)


## Planks snap: a sharp crack, splinter clicks scattered over 0.15 s and a knock of the box body.
## Cover crates are the same with a heavy sub thump and a longer tail.
static func _wood(rng: RandomNumberGenerator, length_s: float, heavy: bool) -> PackedFloat32Array:
	var buf := _buffer(length_s)
	var crack := _Resonator.new(2600.0, 0.93)
	for i: int in buf.size():
		var t: float = float(i) / SAMPLE_RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		buf[i] += crack.step(noise) * 3.0 * exp(-t / 0.010)
		buf[i] += noise * 0.5 * exp(-t / 0.004)
		var f: float = 95.0 if heavy else 170.0
		var body: float = sin(TAU * f * t * (1.0 - 0.3 * minf(t / 0.2, 1.0)))
		buf[i] += body * (1.3 if heavy else 0.8) * exp(-t / (0.11 if heavy else 0.06))
	var splinters: int = 9 if heavy else 7
	for s: int in splinters:
		_add_click(buf, rng, rng.randf_range(0.006, 0.17), rng.randf_range(700.0, 2400.0), 0.016, rng.randf_range(0.6, 1.2))
	if heavy:
		for s: int in 5:
			_add_click(buf, rng, rng.randf_range(0.12, 0.4), rng.randf_range(300.0, 900.0), 0.03, 0.7)
	return buf


## A dented drum: inharmonic ring (a struck sheet), a clank transient and a rattle of loose scrap.
static func _metal(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var buf := _buffer(0.6)
	var modes: Array[Array] = [[212.0, 0.26, 1.0], [388.0, 0.20, 0.8], [655.0, 0.15, 0.7], [1090.0, 0.10, 0.5], [1730.0, 0.07, 0.4]]
	var clank := _Resonator.new(3300.0, 0.95)
	for i: int in buf.size():
		var t: float = float(i) / SAMPLE_RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		buf[i] += clank.step(noise) * 2.8 * exp(-t / 0.012)
		for m: Array in modes:
			buf[i] += sin(TAU * float(m[0]) * t) * float(m[2]) * exp(-t / float(m[1])) * 0.55
	for s: int in 6:
		_add_click(buf, rng, rng.randf_range(0.05, 0.3), rng.randf_range(1800.0, 4200.0), 0.02, 0.5)
	return buf


## Glass: a burst of hiss and then many small ringing shards.
static func _glass(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var buf := _buffer(0.55)
	var hiss := _Resonator.new(5200.0, 0.9)
	for i: int in buf.size():
		var t: float = float(i) / SAMPLE_RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		buf[i] += hiss.step(noise) * 2.4 * exp(-t / 0.035)
		buf[i] += noise * 0.6 * exp(-t / 0.003)
	for s: int in 22:
		var start: float = rng.randf_range(0.0, 0.32)
		var freq: float = rng.randf_range(2200.0, 7200.0)
		var decay: float = rng.randf_range(0.03, 0.11)
		var amp: float = rng.randf_range(0.25, 0.7)
		var first: int = int(start * SAMPLE_RATE)
		for k: int in int(decay * 5.0 * SAMPLE_RATE):
			if first + k >= buf.size():
				break
			var tt: float = float(k) / SAMPLE_RATE
			buf[first + k] += sin(TAU * freq * tt) * amp * exp(-tt / decay)
	return buf


## Junk: a dull collapse. Low noise thump, then loose scrap tumbling.
static func _junk(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var buf := _buffer(0.5)
	var low := 0.0
	var crack := _Resonator.new(1400.0, 0.9)
	for i: int in buf.size():
		var t: float = float(i) / SAMPLE_RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.12)
		buf[i] += low * 5.0 * exp(-t / 0.07)
		buf[i] += crack.step(noise) * 2.2 * exp(-t / 0.012)
		buf[i] += sin(TAU * 120.0 * t) * 0.9 * exp(-t / 0.05)
	for s: int in 12:
		_add_click(buf, rng, rng.randf_range(0.03, 0.38), rng.randf_range(500.0, 3000.0), 0.022, rng.randf_range(0.3, 0.8))
	return buf


static func _add_click(buf: PackedFloat32Array, rng: RandomNumberGenerator, start_s: float, freq: float, decay_s: float, amp: float) -> void:
	var res := _Resonator.new(freq, 0.96)
	var first: int = int(start_s * SAMPLE_RATE)
	for k: int in int(decay_s * 6.0 * SAMPLE_RATE):
		if first + k >= buf.size():
			break
		var tt: float = float(k) / SAMPLE_RATE
		var kick: float = rng.randf_range(-1.0, 1.0) if k < 8 else 0.0
		buf[first + k] += res.step(kick) * 6.0 * amp * exp(-tt / decay_s)


static func _buffer(length_s: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(length_s * SAMPLE_RATE))
	return buf


## Normalise to `PEAK`, fade the last 20 ms and make 16-bit mono.
static func _to_wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	var top: float = 0.0001
	for v: float in buf:
		top = maxf(top, absf(v))
	var gain: float = PEAK / top
	var fade: int = int(0.02 * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i: int in buf.size():
		var v: float = buf[i] * gain
		var left: int = buf.size() - i
		if left < fade:
			v *= float(left) / fade
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


class _Resonator:
	var _a1: float
	var _a2: float
	var _y1: float = 0.0
	var _y2: float = 0.0

	func _init(freq: float, r: float) -> void:
		_a1 = 2.0 * r * cos(TAU * freq / 44100.0)
		_a2 = -r * r

	func step(x: float) -> float:
		var y: float = x * 0.1 + _a1 * _y1 + _a2 * _y2
		_y2 = _y1
		_y1 = y
		return y
