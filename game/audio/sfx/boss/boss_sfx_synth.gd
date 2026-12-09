extends RefCounted
## Deterministic synth for the D-004 final boss's sound set (#559). Built once at first use and
## cached (no asset files, like `BruteSfxSynth`). Mono 22.05 kHz so `AudioStreamPlayer3D` can place
## them. Every cue is one-shot; none loop.
##
## The one rule that matters: **the parry-chime family is only for parryable tells**. `jab_chime`,
## `plasma_chime` and `lash_chime` are all built from the same bright G6 / D7 / G7 bell triad as the
## player's parry chime (`CombatSfxSynth.build_parry_chime`), so "that sound means press RMB" is one
## lesson. No other cue has energy on those pitches, which `chime_ratio()` measures for the test.

const SAMPLE_RATE := 22050

## Tell cue -> kind of attack. Parryable tells are the ones with a chime.
const CHIME_FAMILY: Array[StringName] = [&"jab_chime", &"plasma_chime", &"lash_chime"]
const CUES: Array[StringName] = [
	&"slam_windup", &"slam_impact", &"sweep_horn", &"jab_chime", &"arm_tear", &"petals_drop",
	&"geyser_crack", &"plasma_chime", &"flame_roar", &"cable_groan", &"lash_chime", &"lash_crack",
	&"cable_cut", &"iris_open", &"core_crash", &"phase_horn", &"end_silence",
]
## The triad every chime is made of (Hz): G6, D7, G7 (the player's parry chime).
const CHIME_PARTIALS: Array[float] = [1568.0, 2349.3, 3136.0]
const CHIME_BAND_HZ := 25.0 ## `chime_ratio` counts the energy this close to each partial

static var _cache: Dictionary = {}


## The cached stream for `cue` (any of `CUES`).
static func get_stream(cue: StringName) -> AudioStreamWAV:
	if not _cache.has(cue):
		_cache[cue] = build(cue)
	return _cache[cue]


static func build(cue: StringName) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("boss_%s" % cue)
	match cue:
		&"slam_windup":
			return _slam_windup(rng)
		&"slam_impact":
			return _slam_impact(rng)
		&"sweep_horn":
			return _sweep_horn(rng)
		&"jab_chime":
			return _jab_chime(rng)
		&"arm_tear":
			return _arm_tear(rng)
		&"petals_drop":
			return _petals_drop(rng)
		&"geyser_crack":
			return _geyser_crack(rng)
		&"plasma_chime":
			return _plasma_chime(rng)
		&"flame_roar":
			return _flame_roar(rng)
		&"cable_groan":
			return _cable_groan(rng)
		&"lash_chime":
			return _lash_chime(rng)
		&"lash_crack":
			return _lash_crack(rng)
		&"cable_cut":
			return _cable_cut(rng)
		&"iris_open":
			return _iris_open(rng)
		&"core_crash":
			return _core_crash(rng)
		&"phase_horn":
			return _phase_horn(rng)
		&"end_silence":
			return _end_silence(rng)
	return null


## Fraction of the cue's energy sitting on the chime triad (0..1). Chimes score high, everything
## else near zero: the test's proof that non-parryable tells never use the family.
static func chime_ratio(wav: AudioStreamWAV) -> float:
	var n: int = wav.data.size() / 2
	if n == 0:
		return 0.0
	var total: float = 0.0
	var xs := PackedFloat32Array()
	xs.resize(n)
	for i: int in n:
		var v: float = float(wav.data.decode_s16(i * 2)) / 32767.0
		xs[i] = v
		total += v * v
	total /= float(n)
	if total < 0.000001:
		return 0.0
	var tonal: float = 0.0
	# a decaying bell is not a single DFT bin: sum the orthogonal DFT bins within CHIME_BAND_HZ of
	# each partial (Parseval: mean square = 2/n^2 * sum |X_k|^2 over the positive bins)
	var df: float = float(wav.mix_rate) / float(n)
	for f: float in CHIME_PARTIALS:
		var k0: int = maxi(int(floor((f - CHIME_BAND_HZ) / df)), 1)
		var k1: int = int(ceil((f + CHIME_BAND_HZ) / df))
		for k: int in range(k0, k1 + 1):
			var w: float = TAU * float(k) / float(n)
			var coeff: float = 2.0 * cos(w)
			var s1: float = 0.0
			var s2: float = 0.0
			for i: int in n:
				var s0: float = xs[i] + coeff * s1 - s2
				s2 = s1
				s1 = s0
			var power: float = s1 * s1 + s2 * s2 - coeff * s1 * s2
			tonal += 2.0 * power / (float(n) * float(n))
	return clampf(tonal / total, 0.0, 1.0)


