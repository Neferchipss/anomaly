class_name BossAudio
extends Node3D
## The D-004 final boss's voice (#559): every attack tell has a sound, so the fight is readable with
## your eyes closed. A child of the `BossController` (`res://enemies/boss/boss_heart.tscn`); it never
## changes the boss, it only listens:
## - the parts' signals (`boss` contract): `BossArm.attack_started(kind)` / `destroyed`,
##   `BossCable.cut`, `BossCore.attack_started(kind)` ...
## - the `boss_*` events on the `Events` bus: phase horn, core crash, end silence.
## Every sound is a recorded ElevenLabs take (#877), `res://audio/sfx/boss/sfx_boss_<cue>_NN.ogg`,
## played on the `SFX` bus: a random take, never the same twice in a row, pitch within +-3%.
## Nothing is synthesized in game. `LOOP_CUES` (the plasma orb in flight, the slag flood) loop.
##
## **Chime rule:** the parryable tells (knuckle jab, plasma bolt, cable lash) play the chime family
## (`jab_chime`, `plasma_chime`, `lash_chime`); no other tell ever does (`TELL_CUES`, `CHIME_CUES`).
##
## Signals the contract does not list yet are bound only when the part has them, so the node works
## on a half-built boss: `BossCore.attack_started(kind)`, `petals_dropped()`, `iris_opened()`;
## `BossCable.lashed()`, `taut_changed(on)`; `geyser_started(position)` on a part or on the `boss_stage`
## group's geysers; `BossArm.strike_started(kind)` / `attack_landed(kind, hit)`, the arm's knuckle
## `joint_damageable`, the Core's valve and iris health, `BossCore.bolt_fired(bolt)`,
## `BossPlasmaBolt.impacted(at)`, `SlagGeyser.column_started(at)` and the stage's `slag_changed(on)`
## and `refill_dropped(player)`.
## Everything is also reachable through `play_cue()`.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const TAKES_DIR := "res://audio/sfx/boss"
## Cue -> recorded sound id.
const SOUND_IDS: Dictionary = {
	&"slam_windup": &"sfx_boss_slam_windup",
	&"slam_impact": &"sfx_boss_slam_impact",
	&"sweep_horn": &"sfx_boss_sweep_horn",
	&"arm_sweep_whoosh": &"sfx_boss_arm_sweep_whoosh",
	&"jab_chime": &"sfx_boss_jab_chime",
	&"arm_jab_hit": &"sfx_boss_arm_jab_hit",
	&"arm_hurt": &"sfx_boss_arm_hurt",
	&"arm_tear": &"sfx_boss_arm_tear",
	&"petals_drop": &"sfx_boss_petals_drop",
	&"geyser_crack": &"sfx_boss_geyser_crack",
	&"geyser_erupt": &"sfx_boss_geyser_erupt",
	&"plasma_chime": &"sfx_boss_plasma_chime",
	&"plasma_bolt_fly": &"sfx_boss_plasma_bolt_fly",
	&"plasma_impact": &"sfx_boss_plasma_impact",
	&"flame_roar": &"sfx_boss_flame_roar",
	&"cable_groan": &"sfx_boss_cable_groan",
	&"lash_chime": &"sfx_boss_lash_chime",
	&"lash_crack": &"sfx_boss_lash_crack",
	&"cable_cut": &"sfx_boss_cable_cut",
	&"iris_open": &"sfx_boss_iris_open",
	&"core_hurt": &"sfx_boss_core_hurt",
	&"core_crash": &"sfx_boss_core_crash",
	&"phase_horn": &"sfx_boss_phase_horn",
	&"end_silence": &"sfx_boss_end_silence",
	&"intro_wake": &"sfx_boss_intro_wake",
	&"window_open": &"sfx_boss_window_open",
	&"slag_flood_loop": &"sfx_boss_slag_flood_loop",
	&"supply_drop": &"sfx_boss_supply_drop",
}
## These repeat seamlessly and follow their source until stopped.
const LOOP_CUES: Array[StringName] = [&"plasma_bolt_fly", &"slag_flood_loop"]
## Weakpoint hits come with every bullet: not while one is still sounding.
const THROTTLED_CUES: Array[StringName] = [&"arm_hurt", &"core_hurt"]

## Attack kind (the `attack_started` argument) -> the cue of its tell.
const TELL_CUES: Dictionary = {
	&"slam": &"slam_windup",
	&"sweep": &"sweep_horn",
	&"jab": &"jab_chime", # parryable
	&"plasma": &"plasma_chime", # parryable
	&"breath": &"flame_roar",
}
## The cues that mean "parry this". Only parryable tells may use them.
const CHIME_CUES: Array[StringName] = [&"jab_chime", &"plasma_chime", &"lash_chime"]

## Per-cue level (dB, on the SFX bus). The set is loud by design: the boss is the loudest thing in
## the game, but the Master limiter still holds it.
const CUE_DB: Dictionary = {
	&"slam_windup": 0.0, &"slam_impact": 3.0, &"sweep_horn": 1.0, &"jab_chime": -1.0,
	&"arm_tear": 2.0, &"petals_drop": 1.0, &"geyser_crack": 0.0, &"plasma_chime": -1.0,
	&"flame_roar": 1.0, &"cable_groan": -1.0, &"lash_chime": -1.0, &"lash_crack": 2.0,
	&"cable_cut": 1.0, &"iris_open": 3.0, &"core_crash": 5.0, &"phase_horn": 3.0,
	&"end_silence": -3.0, &"arm_sweep_whoosh": 1.0, &"arm_jab_hit": 2.0, &"arm_hurt": -2.0,
	&"geyser_erupt": 0.0, &"plasma_bolt_fly": -8.0, &"plasma_impact": -2.0, &"core_hurt": -2.0,
	&"intro_wake": 2.0, &"window_open": -1.0, &"slag_flood_loop": -4.0, &"supply_drop": -3.0,
}
## Slam impact lands this long after the wind-down starts (`boss_slam_tell_s` in `Tune` if present).
const SLAM_TELL_FALLBACK_S := 1.2
## The core crashes this long after the last anchor goes.
const CRASH_DELAY_S := 0.45
const MAX_VOICES := 12
const UNIT_SIZE_M := 20.0
const MAX_DISTANCE_M := 140.0
const PANNING_STRENGTH := 1.0

## Every cue that starts: `cue` is a `SOUND_IDS` key, `at` the world position it plays at.
signal sound_played(cue: StringName, at: Vector3)

var played: Array[StringName] = [] ## log of every cue started, oldest first (tests and debug)

var _voices: Array = [] # of {player: AudioStreamPlayer3D, end_s: float, cue: StringName}
var _loops: Array = [] # of AudioStreamPlayer3D
var _slag_loop: AudioStreamPlayer3D
var _takes := TakesScript.new()
var _pending: Array[Dictionary] = [] # {at_s, cue, source}
var _clock_s: float = 0.0
var _silenced: bool = false
var _event_source: Object


func _ready() -> void:
	if _event_source == null:
		bind_events(get_node_or_null(^"/root/Events"))
	var host: Node = get_parent()
	if host != null:
		attach_all_parts(host)
		attach_part(host)
	# The stage is a separate tree from the boss rig (group `boss_stage`), and either may come first.
	get_tree().node_added.connect(attach_stage)
	for stage: Node in get_tree().get_nodes_in_group(&"boss_stage"):
		attach_stage(stage)


func _process(delta: float) -> void:
	step(delta)


## Advances the delayed cues (the slam's impact, the crash) and retires finished voices. Called by
## `_process`; tests call it directly.
func step(delta: float) -> void:
	_clock_s += delta
	var i: int = 0
	while i < _pending.size():
		if _pending[i]["at_s"] <= _clock_s:
			var item: Dictionary = _pending[i]
			_pending.remove_at(i)
			play_cue(item["cue"], item["source"] as Node3D)
		else:
			i += 1
	_prune_voices()


## Listens to the boss events on `source` (the `Events` autoload, or a stand-in in tests). Binds only
## the signals it has.
func bind_events(source: Object) -> void:
	_event_source = source
	if source == null:
		return
	_bind(source, &"boss_started", _on_boss_started)
	_bind(source, &"boss_phase_changed", _on_phase_changed)
	_bind(source, &"boss_weakpoint_destroyed", _on_weakpoint_destroyed)
	_bind(source, &"boss_defeated", _on_defeated)
	_bind(source, &"boss_window", _on_window)


## Finds the arm, core and cable parts under `root` and listens to each (by their contract names).
func attach_all_parts(root: Node) -> void:
	for child: Node in root.get_children():
		if child == self:
			continue
		if _is_part(child):
			attach_part(child)
		attach_all_parts(child)


## Listens to whatever part signals `part` has (see the file header). Safe to call twice.
func attach_part(part: Node) -> void:
	if part == null or part.has_meta(&"boss_audio_bound"):
		return
	part.set_meta(&"boss_audio_bound", true)
	_bind(part, &"attack_started", _on_attack_started.bind(part))
	_bind(part, &"destroyed", _on_arm_destroyed.bind(part))
	_bind(part, &"cut", _on_cable_cut.bind(part))
	_bind(part, &"lashed", _on_cable_lashed.bind(part))
	_bind(part, &"lash_parried", _on_lash_parried.bind(part))
	_bind(part, &"taut_changed", _on_taut_changed.bind(part))
	_bind(part, &"petals_dropped", _on_petals_dropped.bind(part))
	_bind(part, &"iris_opened", _on_iris_opened.bind(part))
	_bind(part, &"geyser_started", _on_geyser_started)
	_bind(part, &"strike_started", _on_strike_started.bind(part))
	_bind(part, &"attack_landed", _on_attack_landed.bind(part))
	_bind(part, &"bolt_fired", _on_bolt_fired)
	_bind_hurt(part)


## The weakpoint healths of an arm or the Core: each hit is heard.
func _bind_hurt(part: Node) -> void:
	var joint: Variant = part.get(&"joint_damageable")
	if joint is Damageable:
		_bind(joint, &"damaged", _on_part_hurt.bind(&"arm_hurt", part))
	if part is BossCore:
		var core := part as BossCore
		for i: int in BossCore.VALVE_COUNT:
			var valve: BossPartDamageable = core.get_valve_health(i)
			_bind(valve, &"damaged", _on_part_hurt.bind(&"core_hurt", valve.get_parent()))
		var iris: BossPartDamageable = core.get_iris_health()
		_bind(iris, &"damaged", _on_part_hurt.bind(&"core_hurt", iris.get_parent()))


## Listens to the slag geysers of a boss stage (`get_geysers()`). Ignores any other node.
func attach_stage(stage: Node) -> void:
	if not stage.is_in_group(&"boss_stage") or not stage.has_method(&"get_geysers"):
		return
	# No `attach_part` meta here: the stage can outlive this node, and a new BossAudio must bind too.
	for geyser: Node in stage.call(&"get_geysers"):
		_bind(geyser, &"geyser_started", _on_geyser_started)
		_bind(geyser, &"column_started", _on_column_started)
	_bind(stage, &"refill_dropped", _on_refill_dropped)
	_bind(stage, &"slag_changed", _on_slag_changed.bind(stage))
	if stage.is_node_ready() and stage.has_method(&"is_slag_active") and bool(stage.call(&"is_slag_active")):
		_on_slag_changed(true, stage)


## Plays `cue` now, positioned at `source` (or at this node). Returns the player, or null when the
## boss has gone silent for good (after `boss_defeated`) or the cue is unknown.
func play_cue(cue: StringName, source: Node3D = null) -> AudioStreamPlayer3D:
	return _play_at(cue, source.global_position if source != null and source.is_inside_tree() else _own_position())


## Plays `cue` at a world position (a slag geyser's floor point).
func play_cue_at(cue: StringName, at: Vector3) -> AudioStreamPlayer3D:
	return _play_at(cue, at)


## Plays `cue` after `delay_s` of `step()` time.
func play_cue_delayed(cue: StringName, delay_s: float, source: Node3D = null) -> void:
	_pending.append({"at_s": _clock_s + delay_s, "cue": cue, "source": source})


## True after the end: nothing plays until `boss_started` or a new phase.
func is_silenced() -> bool:
	return _silenced


## Cues still waiting to play (the slam's impact, the crash).
func pending_cues() -> Array[StringName]:
	var out: Array[StringName] = []
	for item: Dictionary in _pending:
		out.append(item["cue"])
	return out


func voice_count() -> int:
	_prune_voices()
	return _voices.size()


# ---------------------------------------------------------------- part signals

func _on_attack_started(kind: StringName, part: Node) -> void:
	if not TELL_CUES.has(kind):
		return
	var cue: StringName = TELL_CUES[kind]
	play_cue(cue, part as Node3D)
	if kind == &"slam":
		play_cue_delayed(&"slam_impact", _slam_tell_s(), part as Node3D)


func _on_arm_destroyed(part: Node) -> void:
	_drop_pending(part) # the torn arm's slam never lands
	play_cue(&"arm_tear", part as Node3D)


func _on_cable_cut(part: Node) -> void:
	_drop_pending(part, &"lash_crack")
	play_cue(&"cable_cut", part as Node3D)


func _on_cable_lashed(part: Node) -> void:
	# the lash's tell is the chime (parryable); the crack is the whip on the floor, mid-WHIP
	play_cue(&"lash_chime", part as Node3D)
	play_cue_delayed(&"lash_crack", _lash_crack_delay_s(), part as Node3D)


func _on_lash_parried(part: Node) -> void:
	_drop_pending(part, &"lash_crack")


func _on_taut_changed(on: bool, part: Node) -> void:
	if on:
		play_cue(&"cable_groan", part as Node3D)


func _on_petals_dropped(part: Node) -> void:
	play_cue(&"petals_drop", part as Node3D)


func _on_iris_opened(part: Node) -> void:
	play_cue(&"iris_open", part as Node3D)


func _on_geyser_started(at: Vector3) -> void:
	play_cue_at(&"geyser_crack", at)


func _on_column_started(at: Vector3) -> void:
	play_cue_at(&"geyser_erupt", at)


func _on_strike_started(kind: StringName, part: Node) -> void:
	if kind == &"sweep":
		play_cue(&"arm_sweep_whoosh", part as Node3D)


func _on_attack_landed(kind: StringName, _hit: bool, part: Node) -> void:
	if kind == &"jab":
		play_cue(&"arm_jab_hit", part as Node3D)


func _on_part_hurt(_amount: float, _source: Node, _is_weakpoint: bool, cue: StringName, at: Node) -> void:
	if cue in THROTTLED_CUES:
		for v: Dictionary in _voices:
			if v["cue"] == cue and v["end_s"] > _clock_s:
				return
	play_cue(cue, at as Node3D)


## The orb hums as it flies (the player is its child, so it leaves with it) and sizzles where it lands.
func _on_bolt_fired(bolt: Node3D) -> void:
	_start_loop(&"plasma_bolt_fly", bolt, Vector3.ZERO)
	_bind(bolt, &"impacted", _on_bolt_impacted)


func _on_bolt_impacted(at: Vector3) -> void:
	play_cue_at(&"plasma_impact", at)


func _on_slag_changed(active: bool, stage: Node) -> void:
	if not active:
		if is_instance_valid(_slag_loop):
			_slag_loop.stop()
			_slag_loop.queue_free()
		_slag_loop = null
	elif not is_instance_valid(_slag_loop):
		# a child of this node, so it goes with the boss rig; placed at the floor's centre
		_slag_loop = _start_loop(&"slag_flood_loop", self, (stage as Node3D).global_position)


func _on_refill_dropped(player: Node3D) -> void:
	play_cue(&"supply_drop", player)


func _on_window(_seconds: float) -> void:
	play_cue(&"window_open")


# ---------------------------------------------------------------- boss events

func _on_boss_started(_weakpoints_per_phase: Array) -> void:
	_silenced = false
	play_cue(&"intro_wake")


func _on_phase_changed(phase: int) -> void:
	if phase >= 1 and phase <= 3:
		_silenced = false
		play_cue(&"phase_horn")


func _on_weakpoint_destroyed(part_id: StringName, remaining_in_phase: int) -> void:
	# the 4th anchor cut drops the core onto the plinth
	if String(part_id).begins_with("anchor_") and remaining_in_phase <= 0:
		play_cue_delayed(&"core_crash", CRASH_DELAY_S)


func _on_defeated() -> void:
	_pending.clear()
	for v: Dictionary in _voices:
		var player: Variant = v["player"]
		if is_instance_valid(player):
			(player as AudioStreamPlayer3D).stop()
	_voices.clear()
	for loop: Variant in _loops:
		if is_instance_valid(loop):
			(loop as AudioStreamPlayer3D).stop()
			(loop as AudioStreamPlayer3D).queue_free()
	_loops.clear()
	_slag_loop = null
	_play_at(&"end_silence", _own_position())
	_silenced = true # the last breath above is the final sound; the hall stays quiet


# ---------------------------------------------------------------- internals

## Every take of `cue` (empty for an unknown one).
static func takes_of(cue: StringName) -> Array:
	if not SOUND_IDS.has(cue):
		return []
	return TakesScript.load_takes(SOUND_IDS[cue], cue in LOOP_CUES, TAKES_DIR)


func _play_at(cue: StringName, at: Vector3) -> AudioStreamPlayer3D:
	# a replaced rig's BossAudio is out of the tree but still bound to the stage until it is freed
	if _silenced or not is_inside_tree():
		return null
	var takes: Array = takes_of(cue)
	if takes.is_empty():
		push_warning("BossAudio: unknown cue %s" % cue)
		return null
	_prune_voices()
	if _voices.size() >= MAX_VOICES:
		var oldest: Variant = _voices[0]["player"]
		if is_instance_valid(oldest):
			(oldest as AudioStreamPlayer3D).stop()
			(oldest as AudioStreamPlayer3D).queue_free()
		_voices.remove_at(0)
	var player := _new_player(cue, _takes.pick(cue, takes))
	add_child(player)
	player.global_position = at
	_start(player)
	_voices.append({"player": player, "cue": cue,
		"end_s": _clock_s + player.stream.get_length() / player.pitch_scale + 0.05})
	played.append(cue)
	sound_played.emit(cue, at)
	return player


## A looping player under `parent`: at `at` (world) when `parent` is this node, else on the parent.
func _start_loop(cue: StringName, parent: Node3D, at: Vector3) -> AudioStreamPlayer3D:
	if _silenced or parent == null or not is_inside_tree() or not parent.is_inside_tree():
		return null
	var takes: Array = takes_of(cue)
	if takes.is_empty():
		return null
	var player := _new_player(cue, _takes.pick(cue, takes))
	parent.add_child(player)
	if parent == self:
		player.global_position = at
	_start(player)
	for i: int in range(_loops.size() - 1, -1, -1):
		if not is_instance_valid(_loops[i]):
			_loops.remove_at(i)
	_loops.append(player)
	played.append(cue)
	sound_played.emit(cue, player.global_position)
	return player


## Headless runs (tests, CI) use the Dummy driver: nothing is heard there, and starting these takes
## crashed Godot 4.6 on Linux (signal 11 in the next boss test), so only a real device starts them.
func _start(player: AudioStreamPlayer3D) -> void:
	if AudioServer.get_driver_name() != "Dummy":
		player.play()


func _new_player(cue: StringName, stream: AudioStream) -> AudioStreamPlayer3D:
	var db: float = float(CUE_DB.get(cue, 0.0))
	var player := AudioStreamPlayer3D.new()
	player.name = String(cue).capitalize().replace(" ", "")
	player.stream = stream
	player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	player.volume_db = db
	player.max_db = db # up close, 3D gain would push past the cue's own level
	player.pitch_scale = _takes.pitch()
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.unit_size = UNIT_SIZE_M
	player.max_distance = MAX_DISTANCE_M
	player.panning_strength = PANNING_STRENGTH
	return player


func _prune_voices() -> void:
	var i: int = 0
	while i < _voices.size():
		var v: Dictionary = _voices[i]
		var player: Variant = v["player"]
		if not is_instance_valid(player):
			_voices.remove_at(i)
		elif v["end_s"] <= _clock_s:
			(player as AudioStreamPlayer3D).queue_free()
			_voices.remove_at(i)
		else:
			i += 1


## Forgets the delayed cues queued by `source`: all of them, or only `cue`.
func _drop_pending(source: Node, cue: StringName = &"") -> void:
	_pending = _pending.filter(func(item: Dictionary) -> bool:
		return not (item["source"] == source and (cue == &"" or item["cue"] == cue)))


func _own_position() -> Vector3:
	return global_position if is_inside_tree() else Vector3.ZERO


func _slam_tell_s() -> float:
	return _tune_f(&"boss_slam_tell_s", SLAM_TELL_FALLBACK_S)


## Tell, swing, then half the whip (`BossCable` only hits during the whip).
func _lash_crack_delay_s() -> float:
	return _tune_f(&"boss_cable_lash_tell_s", 0.5) + _tune_f(&"boss_cable_lash_swing_s", 0.3) \
		+ 0.5 * _tune_f(&"boss_cable_lash_whip_s", 0.35)


func _tune_f(key: StringName, fallback: float) -> float:
	var tune: Node = get_node_or_null(^"/root/Tune")
	if tune != null and tune.get(&"data") != null:
		var v: Variant = (tune.get(&"data") as Object).get(key)
		if v != null:
			return float(v)
	return fallback


func _is_part(node: Node) -> bool:
	return node.has_signal(&"attack_started") or node.has_signal(&"cut") or node.has_signal(&"destroyed") \
		or node.has_signal(&"iris_killed") or node.has_signal(&"valve_destroyed") \
		or node.has_signal(&"geyser_started")


func _bind(source: Object, signal_name: StringName, handler: Callable) -> void:
	if source.has_signal(signal_name) and not source.is_connected(signal_name, handler):
		source.connect(signal_name, handler)
