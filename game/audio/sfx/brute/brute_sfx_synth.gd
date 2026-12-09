extends RefCounted
## Deterministic synth for the Brute's heavy-anchor sounds (#413, `kb/references/enemy-audio-cues.md`).
## Built once at first use and cached (like `BruteWhine`, no asset files). Mono 22.05 kHz so
## `AudioStreamPlayer3D` can place them. `LOOPS` cues are built to repeat seamlessly and come back
## with `LOOP_FORWARD` already set.

const SAMPLE_RATE := 22050

const CUES: Array[StringName] = [&"presence", &"fire", &"winddown", &"shatter"]
const LOOPS: Array[StringName] = [&"presence", &"fire"]

static var _cache: Dictionary = {}


## The cached stream for `cue` (`presence`, `fire`, `winddown`, `shatter`).
static func get_stream(cue: StringName) -> AudioStreamWAV:
	if not _cache.has(cue):
		var wav: AudioStreamWAV = build(cue)
		if wav != null and cue in LOOPS:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = wav.data.size() / 2
		_cache[cue] = wav
	return _cache[cue]

## Gatling tick rate the fire loop is locked to (matches `brute_gatling_tick_s` = 0.07 s).
const FIRE_RATE_HZ := 14.0
const PRESENCE_LENGTH_S := 2.0
const FIRE_LENGTH_S := 1.0
const LOOP_BLEND_S := 0.06


static func build(cue: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("brute_%s" % cue)
	match cue:
		&"presence":
			return _presence(rng)
		&"fire":
			return _fire_loop(rng)
		&"winddown":
			return _winddown(rng)
		&"shatter":
			return _shatter(rng)
	return null


## Diesel idle (a lumpy ~11 Hz chug on a 38 Hz drone), a pump-hiss breath twice per loop and a few
## loose drum-rattle ticks. Energy sits at 38-160 Hz, far below the Claw (~200 Hz crossings) and the
## Pouncer's hiss, so it reads as "something heavy" and carries a long way.
static func _presence(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = int(PRESENCE_LENGTH_S * SAMPLE_RATE)
	var blend: int = int(LOOP_BLEND_S * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n + blend)
	var pulses: int = 22 # 11 Hz over 2 s
	var amps: Array[float] = []
	for p: int in pulses:
		amps.append(rng.randf_range(0.65, 1.0) * (1.0 if p % 2 == 0 else 0.8))
	var hiss := _Resonator.new(6200.0, 0.96)
	var hiss_low := _Resonator.new(1500.0, 0.97)
	var ticks: Array[Vector2] = [] # time (s), freq (Hz)
	for k: int in 9:
		ticks.append(Vector2(rng.randf_range(0.05, 1.95), rng.randf_range(650.0, 1900.0)))
	var tick_filters: Array[_Resonator] = []
	for tk: Vector2 in ticks:
		tick_filters.append(_Resonator.new(tk.y, 0.985))
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		# time wraps in the blend tail, so every periodic part stays seamless
		var tw: float = fposmod(t, PRESENCE_LENGTH_S)
		var s: float = sin(TAU * 38.0 * tw) * 0.42 + sin(TAU * 76.0 * tw) * 0.16
		var beat: float = tw * 11.0
		var p: int = int(beat) % pulses
		var ph: float = fposmod(beat, 1.0) / 11.0
		var thump: float = (sin(TAU * lerpf(70.0, 44.0, minf(ph / 0.05, 1.0)) * ph)
			+ 0.5 * sin(TAU * 140.0 * ph)) * exp(-ph / 0.035) * amps[p % amps.size()]
		s += thump * 0.9
		var noise: float = rng.randf_range(-1.0, 1.0)
		var breath: float = pow(maxf(0.0, sin(TAU * 2.0 * tw / PRESENCE_LENGTH_S - 0.9)), 3.0)
		s += (hiss.step(noise) * 4.0 + hiss_low.step(noise) * 2.0) * breath * 0.12
		for k: int in ticks.size():
			var dt: float = fposmod(tw - ticks[k].x, PRESENCE_LENGTH_S)
			if dt < 0.12:
				s += tick_filters[k].step(noise * exp(-dt / 0.012)) * 1.6
		out[i] = tanh(s * 1.15)
	return _finish(_loop_from(out, n, blend), 0.85, false)


## Rotary-cannon roar: 14 hard shots per second, each a low thump + bright crack, with a barrel
## spin buzz and a growling body so it keeps its weight between shots.
static func _fire_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = int(FIRE_LENGTH_S * SAMPLE_RATE)
	var blend: int = int(LOOP_BLEND_S * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n + blend)
	var shots: int = int(FIRE_RATE_HZ * FIRE_LENGTH_S)
	var amps: Array[float] = []
	for k: int in shots:
		amps.append(rng.randf_range(0.8, 1.0))
	var crack := _Resonator.new(1900.0, 0.95)
	var body := _Resonator.new(420.0, 0.985)
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var tw: float = fposmod(t, FIRE_LENGTH_S)
		var beat: float = tw * FIRE_RATE_HZ
		var k: int = int(beat) % shots
		var ph: float = fposmod(beat, 1.0) / FIRE_RATE_HZ
		var noise: float = rng.randf_range(-1.0, 1.0)
		var shot: float = sin(TAU * lerpf(150.0, 60.0, minf(ph / 0.04, 1.0)) * ph) * exp(-ph / 0.03) * 1.2
		shot += crack.step(noise) * 6.0 * exp(-ph / 0.012)
		shot += body.step(noise) * 3.0 * exp(-ph / 0.04)
		var spin: float = sin(TAU * 56.0 * tw) * 0.18 + sin(TAU * 112.0 * tw) * 0.10
		var growl: float = sin(TAU * 28.0 * tw) * 0.25
		out[i] = tanh((shot * amps[k] + spin + growl) * 1.3)
	return _finish(_loop_from(out, n, blend), 0.92, false)


## Fire dies: the shot rate falls from 14 Hz to a stutter, the barrels spin down with a falling
## whine, then a last clank and a sigh of hydraulic air.
static func _winddown(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = 1.3
	var out := _buffer(dur)
	var crack := _Resonator.new(1700.0, 0.95)
	var body := _Resonator.new(380.0, 0.985)
	var air := _Resonator.new(4800.0, 0.96)
	var next_shot: float = 0.0
	var shot_t: float = 99.0
	var whine: float = 0.0
	var spin: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var x: float = t / dur
		var rate: float = lerpf(FIRE_RATE_HZ, 2.0, pow(x, 0.6))
		if t >= next_shot and x < 0.85:
			next_shot = t + 1.0 / rate
			shot_t = 0.0
		var noise: float = rng.randf_range(-1.0, 1.0)
		var fade: float = pow(1.0 - x, 0.8)
		var s: float = 0.0
		if shot_t < 0.2:
			s += (sin(TAU * lerpf(140.0, 55.0, minf(shot_t / 0.04, 1.0)) * shot_t) * exp(-shot_t / 0.03) * 1.1
				+ crack.step(noise) * 5.0 * exp(-shot_t / 0.012)
				+ body.step(noise) * 2.5 * exp(-shot_t / 0.04)) * fade
		shot_t += 1.0 / SAMPLE_RATE
		var spin_f: float = lerpf(900.0, 70.0, pow(x, 0.7))
		whine += TAU * spin_f / SAMPLE_RATE
		spin += TAU * lerpf(56.0, 8.0, x) / SAMPLE_RATE
		s += (sin(whine) * 0.22 + sin(whine * 2.0) * 0.08) * (1.0 - x) * minf(x * 20.0, 1.0)
		s += sin(spin) * 0.18 * (1.0 - x)
		s += _clank(t - 0.78, 540.0) * 0.5 + _clank(t - 0.90, 410.0) * 0.3
		if t > 0.8:
			s += air.step(noise) * 3.0 * exp(-(t - 0.8) / 0.3)
		out[i] = tanh(s * 1.2)
	return _finish(out, 0.93, true)


## The feed drum bursts: sharp crack, a deep boom, a shower of metal shards falling in pitch and
## density, a hiss of escaping fluid and last pieces rolling on the deck.
static func _shatter(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur: float = 1.8
	var out := _buffer(dur)
	var crack := _Resonator.new(3100.0, 0.93)
	var crunch := _Resonator.new(900.0, 0.97)
	var spray := _Resonator.new(3300.0, 0.95)
	var shards: Array[Vector3] = [] # start (s), freq (Hz), gain
	for k: int in 46:
		var st: float = pow(rng.randf(), 1.8) * 1.15
		shards.append(Vector3(st, rng.randf_range(1100.0, 7200.0) * (1.0 - 0.35 * st), rng.randf_range(0.3, 1.0)))
	shards.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var shard_filters: Array[_Resonator] = []
	for sh: Vector3 in shards:
		shard_filters.append(_Resonator.new(sh.y, 0.992))
	var boom_phase: float = 0.0
	var first: int = 0 # shards are sorted by start: only the sounding window is visited
	var last: int = 0
	for i: int in out.size():
		var t: float = float(i) / SAMPLE_RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		var s: float = crack.step(noise) * 9.0 * exp(-t / 0.014) + noise * exp(-t / 0.006) * 0.9
		s += crunch.step(noise) * 4.0 * exp(-t / 0.09)
		boom_phase += TAU * lerpf(95.0, 34.0, minf(t / 0.35, 1.0)) / SAMPLE_RATE
		s += sin(boom_phase) * exp(-t / 0.22) * 1.5 * minf(t / 0.002, 1.0)
		while last < shards.size() and shards[last].x <= t:
			last += 1
		while first < last and t - shards[first].x >= 0.35:
			first += 1
		for k: int in range(first, last):
			var dt: float = t - shards[k].x
			if dt >= 0.0 and dt < 0.35:
				s += shard_filters[k].step(noise * exp(-dt / 0.02)) * 7.0 * shards[k].z
		s += spray.step(noise) * 2.0 * clampf(t / 0.05, 0.0, 1.0) * exp(-t / 0.28)
		s += _clank(t - 1.12, 760.0) * 0.45 + _clank(t - 1.31, 1130.0) * 0.30 + _clank(t - 1.46, 620.0) * 0.22
		out[i] = tanh(s * 0.9)
	return _finish(out, 0.94, true)


static func _clank(t: float, freq: float) -> float:
	if t < 0.0:
		return 0.0
	return (sin(TAU * freq * t) + 0.6 * sin(TAU * freq * 2.37 * t) + 0.35 * sin(TAU * freq * 3.91 * t)) \
		* exp(-t / 0.05) * minf(t / 0.0008, 1.0)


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