# ---------------------------------------------------------------- the cues

## 1.2 s, the tell of the slam: hydraulics straining up, pitch and grind rising to the top of the
## stroke, so the ear knows the impact is coming (matches `boss_slam_tell_s`).
static func _slam_windup(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(1.25)
	var out := _buf(n)
	var phase: float = 0.0
	var phase2: float = 0.0
	var lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var u: float = t / 1.25
		var f: float = lerpf(34.0, 78.0, u * u)
		phase += TAU * f / SAMPLE_RATE
		phase2 += TAU * f * 1.51 / SAMPLE_RATE
		var saw: float = fposmod(phase / TAU, 1.0) * 2.0 - 1.0
		lp += (saw - lp) * 0.10
		var strain: float = _noise(rng) * (0.25 + 0.75 * u) * (0.6 + 0.4 * sin(TAU * 17.0 * t))
		var s: float = lp * 0.9 + sin(phase2) * 0.25 + strain * 0.35
		out[i] = s * minf(t / 0.06, 1.0) * (0.45 + 0.55 * u)
	return _finish(out, 0.9, 0.04)


## 1.7 s, the fist hits the floor: sub drop, crack, rubble.
static func _slam_impact(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(1.7)
	var out := _buf(n)
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		phase += TAU * (24.0 + 62.0 * exp(-t / 0.09)) / SAMPLE_RATE
		var boom: float = sin(phase) * exp(-t / 0.45)
		var nz: float = _noise(rng)
		lp += (nz - lp) * 0.22
		var crack: float = (nz - lp) * exp(-t / 0.018) * 0.8
		var rubble: float = lp * exp(-t / 0.25) * 0.55
		var debris: float = 0.0
		if t > 0.12 and rng.randf() < 0.0035 * exp(-t / 0.5):
			debris = rng.randf_range(-1.0, 1.0)
		out[i] = tanh((boom * 1.5 + crack + rubble + debris * 0.7) * 1.2) * minf(t / 0.002, 1.0)
	return _finish(out, 0.95, 0.06)


## 1.1 s, the sweep's tell: one low horn blast that bends down, with a saw-tooth edge.
static func _sweep_horn(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(1.1)
	var out := _buf(n)
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var f: float = 58.0 * (1.0 + 0.07 * exp(-t / 0.2)) - 6.0 * t
		phase += TAU * f / SAMPLE_RATE
		var s: float = 0.0
		for h: int in range(1, 9):
			s += sin(phase * h + 0.3 * h) / (h * 0.9)
		lp += (s - lp) * 0.18
		var breath: float = _noise(rng) * 0.05
		var env: float = minf(t / 0.12, 1.0) * exp(-maxf(t - 0.55, 0.0) / 0.28)
		out[i] = (lp + breath) * env
	return _finish(out, 0.92, 0.05)


## 0.55 s, the knuckle jab's parry chime: two quick pings of the family triad.
static func _jab_chime(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(0.55)
	var out := _buf(n)
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var s: float = _triad(t, 0.0, 0.10) * 0.85
		s += _triad(t, 0.17, 0.12) * 1.0
		out[i] = s
	return _finish(out, 0.9, 0.03)


## 1.5 s, an arm tears out of its socket: a long metal shriek dropping in pitch, the rip, and the
## slag gush after it.
static func _arm_tear(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(1.6)
	var out := _buf(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var gush: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var f: float = 230.0 + 520.0 * exp(-t / 0.55)
		phase += TAU * (f + 14.0 * sin(TAU * 23.0 * t)) / SAMPLE_RATE
		var shriek: float = sin(phase) + 0.5 * sin(phase * 2.01) + 0.3 * sin(phase * 3.02)
		shriek *= exp(-t / 0.7) * minf(t / 0.02, 1.0) * 0.55
		var nz: float = _noise(rng)
		lp += (nz - lp) * 0.3
		var rip: float = nz * exp(-t / 0.12) * 0.7
		gush += (nz - gush) * 0.05
		var slag: float = gush * 2.2 * minf(t / 0.2, 1.0) * exp(-maxf(t - 0.35, 0.0) / 0.55)
		var thud: float = sin(TAU * 42.0 * t) * exp(-t / 0.25) * 0.6
		out[i] = tanh((shriek + rip + slag + thud) * 1.1)
	return _finish(out, 0.9, 0.06)


## 1.6 s, four armour plates hit the floor one after another: dull inharmonic clangs.
static func _petals_drop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(1.7)
	var out := _buf(n)
	var starts: Array[float] = [0.0, 0.26, 0.47, 0.71]
	var bases: Array[float] = [186.0, 214.0, 171.0, 203.0]
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var s: float = 0.0
		for k: int in starts.size():
			var lt: float = t - starts[k]
			if lt < 0.0:
				continue
			var b: float = bases[k]
			var ring: float = (sin(TAU * b * lt) * 0.6 + sin(TAU * b * 2.76 * lt) * 0.4
				+ sin(TAU * b * 5.40 * lt) * 0.22 + sin(TAU * b * 8.93 * lt) * 0.1) * exp(-lt / 0.22)
			var thump: float = sin(TAU * 52.0 * lt) * exp(-lt / 0.1) * 0.9
			var tick: float = _noise(rng) * exp(-lt / 0.006) * 0.6
			s += (ring * 0.75 + thump + tick) * (0.8 + 0.07 * k)
		out[i] = tanh(s * 0.9)
	return _finish(out, 0.9, 0.05)


## 1.1 s, the floor cracks before a slag geyser: a sharp split, then the boil rising.
static func _geyser_crack(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(1.2)
	var out := _buf(n)
	var lp: float = 0.0
	var lp2: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var nz: float = _noise(rng)
		lp += (nz - lp) * 0.5
		var crack: float = (nz - lp) * exp(-t / 0.03) * 1.0
		lp2 += (nz - lp2) * 0.07
		var boil: float = lp2 * 2.0 * (0.25 + 0.75 * minf(t / 0.7, 1.0)) * exp(-maxf(t - 0.7, 0.0) / 0.2)
		var bubbles: float = sin(TAU * (90.0 + 40.0 * sin(TAU * 9.0 * t)) * t) * 0.3 * minf(t / 0.5, 1.0)
		var snap: float = sin(TAU * 70.0 * t) * exp(-t / 0.07) * 0.7
		out[i] = tanh(crack + boil + bubbles * boil + snap)
	return _finish(out, 0.9, 0.05)


## 0.95 s, the plasma bolt's parry chime: the same triad climbing step by step (the rising
## chime of the tell), each step brighter than the last.
static func _plasma_chime(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(1.0)
	var out := _buf(n)
	var steps: Array[float] = [0.0, 0.14, 0.28]
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var s: float = 0.0
		# G6, D7, G7 one after another (the climb), then all three bloom together
		for k: int in steps.size():
			s += _note(t, steps[k], 0.10, CHIME_PARTIALS[k]) * (0.6 + 0.2 * k)
		s += _triad(t, 0.42, 0.28) * 1.1
		out[i] = s
	return _finish(out, 0.9, 0.04)


## 2.3 s, the furnace breath: the iris snaps wide and the core roars, a swelling filtered noise with
## a sub-bass growl and a flutter.
static func _flame_roar(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(2.3)
	var out := _buf(n)
	var lp: float = 0.0
	var lp2: float = 0.0
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var nz: float = _noise(rng)
		lp += (nz - lp) * lerpf(0.10, 0.30, minf(t / 0.6, 1.0))
		lp2 += (lp - lp2) * 0.5
		var flutter: float = 0.75 + 0.25 * sin(TAU * 13.0 * t + 4.0 * lp2)
		phase += TAU * (46.0 + 8.0 * sin(TAU * 5.0 * t)) / SAMPLE_RATE
		var growl: float = (sin(phase) + 0.5 * sin(phase * 2.0)) * 0.55
		var env: float = minf(t / 0.12, 1.0) * exp(-maxf(t - 1.5, 0.0) / 0.35)
		var snap: float = nz * exp(-t / 0.03) * 0.6
		out[i] = tanh((lp * 2.6 * flutter + growl + snap) * env * 1.2)
	return _finish(out, 0.92, 0.1)


## 1.6 s, a cable under strain: a stressed steel tone creeping up, stick-slip creaks over it.
static func _cable_groan(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(1.6)
	var out := _buf(n)
	var phase: float = 0.0
	var phase2: float = 0.0
	var creak_lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var u: float = t / 1.6
		var f: float = lerpf(96.0, 138.0, u) + 5.0 * sin(TAU * 6.1 * t)
		phase += TAU * f / SAMPLE_RATE
		phase2 += TAU * (f * 1.505 + 2.5) / SAMPLE_RATE
		var tone: float = sin(phase) * 0.6 + sin(phase2) * 0.4 + sin(phase * 3.01) * 0.18
		# stick-slip: a sawtooth gate at a slowly accelerating rate
		var gate: float = fposmod(t * (7.0 + 9.0 * u), 1.0)
		var slip: float = pow(1.0 - gate, 3.0)
		var nz: float = _noise(rng)
		creak_lp += (nz - creak_lp) * 0.35
		var creak: float = creak_lp * slip * 0.5
		var env: float = minf(t / 0.2, 1.0) * (1.0 - 0.3 * u) * exp(-maxf(t - 1.2, 0.0) / 0.2)
		out[i] = (tone * (0.55 + 0.45 * slip) + creak) * env
	return _finish(out, 0.88, 0.08)


## 0.5 s, the cable lash's parry chime: a quick triplet of the family triad (a chime, then a rush
## of repeats), so it reads fast and urgent against the jab's twin ping.
static func _lash_chime(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(0.5)
	var out := _buf(n)
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var s: float = _triad(t, 0.0, 0.07) * 0.8
		s += _triad(t, 0.08, 0.07) * 0.9
		s += _triad(t, 0.16, 0.14) * 1.0
		out[i] = s
	return _finish(out, 0.9, 0.03)


## 0.55 s, the whip-crack as the lash lands: a sharp broadband snap, sonic tail, floor thump.
static func _lash_crack(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(0.6)
	var out := _buf(n)
	var lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var nz: float = _noise(rng)
		lp += (nz - lp) * 0.4
		var hp: float = nz - lp
		var crack: float = hp * exp(-t / 0.012) * 1.2
		var tail: float = hp * exp(-t / 0.12) * 0.25 * (0.5 + 0.5 * sin(TAU * 90.0 * t))
		var thump: float = sin(TAU * 62.0 * t) * exp(-t / 0.07) * 0.6
		out[i] = tanh((crack + tail + thump) * 1.1) * minf(t / 0.0008, 1.0)
	return _finish(out, 0.95, 0.04)


## 1.1 s, a cable is cut: a steel snap, the loose end's descending twang, then a heavy drop.
static func _cable_cut(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(1.2)
	var out := _buf(n)
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var nz: float = _noise(rng)
		lp += (nz - lp) * 0.3
		var snap: float = (nz - lp) * exp(-t / 0.008) * 1.2
		phase += TAU * (250.0 - 150.0 * (1.0 - exp(-t / 0.3))) / SAMPLE_RATE
		var twang: float = (sin(phase) + 0.45 * sin(phase * 2.31) + 0.2 * sin(phase * 4.07)) * exp(-t / 0.28) * 0.6
		var lt: float = t - 0.2
		var drop: float = 0.0
		if lt > 0.0:
			drop = (sin(TAU * 38.0 * lt) * 0.9 + lp * 0.4) * exp(-lt / 0.2)
		out[i] = tanh(snap + twang + drop)
	return _finish(out, 0.92, 0.06)


## 2.0 s, the iris roar: the core's eye opens, a shutter grind then a huge rising roar settling
## into a held, trembling growl.
static func _iris_open(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(2.1)
	var out := _buf(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var lp2: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var nz: float = _noise(rng)
		# shutter: ratcheting metal blades, 0..0.7 s
		var blade: float = fposmod(t * 22.0, 1.0)
		lp += (nz - lp) * 0.4
		var shutter: float = (nz - lp) * pow(1.0 - blade, 4.0) * 0.6 * (1.0 if t < 0.7 else exp(-(t - 0.7) / 0.1))
		# the roar proper
		var u: float = clampf((t - 0.25) / 0.6, 0.0, 1.0)
		phase += TAU * lerpf(48.0, 74.0, u) * (1.0 + 0.04 * sin(TAU * 8.0 * t)) / SAMPLE_RATE
		var growl: float = (sin(phase) + 0.6 * sin(phase * 2.0) + 0.35 * sin(phase * 3.0)) * u
		lp2 += (nz - lp2) * 0.12
		var rasp: float = lp2 * 1.8 * u * (0.7 + 0.3 * sin(TAU * 31.0 * t))
		var env: float = exp(-maxf(t - 1.3, 0.0) / 0.35)
		out[i] = tanh((shutter + (growl * 0.7 + rasp) * env) * 1.2)
	return _finish(out, 0.95, 0.1)


## 2.8 s, the core crashes onto the plinth: the biggest sound in the game. A sub drop that
## shakes, a wall of crushed metal, and long collapsing debris.
static func _core_crash(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(2.9)
	var out := _buf(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var lp2: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var nz: float = _noise(rng)
		phase += TAU * (18.0 + 44.0 * exp(-t / 0.18)) / SAMPLE_RATE
		var boom: float = sin(phase) * exp(-t / 0.9) * 1.4
		lp += (nz - lp) * 0.2
		var crush: float = lp * exp(-t / 0.5) * 1.3
		lp2 += (nz - lp2) * 0.6
		var crack: float = (nz - lp2) * exp(-t / 0.02) * 0.9
		var debris: float = 0.0
		if t > 0.1 and rng.randf() < 0.01 * exp(-t / 0.9):
			debris = rng.randf_range(-1.0, 1.0)
		var ring: float = (sin(TAU * 163.0 * t) + 0.5 * sin(TAU * 451.0 * t)) * exp(-t / 0.8) * 0.18
		out[i] = tanh((boom + crush + crack + debris * 0.8 + ring) * 1.1) * minf(t / 0.001, 1.0)
	return _finish(out, 0.95, 0.15)


## 2.6 s, the phase change: a colossal two-note horn (low fifth), swelling in, brass-bright, the
## alarm that something new is awake.
static func _phase_horn(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(2.7)
	var out := _buf(n)
	var p1: float = 0.0
	var p2: float = 0.0
	var lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var vib: float = 1.0 + 0.006 * sin(TAU * 5.2 * t)
		p1 += TAU * 73.4 * vib / SAMPLE_RATE # D2
		p2 += TAU * 110.0 * vib / SAMPLE_RATE # A2, a fifth over
		var s: float = 0.0
		for h: int in range(1, 11):
			s += (sin(p1 * h) + sin(p2 * h) * 0.8) / float(h)
		lp += (s - lp) * 0.22
		var env: float = minf(t / 0.35, 1.0) * exp(-maxf(t - 1.5, 0.0) / 0.45)
		var growl: float = 1.0 + 0.06 * sin(TAU * 24.0 * t)
		out[i] = lp * env * growl + _noise(rng) * 0.02 * env
	return _finish(out, 0.92, 0.12)


## 0.9 s, the end: a last low breath of the machine, falling away to nothing. The controller cuts
## every other boss voice when this plays; the silence is what follows it.
static func _end_silence(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n: int = _count(0.9)
	var out := _buf(n)
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		phase += TAU * (60.0 * exp(-t / 0.7) + 24.0) / SAMPLE_RATE
		out[i] = sin(phase) * exp(-t / 0.22) * minf(t / 0.02, 1.0)
	return _finish(out, 0.55, 0.3)


# ---------------------------------------------------------------- helpers

## One bell strike of the chime triad starting at `start_s` and ringing for ~`decay_s`.
## Pure partials only, so `chime_ratio` stays near 1.
static func _triad(t: float, start_s: float, decay_s: float) -> float:
	var lt: float = t - start_s
	if lt < 0.0:
		return 0.0
	var attack: float = minf(lt / 0.0015, 1.0)
	return (sin(TAU * 1568.0 * lt) * 0.50 * exp(-lt / decay_s)
		+ sin(TAU * 2349.3 * lt) * 0.40 * exp(-lt / (decay_s * 0.85))
		+ sin(TAU * 3136.0 * lt) * 0.28 * exp(-lt / (decay_s * 0.65))) * attack


## One bell note (a triad partial) with the chime's fast attack.
static func _note(t: float, start_s: float, decay_s: float, freq: float) -> float:
	var lt: float = t - start_s
	if lt < 0.0:
		return 0.0
	return sin(TAU * freq * lt) * exp(-lt / decay_s) * minf(lt / 0.0015, 1.0)


static func _count(seconds: float) -> int:
	return int(seconds * SAMPLE_RATE)


static func _buf(n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	return out


static func _noise(rng: RandomNumberGenerator) -> float:
	return rng.randf_range(-1.0, 1.0)


## Normalises to `peak`, fades the last `fade_s` and packs 16-bit mono PCM.
static func _finish(samples: PackedFloat32Array, peak: float, fade_s: float) -> AudioStreamWAV:
	var n: int = samples.size()
	var fade: int = mini(int(fade_s * SAMPLE_RATE), n)
	for i: int in fade:
		var k: float = float(i) / float(maxi(fade - 1, 1))
		samples[n - fade + i] *= 0.5 * (1.0 + cos(PI * k))
	var top: float = 0.00001
	for i: int in n:
		top = maxf(top, absf(samples[i]))
	var gain: float = peak / top
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in n:
		pcm.encode_s16(i * 2, clampi(int(round(samples[i] * gain * 32767.0)), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav
