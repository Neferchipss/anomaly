extends RefCounted
## Per-level beds for `TraversalAmbience` (#487): the junkyard (Level 2) and the dead street
## (Level 3). Same recipe as Level 1's `ambience_synth.gd` (deterministic, 22.05 kHz 16-bit
## mono, built at runtime and cached), reusing its buffer helpers. Level 1's bed is `&"outskirts"`
## and lives in `ambience_synth.gd`. References: `kb/references/traversal-ambience.md`.

const Base := preload("res://audio/ambience/ambience_synth.gd")
const RATE: int = 22050

const BED_OUTSKIRTS := &"outskirts"
const BED_JUNKYARD := &"junkyard"
const BED_DEAD_STREET := &"dead_street"
const WIND_LOOP_S: float = 16.0
const WIND_SEAM_S: float = 1.5

## One-shot kinds per bed, in play order. `groan` is always the far wreck, `far` the extra layer.
const KINDS: Dictionary = {
	&"outskirts": [&"knock", &"skitter", &"groan"],
	&"junkyard": [&"knock", &"skitter", &"far", &"groan"],
	&"dead_street": [&"knock", &"skitter", &"far", &"groan"],
}
## What each slot is in each bed (for the proof list and the demo).
const LABELS: Dictionary = {
	&"junkyard": {&"wind": "wind through scrap", &"knock": "cable creak", &"skitter": "distant crusher", &"far": "Kite far off", &"groan": "wreck groan"},
	&"dead_street": {&"wind": "street wind and tarps", &"knock": "tarp flap", &"skitter": "broken PA", &"far": "gunfire echo", &"groan": "wreck groan, nearer"},
}
## Seconds between plays (min, max) for the extra layer. Other kinds use `Tune.data.ambience_*`.
const FAR_INTERVAL_S := Vector2(18.0, 40.0)
## Trim (dB) added to the wreck groan; the dead street's wreck is closer.
const GROAN_TRIM_DB: Dictionary = {&"outskirts": 0.0, &"junkyard": -1.0, &"dead_street": 4.0}
## Trim (dB) added to the wind bed.
const WIND_TRIM_DB: Dictionary = {&"outskirts": 0.0, &"junkyard": 0.0, &"dead_street": -1.5}

static var _cache: Dictionary = {} # "bed/kind" -> Array[AudioStreamWAV]


static func kinds(bed: StringName) -> Array:
	return KINDS.get(bed, KINDS[BED_OUTSKIRTS])


## `kind`: `&"wind"` or one of `kinds(bed)`. Level 1's bed comes from `ambience_synth.gd`.
static func streams(bed: StringName, kind: StringName) -> Array:
	if bed == BED_OUTSKIRTS or not KINDS.has(bed):
		return Base.streams(kind)
	var key := "%s/%s" % [bed, kind]
	if not _cache.has(key):
		var out: Array = []
		if bed == BED_JUNKYARD:
			match kind:
				&"wind":
					out.append(Base._to_wav(_junk_wind(), 0.7, true))
				&"knock":
					for i: int in range(3):
						out.append(Base._to_wav(_cable_creak(i), 0.6, false))
				&"skitter":
					for i: int in range(2):
						out.append(Base._to_wav(_crusher(i), 0.8, false))
				&"far":
					for i: int in range(2):
						out.append(Base._to_wav(_kite_cry(i), 0.5, false))
				&"groan":
					for i: int in range(2):
						out.append(Base._to_wav(Base._groan(i), 0.8, false))
		else:
			match kind:
				&"wind":
					out.append(Base._to_wav(_street_wind(), 0.7, true))
				&"knock":
					for i: int in range(3):
						out.append(Base._to_wav(_tarp_flap(i), 0.65, false))
				&"skitter":
					for i: int in range(2):
						out.append(Base._to_wav(_broken_pa(i), 0.6, false))
				&"far":
					for i: int in range(3):
						out.append(Base._to_wav(_gunfire_echo(i), 0.6, false))
				&"groan":
					for i: int in range(2):
						out.append(Base._to_wav(_near_groan(i), 0.85, false))
		_cache[key] = out
	return _cache[key]


## Every layer of a bed: [{kind, label, variant, stream}]. Used by the proof list.
static func layer_list(bed: StringName) -> Array:
	var rows: Array = []
	var labels: Dictionary = LABELS.get(bed, {})
	var all: Array = [&"wind"]
	all.append_array(kinds(bed))
	for kind: StringName in all:
		var variants: Array = streams(bed, kind)
		for i: int in range(variants.size()):
			rows.append({"kind": kind, "label": labels.get(kind, String(kind)), "variant": i, "stream": variants[i]})
	return rows


static func _seamless(raw: PackedFloat32Array, loop_n: int, seam_n: int) -> PackedFloat32Array:
	var out := raw.slice(0, loop_n)
	for i: int in range(seam_n):
		var t: float = float(i) / float(seam_n)
		out[i] = raw[i] * sin(t * PI * 0.5) + raw[loop_n + i] * cos(t * PI * 0.5)
	return out


## Thin whistling wind over scrap: a narrow, high resonant whistle that rises with the gusts,
## a second ringing sheet-metal resonance, little rumble.
static func _junk_wind() -> PackedFloat32Array:
	var rng := Base._rng(4870)
	var loop_n: int = int(WIND_LOOP_S * RATE)
	var seam_n: int = int(WIND_SEAM_S * RATE)
	var raw := PackedFloat32Array()
	raw.resize(loop_n + seam_n)
	var rumble: float = 0.0
	var lo_a: float = 0.0
	var bd_a: float = 0.0
	var lo_b: float = 0.0
	var bd_b: float = 0.0
	for i: int in range(raw.size()):
		var phase: float = TAU * float(i) / float(loop_n)
		var gust: float = 0.55 + 0.3 * sin(phase * 3.0) + 0.15 * sin(phase * 7.0 + 0.9)
		var white: float = rng.randf_range(-1.0, 1.0)
		rumble += (white - rumble) * 0.012
		var f_a: float = 2.0 * sin(PI * (900.0 + 700.0 * gust * gust) / RATE)
		lo_a += f_a * bd_a
		bd_a += f_a * (white - lo_a - 0.06 * bd_a)
		var f_b: float = 2.0 * sin(PI * (2300.0 + 500.0 * sin(phase * 5.0)) / RATE)
		lo_b += f_b * bd_b
		bd_b += f_b * (white - lo_b - 0.03 * bd_b)
		raw[i] = rumble * 0.9 + bd_a * 0.2 * gust * gust + bd_b * 0.05 * gust
	return _seamless(raw, loop_n, seam_n)


## Lower, duller street wind with a slow rustle and a faint mains hum from dead wiring.
static func _street_wind() -> PackedFloat32Array:
	var rng := Base._rng(4880)
	var loop_n: int = int(WIND_LOOP_S * RATE)
	var seam_n: int = int(WIND_SEAM_S * RATE)
	var raw := PackedFloat32Array()
	raw.resize(loop_n + seam_n)
	var rumble: float = 0.0
	var mid: float = 0.0
	var lo: float = 0.0
	var bd: float = 0.0
	for i: int in range(raw.size()):
		var phase: float = TAU * float(i) / float(loop_n)
		var gust: float = 0.55 + 0.3 * sin(phase * 2.0 + 2.0) + 0.15 * sin(phase * 4.0)
		var white: float = rng.randf_range(-1.0, 1.0)
		rumble += (white - rumble) * 0.02
		mid += (white - mid) * 0.12
		var f: float = 2.0 * sin(PI * (180.0 + 200.0 * gust) / RATE)
		lo += f * bd
		bd += f * (mid - lo - 0.5 * bd)
		var rustle: float = (white - mid) * gust * (0.5 + 0.5 * sin(phase * 31.0) * sin(phase * 13.0))
		# 100 Hz is a whole number of cycles in 16 s, so the hum loops cleanly.
		var hum: float = sin(TAU * 100.0 * float(i) / RATE) * 0.03 * (0.5 + 0.5 * sin(phase * 3.0))
		raw[i] = rumble * 1.5 + bd * 0.2 * gust + rustle * 0.06 + hum
	return _seamless(raw, loop_n, seam_n)


## A loaded cable or chain swinging: stick-slip squeal with a gliding pitch, plus a dull tick.
static func _cable_creak(variant: int) -> PackedFloat32Array:
	var rng := Base._rng(4890 + variant)
	var length_s: float = [1.6, 2.2, 1.2][variant]
	var out := Base._buffer(length_s + 0.2)
	var base: float = [620.0, 480.0, 780.0][variant]
	var phase: float = 0.0
	var slip: float = 0.0
	var jitter: float = 0.0
	for i: int in range(int(length_s * RATE)):
		var t: float = float(i) / RATE
		var u: float = t / length_s
		var env: float = sin(PI * u) * (0.6 + 0.4 * sin(TAU * 3.0 * u))
		jitter += (rng.randf_range(-1.0, 1.0) - jitter) * 0.01
		slip = fposmod(slip + (14.0 + 10.0 * u + jitter * 40.0) / RATE, 1.0)
		phase = fposmod(phase + base * (1.0 + 0.25 * sin(PI * u) + jitter * 0.3) / RATE, 1.0)
		var saw: float = (phase * 2.0 - 1.0) * (0.3 + 0.7 * pow(1.0 - slip, 2.0))
		out[i] = saw * maxf(env, 0.0)
	var lp: float = 0.0
	for i: int in range(out.size()):
		lp += (out[i] - lp) * 0.3
		out[i] = lp
	Base._add_mode(out, 0.0, base * 0.5, 0.2, 18.0)
	return out


## A scrap crusher far across the yard: slow heavy thumps with a dull ring, high end filtered off.
static func _crusher(variant: int) -> PackedFloat32Array:
	var rng := Base._rng(4900 + variant)
	var out := Base._buffer(3.2)
	var thumps: int = [3, 4][variant]
	var gap: float = [0.78, 0.62][variant]
	var level: float = 1.0
	for k: int in range(thumps):
		var at: float = 0.05 + gap * k * rng.randf_range(0.95, 1.05)
		Base._add_mode(out, at, 48.0 * rng.randf_range(0.95, 1.05), level, 7.0)
		Base._add_mode(out, at, 91.0, level * 0.5, 11.0)
		Base._add_mode(out, at + 0.04, 210.0, level * 0.12, 20.0)
		Base._add_noise(out, at, 0.05, level * 0.5, 0.08, rng)
		level *= 0.85
	var delay_n: int = int(0.5 * RATE)
	for i: int in range(delay_n, out.size()):
		out[i] += out[i - delay_n] * 0.3
	var lp: float = 0.0
	for i: int in range(out.size()):
		lp += (out[i] - lp) * 0.2
		out[i] = lp
	return out


## A Scrap Kite crying far off: a thin falling whistle with a flutter, band-limited and echoed.
static func _kite_cry(variant: int) -> PackedFloat32Array:
	var rng := Base._rng(4910 + variant)
	var voiced_s: float = [1.1, 1.5][variant]
	var out := Base._buffer(voiced_s + 1.0)
	var phase: float = 0.0
	var jitter: float = 0.0
	for i: int in range(int(voiced_s * RATE)):
		var t: float = float(i) / RATE
		var u: float = t / voiced_s
		jitter += (rng.randf_range(-1.0, 1.0) - jitter) * 0.02
		var freq: float = (1900.0 - 750.0 * u) * (1.0 + 0.025 * sin(TAU * 17.0 * t) + jitter * 0.04)
		phase = fposmod(phase + freq / RATE, 1.0)
		var env: float = pow(sin(PI * pow(u, 0.6)), 1.5)
		out[i] = (sin(TAU * phase) * 0.7 + sin(TAU * phase * 2.0) * 0.18) * env
	var delay_n: int = int(0.55 * RATE)
	for i: int in range(delay_n, out.size()):
		out[i] += out[i - delay_n] * 0.45
	var lp: float = 0.0
	for i: int in range(out.size()):
		lp += (out[i] - lp) * 0.35
		out[i] = lp
	return out


## Shanty tarp in a gust: ragged snaps of cloth, a few close together, dying away.
static func _tarp_flap(variant: int) -> PackedFloat32Array:
	var rng := Base._rng(4920 + variant)
	var out := Base._buffer(2.0)
	var at: float = 0.0
	var level: float = 1.0
	var snaps: int = [5, 7, 4][variant]
	for _k: int in range(snaps):
		Base._add_noise(out, at, rng.randf_range(0.04, 0.09), level, rng.randf_range(0.12, 0.3), rng)
		Base._add_mode(out, at, rng.randf_range(160.0, 260.0), level * 0.2, 30.0)
		at += rng.randf_range(0.08, 0.26)
		level *= rng.randf_range(0.65, 0.9)
	# Cloth rustle underneath.
	var lp: float = 0.0
	var rustle_n: int = mini(int((at + 0.3) * RATE), out.size())
	for i: int in range(rustle_n):
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.5
		out[i] += lp * 0.08 * (1.0 - float(i) / float(rustle_n))
	return out


## A dead PA speaker with a bit of power left: a 100 Hz buzz, a stuck tone, crackle and dropouts.
static func _broken_pa(variant: int) -> PackedFloat32Array:
	var rng := Base._rng(4930 + variant)
	var length_s: float = [2.0, 2.6][variant]
	var out := Base._buffer(length_s)
	var tone: float = [740.0, 560.0][variant]
	var gate: float = 1.0
	var gate_t: float = 0.0
	for i: int in range(out.size() - int(0.1 * RATE)):
		var t: float = float(i) / RATE
		gate_t -= 1.0 / RATE
		if gate_t <= 0.0:
			gate = 0.0 if rng.randf() < 0.35 else 1.0
			gate_t = rng.randf_range(0.04, 0.22)
		var env: float = sin(PI * t / length_s) * gate
		var buzz: float = sin(TAU * 100.0 * t) * 0.35 + sin(TAU * 200.0 * t) * 0.2
		var square: float = 1.0 if sin(TAU * tone * t) > 0.0 else -1.0
		var crackle: float = 1.0 if rng.randf() < 0.004 else 0.0
		out[i] = (buzz + square * 0.2) * env + crackle * rng.randf_range(-1.0, 1.0)
	# Horn-speaker band: roughly 300 Hz to 3 kHz.
	var hp: float = 0.0
	var lp: float = 0.0
	for i: int in range(out.size()):
		hp += (out[i] - hp) * 0.04
		lp += ((out[i] - hp) - lp) * 0.4
		out[i] = lp
	return out


## Gunfire across the dead blocks: a few flat cracks, each one followed by echoes off the walls.
static func _gunfire_echo(variant: int) -> PackedFloat32Array:
	var rng := Base._rng(4940 + variant)
	var out := Base._buffer(4.0)
	var shots: int = [3, 5, 2][variant]
	var at: float = 0.05
	for _k: int in range(shots):
		var level: float = rng.randf_range(0.7, 1.0)
		Base._add_noise(out, at, 0.035, level, 0.25, rng)
		Base._add_mode(out, at, rng.randf_range(110.0, 170.0), level * 0.4, 35.0)
		at += rng.randf_range(0.09, 0.4) if variant != 2 else 0.5
	for delay_s: float in [0.37, 0.71]:
		var delay_n: int = int(delay_s * RATE)
		var gain: float = 0.5 if delay_s < 0.5 else 0.28
		for i: int in range(out.size() - 1, delay_n - 1, -1):
			out[i] += out[i - delay_n] * gain
	var lp: float = 0.0
	for i: int in range(out.size()):
		lp += (out[i] - lp) * 0.3
		out[i] = lp
	return out


## The same hull as Level 1's groan but nearer: brighter, a louder creak, a shorter echo.
static func _near_groan(variant: int) -> PackedFloat32Array:
	var rng := Base._rng(4950 + variant)
	var voiced_s: float = [3.4, 4.2][variant]
	var out := Base._buffer(voiced_s + 0.8)
	var base: float = [66.0, 54.0][variant]
	var phase: float = 0.0
	var creak_phase: float = 0.0
	var lo_a: float = 0.0
	var bd_a: float = 0.0
	var jitter: float = 0.0
	for i: int in range(int(voiced_s * RATE)):
		var t: float = float(i) / RATE
		var u: float = t / voiced_s
		var env: float = pow(maxf(sin(PI * pow(u, 0.7)), 0.0), 1.3)
		jitter += (rng.randf_range(-1.0, 1.0) - jitter) * 0.005
		var freq: float = base * (1.2 - 0.36 * u + 0.06 * sin(TAU * 1.1 * t) + jitter * 0.7)
		phase = fposmod(phase + freq / RATE, 1.0)
		creak_phase = fposmod(creak_phase + (9.0 + 13.0 * u + jitter * 70.0) / RATE, 1.0)
		var source: float = (phase * 2.0 - 1.0) * (0.5 + 0.5 * pow(1.0 - creak_phase, 3.0))
		var f_a: float = 2.0 * sin(PI * (260.0 + 140.0 * u) / RATE)
		lo_a += f_a * bd_a
		bd_a += f_a * (source - lo_a - 0.1 * bd_a)
		out[i] = env * (source * 0.35 + bd_a * 0.3)
	var delay_n: int = int(0.25 * RATE)
	for i: int in range(delay_n, out.size()):
		out[i] += out[i - delay_n] * 0.22
	var lp: float = 0.0
	for i: int in range(out.size()):
		lp += (out[i] - lp) * 0.45
		out[i] = lp
	return out
