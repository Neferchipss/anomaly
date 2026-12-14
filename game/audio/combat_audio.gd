class_name CombatAudio
extends Node
## Combat audio feedback controller (#229, recorded takes since #844):
## - Parry: clang on `Events.parry_succeeded`, swing whoosh on `Parry.swing_started`, melee smack on
##   `Parry.melee_landed` (the Parry ability joins group `&"parry_ability"`).
## - #2066: the parry arm under the whoosh on every press; on `Events.parry_perfect` the bell over the
##   clang, never pitched at random (x2 in a row two semitones up, x3 four), with the music ducked;
##   the hero moment's name slam (`EnemyIntro.name_slammed`, played through `UiSfx`).
## - Plays the parryable cyan-tell chime ONCE when any `ParryableAttack` is armed (contract `parryable`,
##   observing group `&"parryable_attack"` without modifying other lanes' nodes).
##   The Jackal Claw has no `ParryableAttack` (#1821): every Claw, now or spawned later, chimes at its
##   own position on `swipe_tell_started`, unless a chime already started in the last 0.1 s.
## - `Events.hit_landed` with damage: weakpoint (normal + Rage) vs a muted body hit, with real-time
##   cooldown coalescing so rapid Volley pellets never stack. Damage 0 is a world hit: dirt, stone or
##   metal impact picked from the surface (meta `surface`, group `surface_<kind>`, node names, or the normal).
## - `Events.enemy_killed`: a short kill sting on every kill (#745: 50 ms at -6 dB; a weakpoint kill
##   plays the bigger variant, +3 dB with a 40 ms tail), then by weakpoint also the recorded ding-pop.
##
## Every sound is a recorded ElevenLabs take (`res://audio/sfx/combat/<id>_NN.ogg`); a random take that
## is never the one played last, pitch within +-3%, on the named `sfx` bus. No synthesis at runtime:
## the two kill stings are fixed `kill_sting*.res` files (no recorded take exists for them, #916).

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const AttackScript := preload("res://combat/parryable_attack.gd")

const CUE_PARRY_CLANG := &"parry_clang"
## The parry chime is the only sound allowed to ring at G6/D7/G7 (#845): it means "press parry now".
const CUE_PARRY_CHIME := &"parry_chime"
const CUE_PARRY_SWING := &"parry_swing"
const CUE_MELEE_HIT := &"melee_hit"
const CUE_PARRY_PERFECT := &"parry_perfect"
const CUE_PARRY_ARM := &"parry_arm"
const CUE_WEAKPOINT_HIT := &"weakpoint_hit"
const CUE_RAGE_WEAKPOINT_HIT := &"rage_weakpoint_hit"
const CUE_BODY_HIT := &"body_hit"
const CUE_KILL_WEAKPOINT := &"kill_weakpoint"
const CUE_IMPACT_DIRT := &"impact_dirt"
const CUE_IMPACT_STONE := &"impact_stone"
const CUE_IMPACT_METAL := &"impact_metal"
const CUE_KILL_STING := &"kill_sting"
const CUE_KILL_STING_WEAKPOINT := &"kill_sting_weakpoint"

## The kill stings (#745) are single fixed takes kept as `.res`: there is no recorded file for them.
const STREAM_KILL_STING: AudioStreamWAV = preload("res://audio/sfx/combat/kill_sting.res")
const STREAM_KILL_STING_WEAKPOINT: AudioStreamWAV = preload("res://audio/sfx/combat/kill_sting_weakpoint.res")
## Kill sting length: a 50 ms punch; the weakpoint variant adds a 40 ms ringing tail.
const KILL_STING_S := 0.050
const KILL_STING_TAIL_S := 0.040

const TAKE_DIR := "res://audio/sfx/combat"
## cue -> sound id (files `<id>_NN.ogg`).
const TAKE_IDS: Dictionary = {
	CUE_BODY_HIT: "sfx_combat_hit_body",
	CUE_WEAKPOINT_HIT: "sfx_combat_hit_weakpoint",
	CUE_RAGE_WEAKPOINT_HIT: "sfx_combat_hit_weakpoint_rage",
	CUE_KILL_WEAKPOINT: "sfx_combat_kill_weakpoint",
	CUE_IMPACT_DIRT: "sfx_combat_impact_dirt",
	CUE_IMPACT_STONE: "sfx_combat_impact_stone",
	CUE_IMPACT_METAL: "sfx_combat_impact_metal",
	CUE_PARRY_CLANG: "sfx_combat_parry_clang",
	CUE_PARRY_CHIME: "sfx_combat_parry_chime",
	CUE_PARRY_SWING: "sfx_combat_parry_swing",
	CUE_MELEE_HIT: "sfx_combat_melee_hit",
	CUE_PARRY_PERFECT: "sfx_combat_parry_perfect",
	CUE_PARRY_ARM: "sfx_combat_parry_arm",
}
const MAX_TAKES := 8
## Largest pitch swing the player may hear (task #844: +-3%).
const MAX_PITCH_JITTER: float = 0.03

const PARRYABLE_GROUP := &"parryable_attack"
const PARRY_GROUP := &"parry_ability"
const INTRO_GROUP := &"enemy_intro"
const INTRO_SLAM_SIGNAL := &"name_slammed"
const PERFECT_DB: float = 0.0
const PERFECT_STREAK_SEMITONES: int = 2
const PERFECT_MAX_STEPS: int = 2
const ARM_UNDER_CLANG_DB: float = -10.0
const ARM_PITCH_JITTER: float = 0.05
const DUCK_DB: float = -6.0
const DUCK_S: float = 0.25
const MAX_STEP_DT_S := 0.25
const PROJECTILE_CHIME_PITCH_BOOST := 1.07
const CLAW_GROUP := &"jackal_claw"
const CLAW_TELL_SIGNAL := &"swipe_tell_started"
## A pack of Claws must not stack into noise.
const CLAW_CHIME_GAP_S: float = 0.1
const CLAW_CHIME_UNIT_SIZE: float = 8.0
const CLAW_CHIME_MAX_DISTANCE: float = 40.0

## Levels of the cues that have no `Tune` key (tuning.gd is a core file).
const KILL_DB: float = -3.0
const IMPACT_DB: float = -6.0
const SWING_DB: float = -6.0
const MELEE_HIT_DB: float = -3.0
const IMPACT_COOLDOWN_S: float = 0.04
const IMPACT_UNIT_SIZE: float = 8.0
const IMPACT_MAX_DISTANCE: float = 70.0

## Emitted whenever a combat sound cue actually triggers. `player` is an `AudioStreamPlayer`
## (or an `AudioStreamPlayer3D` for world impacts).
signal sound_played(cue: StringName, stream: AudioStream, player: Node)

## Pre-allocated voice counts per cue category (prevents runtime allocations and clipping).
@export_range(1, 6, 1) var clang_pool_size: int = 2
@export_range(1, 6, 1) var chime_pool_size: int = 3
@export_range(1, 6, 1) var weakpoint_pool_size: int = 2
@export_range(1, 6, 1) var body_hit_pool_size: int = 2
@export_range(1, 8, 1) var impact_pool_size: int = 4
@export_range(1, 6, 1) var misc_pool_size: int = 2
@export_range(1, 6, 1) var kill_sting_pool_size: int = 2

## Live telemetry counters (inspected by headless tests and the combat audio proof HUD).
var parry_clang_count: int = 0
var parry_chime_count: int = 0
var parry_swing_count: int = 0
var melee_hit_count: int = 0
var parry_perfect_count: int = 0
var parry_arm_count: int = 0
var weakpoint_hit_count: int = 0
var rage_weakpoint_hit_count: int = 0
var body_hit_count: int = 0
var kill_count: int = 0
var kill_sting_count: int = 0
var weakpoint_kill_sting_count: int = 0
var impact_count: int = 0
var suppressed_weakpoint_count: int = 0
var suppressed_body_count: int = 0
var suppressed_impact_count: int = 0
var last_cue: StringName = &""
var last_event_label: String = "IDLE"
var last_stream: AudioStream = null
var last_pitch: float = 1.0
var last_player: Node = null
var resolved_bus: StringName = AudioBusesScript.BUS_SFX

var _takes: Dictionary = {} # StringName cue -> Array[AudioStream]
var _last_take: Dictionary = {} # StringName cue -> int index played last
var _pools: Dictionary = {} # StringName pool -> Array[Node]
var _cursors: Dictionary = {} # StringName pool -> int

## Instance IDs of currently-live `ParryableAttack` nodes that have already chimed this arm cycle.
var _armed_attack_ids: Dictionary = {} # int -> bool
var _hooked_parries: Dictionary = {} # int -> Node
var _hooked_claws: Dictionary = {} # int -> [Node3D, Callable]
var _last_chime_time_s: float = -100.0
## The duck in force; a later one outlives an earlier one's timer.
var _duck_id: int = 0

var _clock_s: float = 0.0
var _last_ticks_usec: int = 0
var _last_weakpoint_time_s: float = -100.0
var _last_body_time_s: float = -100.0
var _last_impact_time_s: float = -100.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	# Run after enemy physics updates so `ParryableAttack.arm()` chimes on the exact same tick.
	process_physics_priority = 100
	process_priority = 100
	_rng.seed = 0x229C0BA7
	_last_ticks_usec = Time.get_ticks_usec()
	resolved_bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_load_all_takes()
	_build_voice_pools()
	_connect_events()
	_hook_parries()


## Claws are hooked here, not in `_ready`: `CombatFx` may take this node out and put it back.
func _enter_tree() -> void:
	get_tree().node_added.connect(_hook_claw)
	get_tree().node_added.connect(_hook_intro)
	for intro: Node in get_tree().get_nodes_in_group(INTRO_GROUP):
		_hook_intro(intro)
	for claw: Node in get_tree().get_nodes_in_group(CLAW_GROUP):
		_hook_claw(claw)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_hook_claw)
	get_tree().node_added.disconnect(_hook_intro)
	for intro: Node in get_tree().get_nodes_in_group(INTRO_GROUP):
		if intro.is_connected(INTRO_SLAM_SIGNAL, _on_name_slammed):
			intro.disconnect(INTRO_SLAM_SIGNAL, _on_name_slammed)
	_end_duck(_duck_id)
	_unhook_claws()
	_disconnect_events()
	_unhook_parries()
	_armed_attack_ids.clear()


func _physics_process(_delta: float) -> void:
	poll_armed_attacks()


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var unscaled_dt: float = clampf(float(now_usec - _last_ticks_usec) / 1_000_000.0, 0.0, MAX_STEP_DT_S)
	_last_ticks_usec = now_usec
	_clock_s += unscaled_dt
	poll_armed_attacks()


## Deterministic clock advance + armed-attack poll for headless tests.
func step(dt: float) -> void:
	if dt > 0.0:
		_clock_s += dt
	poll_armed_attacks()


## Scans group `&"parryable_attack"` (contract `parryable`) and plays the parryable chime ONCE
## for each newly armed `ParryableAttack` (not one whose attacker has a `parry_chime` signal). When an attack disarms or frees, it is cleared so a
## later `arm()` cycle chimes cleanly again. Also hooks any Parry ability that joined the tree.
func poll_armed_attacks() -> int:
	var tree: SceneTree = get_tree()
	if tree == null:
		return 0
	_hook_parries()

	var current_ids: Dictionary = {}
	var chimed_now: int = 0
	for node: Node in tree.get_nodes_in_group(PARRYABLE_GROUP):
		if not is_instance_valid(node):
			continue
		var id: int = node.get_instance_id()
		current_ids[id] = true
		if not _armed_attack_ids.has(id):
			_armed_attack_ids[id] = true
			# The attacker times its own cue (Pouncer): it arms early, before a parry works (#1845).
			var attacker: Variant = node.get(&"attacker")
			if is_instance_valid(attacker) and (attacker as Object).has_signal(&"parry_chime"):
				continue
			var is_projectile: bool = node.get(&"kind") == AttackScript.Kind.PROJECTILE
			_play_parry_chime(is_projectile)
			chimed_now += 1

	# Prune attacks that disarmed or left the tree so future swings chime once again.
	for tracked_id: Variant in _armed_attack_ids.keys():
		if not current_ids.has(tracked_id):
			_armed_attack_ids.erase(tracked_id)

	return chimed_now


## Every loaded take for a cue (`CUE_*`), in file order.
func get_takes(cue: StringName) -> Array:
	return _takes.get(cue, [])


## The take played last for a cue (take 1 before any play), or null.
func get_stream(cue: StringName) -> AudioStream:
	var takes: Array = _takes.get(cue, [])
	if takes.is_empty():
		return null
	var idx: int = int(_last_take.get(cue, -1))
	return takes[maxi(idx, 0)] as AudioStream


## Returns all pre-allocated voices managed by this controller.
func get_all_players() -> Array[Node]:
	var all: Array[Node] = []
	for pool: Array in _pools.values():
		all.append_array(pool)
	return all


## The surface cue a zero-damage hit on `target` with `normal` would play (`CUE_IMPACT_*`).
func surface_cue_for(target: Node, normal: Vector3) -> StringName:
	var node: Node = target
	var depth: int = 0
	while node != null and depth < 5:
		var meta: Variant = node.get_meta(&"surface", null) if node.has_meta(&"surface") else null
		if meta != null:
			var cue: StringName = _cue_for_kind(StringName(str(meta)))
			if cue != &"":
				return cue
		for kind: StringName in [&"metal", &"stone", &"dirt"]:
			if node.is_in_group(StringName("surface_%s" % kind)):
				return _cue_for_kind(kind)
		var lower: String = String(node.name).to_lower()
		for word: String in ["metal", "steel", "scrap", "wreck", "pipe", "plate", "hull", "rust", "girder", "barrel", "container"]:
			if lower.contains(word):
				return CUE_IMPACT_METAL
		for word: String in ["sand", "dirt", "ground", "terrain", "dune", "soil", "gravel"]:
			if lower.contains(word):
				return CUE_IMPACT_DIRT
		for word: String in ["stone", "rock", "concrete", "wall", "brick", "pillar", "cliff", "boulder"]:
			if lower.contains(word):
				return CUE_IMPACT_STONE
		node = node.get_parent()
		depth += 1
	# Unlabelled geometry: up-facing surfaces read as ground, the rest as masonry.
	return CUE_IMPACT_DIRT if normal.y > 0.6 else CUE_IMPACT_STONE


## Resets telemetry counters and cooldown windows (does not drop signal connections).
func reset_telemetry() -> void:
	parry_clang_count = 0
	parry_chime_count = 0
	parry_swing_count = 0
	melee_hit_count = 0
	parry_perfect_count = 0
	parry_arm_count = 0
	weakpoint_hit_count = 0
	rage_weakpoint_hit_count = 0
	body_hit_count = 0
	kill_count = 0
	kill_sting_count = 0
	weakpoint_kill_sting_count = 0
	impact_count = 0
	suppressed_weakpoint_count = 0
	suppressed_body_count = 0
	suppressed_impact_count = 0
	last_cue = &""
	last_event_label = "IDLE"
	_last_weakpoint_time_s = -100.0
	_last_body_time_s = -100.0
	_last_impact_time_s = -100.0
	_last_chime_time_s = -100.0


# ---------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------

func _load_all_takes() -> void:
	for cue: StringName in TAKE_IDS:
		_takes[cue] = _load_takes(str(TAKE_IDS[cue]))
		_last_take[cue] = -1
	_takes[CUE_KILL_STING] = [STREAM_KILL_STING]
	_takes[CUE_KILL_STING_WEAKPOINT] = [STREAM_KILL_STING_WEAKPOINT]
	_last_take[CUE_KILL_STING] = -1
	_last_take[CUE_KILL_STING_WEAKPOINT] = -1


## Loads `<id>_01.ogg`, `<id>_02.ogg`... Prefers the imported resource; reads the file directly
## on a fresh checkout before `--import` has run.
func _load_takes(sound_id: String) -> Array:
	var takes: Array = []
	for n: int in range(1, MAX_TAKES + 1):
		var path: String = "%s/%s_%02d.ogg" % [TAKE_DIR, sound_id, n]
		var stream: AudioStream = null
		if ResourceLoader.exists(path):
			stream = ResourceLoader.load(path) as AudioStream
		if stream == null and FileAccess.file_exists(ProjectSettings.globalize_path(path)):
			stream = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path))
		if stream == null:
			break
		takes.append(stream)
	return takes


## A random take that is never the one played last (when there are two or more).
func _pick_take(cue: StringName) -> AudioStream:
	var takes: Array = _takes.get(cue, [])
	if takes.is_empty():
		return null
	var idx: int = 0
	if takes.size() > 1:
		var last: int = int(_last_take.get(cue, -1))
		if last < 0:
			idx = _rng.randi_range(0, takes.size() - 1)
		else:
			idx = _rng.randi_range(0, takes.size() - 2)
			if idx >= last:
				idx += 1
	_last_take[cue] = idx
	return takes[idx] as AudioStream


func _build_voice_pools() -> void:
	_pools[&"clang"] = _create_pool("ParryClangVoice", clang_pool_size, false)
	_pools[&"chime"] = _create_pool("ParryChimeVoice", chime_pool_size, false)
	_pools[&"claw_chime"] = _create_pool("ClawChimeVoice", chime_pool_size, true,
			CLAW_CHIME_UNIT_SIZE, CLAW_CHIME_MAX_DISTANCE)
	_pools[&"weakpoint"] = _create_pool("WeakpointHitVoice", weakpoint_pool_size, false)
	_pools[&"body"] = _create_pool("BodyHitVoice", body_hit_pool_size, false)
	_pools[&"misc"] = _create_pool("MiscVoice", misc_pool_size, false)
	_pools[&"perfect"] = _create_pool("ParryPerfectVoice", clang_pool_size, false)
	_pools[&"arm"] = _create_pool("ParryArmVoice", clang_pool_size, false)
	_pools[&"kill"] = _create_pool("KillStingVoice", kill_sting_pool_size, false)
	_pools[&"impact"] = _create_pool("ImpactVoice", impact_pool_size, true)


func _create_pool(prefix: String, count: int, positional: bool,
		unit_size: float = IMPACT_UNIT_SIZE, max_distance: float = IMPACT_MAX_DISTANCE) -> Array:
	var pool: Array = []
	for i: int in maxi(count, 1):
		var player: Node
		if positional:
			var p3 := AudioStreamPlayer3D.new()
			p3.bus = resolved_bus
			p3.unit_size = unit_size
			p3.max_distance = max_distance
			player = p3
		else:
			var p := AudioStreamPlayer.new()
			p.bus = resolved_bus
			player = p
		player.name = "%s%d" % [prefix, i]
		add_child(player)
		pool.append(player)
	return pool


func _connect_events() -> void:
	if not Events.parry_perfect.is_connected(_on_parry_perfect):
		Events.parry_perfect.connect(_on_parry_perfect)
	if not Events.parry_succeeded.is_connected(_on_parry_succeeded):
		Events.parry_succeeded.connect(_on_parry_succeeded)
	if not Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.connect(_on_hit_landed)
	if not Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.connect(_on_enemy_killed)


func _disconnect_events() -> void:
	if Events.parry_perfect.is_connected(_on_parry_perfect):
		Events.parry_perfect.disconnect(_on_parry_perfect)
	if Events.parry_succeeded.is_connected(_on_parry_succeeded):
		Events.parry_succeeded.disconnect(_on_parry_succeeded)
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	if Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.disconnect(_on_enemy_killed)


## The Parry ability (`player/abilities/parry.gd`) has no `Events` signals for the swing and the
## melee smack, so it joins group `parry_ability` and its own signals are connected here.
func _hook_parries() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(PARRY_GROUP):
		var id: int = node.get_instance_id()
		if _hooked_parries.has(id) or not node.has_signal(&"swing_started") or not node.has_signal(&"melee_landed"):
			continue
		node.connect(&"swing_started", _on_parry_swing_started)
		node.connect(&"melee_landed", _on_melee_landed)
		_hooked_parries[id] = node


func _unhook_parries() -> void:
	for node: Variant in _hooked_parries.values():
		if is_instance_valid(node):
			if (node as Node).is_connected(&"swing_started", _on_parry_swing_started):
				(node as Node).disconnect(&"swing_started", _on_parry_swing_started)
			if (node as Node).is_connected(&"melee_landed", _on_melee_landed):
				(node as Node).disconnect(&"melee_landed", _on_melee_landed)
	_hooked_parries.clear()


## `EnemyIntro`'s own hit hook; hooked like the Claws, so any HUD's intro is heard.
func _hook_intro(node: Node) -> void:
	if node.has_signal(INTRO_SLAM_SIGNAL) and not node.is_connected(INTRO_SLAM_SIGNAL, _on_name_slammed):
		node.connect(INTRO_SLAM_SIGNAL, _on_name_slammed)


func _on_name_slammed(_id: StringName) -> void:
	UiSfx.name_slam()


## Listens to a Jackal Claw's tell (anything with that signal). Once per Claw while in the tree.
func _hook_claw(node: Node) -> void:
	var id: int = node.get_instance_id()
	if _hooked_claws.has(id) or not node.has_signal(CLAW_TELL_SIGNAL):
		return
	var on_tell: Callable = _on_claw_tell.bind(node)
	node.connect(CLAW_TELL_SIGNAL, on_tell)
	node.tree_exiting.connect(_unhook_claw.bind(id), CONNECT_ONE_SHOT)
	_hooked_claws[id] = [node, on_tell]


func _unhook_claw(id: int) -> void:
	if not _hooked_claws.has(id):
		return
	var node: Node = _hooked_claws[id][0]
	node.disconnect(CLAW_TELL_SIGNAL, _hooked_claws[id][1])
	if node.tree_exiting.is_connected(_unhook_claw):
		node.tree_exiting.disconnect(_unhook_claw)
	_hooked_claws.erase(id)


func _unhook_claws() -> void:
	for id: int in _hooked_claws.keys():
		_unhook_claw(id)


# ---------------------------------------------------------------------------
# Cues
# ---------------------------------------------------------------------------

func _play_parry_clang() -> void:
	var db: float = _tune_float(&"combat_audio_parry_clang_db", -1.5)
	_fire(&"clang", CUE_PARRY_CLANG, db, 1.0)
	parry_clang_count += 1
	last_event_label = "PARRY CLANG"


## `pool` is `chime` (2D) or `claw_chime` (3D, placed at `point`).
func _play_parry_chime(is_projectile: bool, pool: StringName = &"chime", point: Vector3 = Vector3.ZERO) -> void:
	var db: float = _tune_float(&"combat_audio_parry_chime_db", -3.0)
	var base_pitch: float = PROJECTILE_CHIME_PITCH_BOOST if is_projectile else 1.0
	_fire(pool, CUE_PARRY_CHIME, db, base_pitch, point)
	_last_chime_time_s = _clock_s
	parry_chime_count += 1
	last_event_label = "PARRYABLE CHIME (BOLT)" if is_projectile else "PARRYABLE CHIME (MELEE)"


func _play_weakpoint_hit(is_rage_shot: bool) -> void:
	var base_db: float = _tune_float(&"combat_audio_weakpoint_hit_db", -2.0)
	var boost_db: float = _tune_float(&"combat_audio_rage_weakpoint_boost_db", 1.5) if is_rage_shot else 0.0
	var cue: StringName = CUE_RAGE_WEAKPOINT_HIT if is_rage_shot else CUE_WEAKPOINT_HIT
	_fire(&"weakpoint", cue, base_db + boost_db, 1.0)
	weakpoint_hit_count += 1
	if is_rage_shot:
		rage_weakpoint_hit_count += 1
	last_event_label = "RAGE WEAKPOINT HIT" if is_rage_shot else "WEAKPOINT HIT"


func _play_body_hit() -> void:
	_fire(&"body", CUE_BODY_HIT, _tune_float(&"combat_audio_body_hit_db", -7.0), 1.0)
	body_hit_count += 1
	last_event_label = "BODY HIT"


## Short kill sting: 50 ms at -6 dB; a weakpoint kill is +3 dB with a 40 ms tail.
func _play_kill_sting(by_weakpoint: bool) -> void:
	var db: float = _tune_float(&"combat_audio_kill_sting_db", -6.0)
	if by_weakpoint:
		db += _tune_float(&"combat_audio_kill_sting_weakpoint_boost_db", 3.0)
	_fire(&"kill", CUE_KILL_STING_WEAKPOINT if by_weakpoint else CUE_KILL_STING, db, 1.0)
	kill_sting_count += 1
	if by_weakpoint:
		weakpoint_kill_sting_count += 1
	last_event_label = "WEAKPOINT KILL STING" if by_weakpoint else "KILL STING"


func _play_impact(cue: StringName, point: Vector3) -> void:
	_fire(&"impact", cue, IMPACT_DB, 1.0, point)
	impact_count += 1
	last_event_label = "IMPACT (%s)" % String(cue).trim_prefix("impact_").to_upper()


## Plays one random take of `cue` on the next voice of `pool`. Positional voices sit at `point`.
func _fire(pool: StringName, cue: StringName, volume_db: float, base_pitch: float, point: Vector3 = Vector3.ZERO,
		jitter: float = -1.0) -> void:
	var stream: AudioStream = _pick_take(cue)
	if stream == null:
		return
	var voices: Array = _pools[pool]
	var cursor: int = int(_cursors.get(pool, 0))
	var player: Node = voices[cursor]
	_cursors[pool] = (cursor + 1) % voices.size()
	# `jitter` < 0 is the usual swing; a fixed one is used as it is (0 = none)
	var pitch: float = _jittered_pitch(base_pitch) if jitter < 0.0 \
			else base_pitch * (1.0 + _rng.randf_range(-jitter, jitter))
	player.set(&"bus", resolved_bus)
	player.set(&"stream", stream)
	player.set(&"volume_db", volume_db)
	player.set(&"pitch_scale", pitch)
	if player is Node3D:
		(player as Node3D).global_position = point
	player.call(&"play")
	last_cue = cue
	last_stream = stream
	last_pitch = pitch
	last_player = player
	sound_played.emit(cue, stream, player)


func _stop_body_voices() -> void:
	for player: Node in _pools.get(&"body", []):
		if player.get(&"playing"):
			player.call(&"stop")


## Pitch within +-3% around `base_pitch` (the Bolt chime is the same file pitched up).
func _jittered_pitch(base_pitch: float) -> float:
	var jitter: float = minf(clampf(_tune_float(&"combat_audio_pitch_jitter", MAX_PITCH_JITTER), 0.0, 0.25), MAX_PITCH_JITTER)
	if jitter <= 0.0:
		return base_pitch
	return maxf(0.25, base_pitch * (1.0 + _rng.randf_range(-jitter, jitter)))


func _cue_for_kind(kind: StringName) -> StringName:
	match kind:
		&"metal":
			return CUE_IMPACT_METAL
		&"stone":
			return CUE_IMPACT_STONE
		&"dirt":
			return CUE_IMPACT_DIRT
	return &""


func _tune_float(field: StringName, fallback: float) -> float:
	if Tune != null and Tune.data != null:
		var val: Variant = Tune.data.get(field)
		if val is float or val is int:
			return float(val)
	return fallback


# ---------------------------------------------------------------------------
# Event handlers
# ---------------------------------------------------------------------------

func _on_claw_tell(_swipe_index: int, _duration_s: float, claw: Node3D) -> void:
	if (_clock_s - _last_chime_time_s) < CLAW_CHIME_GAP_S:
		return
	_play_parry_chime(false, &"claw_chime", claw.global_position)


func _on_parry_succeeded(_attacker: Node) -> void:
	_play_parry_clang()


## `parry.gd` has counted this parry into its streak before it emits.
func _on_parry_perfect(_attacker: Node) -> void:
	var parry: Node = get_tree().get_first_node_in_group(PARRY_GROUP)
	var streak: int = int(parry.get(&"perfect_streak")) if parry != null else 1
	var steps: int = clampi(streak - 1, 0, PERFECT_MAX_STEPS)
	_fire(&"perfect", CUE_PARRY_PERFECT, PERFECT_DB,
			pow(2.0, steps * PERFECT_STREAK_SEMITONES / 12.0), Vector3.ZERO, 0.0)
	parry_perfect_count += 1
	last_event_label = "PERFECT PARRY"
	_duck_music()


## Real seconds, also through the hit-stop and a pause.
func _duck_music() -> void:
	var duck: AudioEffectAmplify = AudioBusesScript.music_duck()
	if duck == null:
		return
	duck.volume_db = DUCK_DB
	_duck_id += 1
	get_tree().create_timer(DUCK_S, true, false, true).timeout.connect(_end_duck.bind(_duck_id))


func _end_duck(id: int) -> void:
	if id != _duck_id:
		return
	var duck: AudioEffectAmplify = AudioBusesScript.music_duck()
	if duck != null:
		duck.volume_db = 0.0


func _on_parry_swing_started() -> void:
	_fire(&"arm", CUE_PARRY_ARM, _tune_float(&"combat_audio_parry_clang_db", -1.5) + ARM_UNDER_CLANG_DB,
			1.0, Vector3.ZERO, ARM_PITCH_JITTER)
	parry_arm_count += 1
	_fire(&"misc", CUE_PARRY_SWING, SWING_DB, 1.0)
	parry_swing_count += 1
	last_event_label = "PARRY SWING"


func _on_melee_landed(_target: Node) -> void:
	# The melee hit also emits `hit_landed` (a body hit): the smack replaces it.
	_stop_body_voices()
	_fire(&"misc", CUE_MELEE_HIT, MELEE_HIT_DB, 1.0)
	melee_hit_count += 1
	last_event_label = "MELEE HIT"


func _on_enemy_killed(_enemy: Node, by_weakpoint: bool) -> void:
	_play_kill_sting(by_weakpoint)
	if not by_weakpoint:
		return
	_fire(&"misc", CUE_KILL_WEAKPOINT, KILL_DB, 1.0)
	kill_count += 1
	last_event_label = "WEAKPOINT KILL"


func _on_hit_landed(
	target: Node,
	point: Vector3,
	normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	# Zero-damage hits are the world (walls, floor): a surface impact, never an enemy hit sound.
	if damage <= 0.0:
		if (_clock_s - _last_impact_time_s) < IMPACT_COOLDOWN_S:
			suppressed_impact_count += 1
			return
		_last_impact_time_s = _clock_s
		_play_impact(surface_cue_for(target, normal), point)
		return

	var wp_cooldown_s: float = maxf(_tune_float(&"combat_audio_weakpoint_cooldown_s", 0.055), 0.0)
	var body_cooldown_s: float = maxf(_tune_float(&"combat_audio_body_hit_cooldown_s", 0.055), 0.0)

	if is_weakpoint:
		if (_clock_s - _last_weakpoint_time_s) < wp_cooldown_s:
			suppressed_weakpoint_count += 1
			return
		# Same-burst upgrade: if a body pellet just played on this Volley shot, cut it so weakpoint dominates.
		if (_clock_s - _last_body_time_s) < wp_cooldown_s:
			_stop_body_voices()
		_last_weakpoint_time_s = _clock_s
		_play_weakpoint_hit(is_rage_shot)
		return

	# Non-weakpoint body hit: suppress if a weakpoint or body hit already fired in this pellet burst window.
	if (_clock_s - _last_weakpoint_time_s) < wp_cooldown_s or (_clock_s - _last_body_time_s) < body_cooldown_s:
		suppressed_body_count += 1
		return

	_last_body_time_s = _clock_s
	_play_body_hit()
