extends Node
## The Jackal Claw's voice and foley (#366). Add `jackal_claw_audio.tscn` once to a level: it finds
## every Jackal Claw, now or spawned later, and listens to its `swipe_tell_started`, `swipe_struck`,
## `parried` and its `Damageable`'s `damaged` / `died`. It never changes the enemy.
## Positional voices from fixed pools on the `SFX` bus; the wind-up starts inside the signal call.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const SynthScript := preload("res://audio/sfx/jackal_claw/jackal_claw_sfx_synth.gd")
const ClawScript := preload("res://enemies/jackal_claw/jackal_claw.gd")
const DamageableScript := preload("res://combat/damageable.gd")

const SFX_DIR := "res://audio/sfx/jackal_claw"
const CLAW_GROUP := &"jackal_claw"
const MOUTH_HEIGHT_M := 1.4
## Voices per cue; `snarl` is sized by `Tune.data.jackal_claw_audio_max_snarls` instead.
const POOL_SIZES := {
	&"windup": 4, &"swipe": 3, &"hit": 2, &"parried": 2, &"pain": 4, &"pain_weak": 3, &"death": 4,
}

signal sound_played(cue: StringName, claw: Node, player: AudioStreamPlayer3D)


class Voice:
	var player: AudioStreamPlayer3D
	var claw: Node3D
	var end_s: float = 0.0


class Claw:
	var node: Node3D
	var damageable: Node
	var pitch: float = 1.0
	var snarl_left_s: float = 0.0
	var last_pain_s: float = -100.0
	var last_pain_weak: bool = false
	## [signal, callable] pairs to undo on detach
	var links: Array[Array] = []


var _streams: Dictionary = {} # cue -> Array[AudioStream]
var _pools: Dictionary = {} # cue -> Array[Voice]
var _claws: Dictionary = {} # instance id -> Claw
var _last_take: Dictionary = {} # cue -> int
var _clock_s: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# after the enemies in the same physics tick, so 3D players start on the tick that asked
	process_physics_priority = 100
	_rng.randomize()
	var bus: StringName = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	for cue: StringName in SynthScript.TAKES:
		_streams[cue] = []
		for take: int in SynthScript.TAKES[cue]:
			_streams[cue].append(_load_wav("%s/%s_%d.wav" % [SFX_DIR, cue, take + 1]))
		var size: int = Tune.data.jackal_claw_audio_max_snarls if cue == &"snarl" else POOL_SIZES[cue]
		var pool: Array[Voice] = []
		for i: int in size:
			pool.append(_new_voice("%s%d" % [cue, i], bus))
		_pools[cue] = pool
	get_tree().node_added.connect(_on_node_added)
	for node: Node in get_tree().get_nodes_in_group(CLAW_GROUP):
		_on_node_added(node)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)
	for id: int in _claws.keys():
		_detach(id)


func _physics_process(delta: float) -> void:
	step(delta)


## Advances the voice clock, moves playing voices with their Jackal and starts due snarls.
func step(dt: float) -> void:
	_clock_s += dt
	for cue: StringName in _pools:
		for voice: Voice in _pools[cue]:
			if voice.end_s > _clock_s and is_instance_valid(voice.claw) and voice.claw.is_inside_tree():
				voice.player.global_position = _mouth(voice.claw)
	for claw: Claw in _claws.values():
		claw.snarl_left_s -= dt
		if claw.snarl_left_s <= 0.0:
			_try_snarl(claw)


## Voices of `cue` still sounding.
func active_count(cue: StringName) -> int:
	var count: int = 0
	for voice: Voice in _pools.get(cue, []):
		if voice.end_s > _clock_s:
			count += 1
	return count


func tracked_count() -> int:
	return _claws.size()


func get_streams(cue: StringName) -> Array:
	return _streams.get(cue, [])


func _on_node_added(node: Node) -> void:
	if not is_instance_of(node, ClawScript) or _claws.has(node.get_instance_id()):
		return
	var claw := Claw.new()
	claw.node = node as Node3D
	claw.damageable = DamageableScript.find_on(node)
	var spread: float = Tune.data.jackal_claw_audio_voice_spread
	claw.pitch = 1.0 + _rng.randf_range(-spread, spread)
	# a fresh pack speaks up soon, but not in unison
	claw.snarl_left_s = _rng.randf_range(0.1, Tune.data.jackal_claw_audio_snarl_interval_s.x)
	var id: int = node.get_instance_id()
	_link(claw, node.swipe_tell_started, _on_tell.bind(claw))
	_link(claw, node.swipe_struck, _on_struck.bind(claw))
	_link(claw, node.parried, _on_parried.bind(claw))
	if claw.damageable != null:
		_link(claw, claw.damageable.damaged, _on_damaged.bind(claw))
		_link(claw, claw.damageable.died, _on_died.bind(claw))
	_link(claw, node.tree_exiting, _detach.bind(id))
	_claws[id] = claw


func _link(claw: Claw, sig: Signal, target: Callable) -> void:
	sig.connect(target)
	claw.links.append([sig, target])


func _detach(id: int) -> void:
	var claw: Claw = _claws.get(id)
	if claw == null:
		return
	for link: Array in claw.links:
		var sig: Signal = link[0]
		if sig.is_connected(link[1]):
			sig.disconnect(link[1])
	# the death cry outlives the body
	_silence(claw, [&"snarl", &"windup", &"swipe", &"pain", &"pain_weak"])
	_claws.erase(id)


func _try_snarl(claw: Claw) -> void:
	var gap: Vector2 = Tune.data.jackal_claw_audio_snarl_interval_s
	claw.snarl_left_s = _rng.randf_range(gap.x, gap.y)
	var node: ClawScript = claw.node
	if node.is_dead or node.get_state() != ClawScript.State.CHASE or not _in_earshot(node):
		return
	if active_count(&"snarl") >= Tune.data.jackal_claw_audio_max_snarls:
		claw.snarl_left_s = _rng.randf_range(0.3, 0.9)
		return
	_play(&"snarl", claw, Tune.data.jackal_claw_audio_snarl_db)


func _on_tell(_swipe_index: int, _duration_s: float, claw: Claw) -> void:
	_silence(claw, [&"snarl"])
	_play(&"windup", claw, Tune.data.jackal_claw_audio_windup_db)


func _on_struck(_swipe_index: int, hit_target: bool, claw: Claw) -> void:
	# a swipe parried on its own strike frame still reports a hit; `parried` already spoke for it
	if (claw.node as ClawScript).get_state() == ClawScript.State.STAGGERED:
		return
	if hit_target:
		_play(&"hit", claw, Tune.data.jackal_claw_audio_hit_db)
	else:
		_play(&"swipe", claw, Tune.data.jackal_claw_audio_swipe_db)


func _on_parried(_parrier: Node, _stagger_s: float, claw: Claw) -> void:
	_silence(claw, [&"windup", &"swipe", &"hit"])
	_play(&"parried", claw, Tune.data.jackal_claw_audio_parried_db)


func _on_damaged(_amount: float, _source: Node, is_weakpoint: bool, claw: Claw) -> void:
	if claw.damageable.health <= 0.0:
		return # `died` follows
	var upgrade: bool = is_weakpoint and not claw.last_pain_weak
	if _clock_s - claw.last_pain_s < Tune.data.jackal_claw_audio_pain_gap_s and not upgrade:
		return
	claw.last_pain_s = _clock_s
	claw.last_pain_weak = is_weakpoint
	_silence(claw, [&"snarl", &"pain", &"pain_weak"])
	if is_weakpoint:
		_play(&"pain_weak", claw, Tune.data.jackal_claw_audio_pain_weak_db)
	else:
		_play(&"pain", claw, Tune.data.jackal_claw_audio_pain_db)


func _on_died(_source: Node, _by_weakpoint: bool, claw: Claw) -> void:
	_silence(claw, [&"snarl", &"windup", &"swipe", &"hit", &"parried", &"pain", &"pain_weak"])
	_play(&"death", claw, Tune.data.jackal_claw_audio_death_db)


func _play(cue: StringName, claw: Claw, volume_db: float) -> void:
	var pool: Array[Voice] = _pools[cue]
	if pool.is_empty():
		return
	var voice: Voice = pool[0]
	for other: Voice in pool: # a free voice, else the one closest to finishing
		if other.end_s < voice.end_s:
			voice = other
	var takes: Array = _streams[cue]
	var take: int = _rng.randi_range(0, takes.size() - 1)
	if takes.size() > 1 and take == _last_take.get(cue, -1):
		take = (take + 1) % takes.size()
	_last_take[cue] = take

	var jitter: float = Tune.data.jackal_claw_audio_pitch_jitter
	var db_jitter: float = Tune.data.jackal_claw_audio_volume_jitter_db
	var player: AudioStreamPlayer3D = voice.player
	player.stream = takes[take]
	player.pitch_scale = claw.pitch * (1.0 + _rng.randf_range(-jitter, jitter))
	player.volume_db = volume_db + _rng.randf_range(-db_jitter, db_jitter)
	# up close, 3D gain would push past the cue's own level
	player.max_db = volume_db + db_jitter
	player.unit_size = Tune.data.jackal_claw_audio_unit_size_m
	player.max_distance = Tune.data.jackal_claw_audio_max_distance_m
	player.global_position = _mouth(claw.node)
	player.play()
	voice.claw = claw.node
	voice.end_s = _clock_s + player.stream.get_length() / player.pitch_scale
	sound_played.emit(cue, claw.node, player)


func _silence(claw: Claw, cues: Array[StringName]) -> void:
	for cue: StringName in cues:
		for voice: Voice in _pools[cue]:
			if voice.claw == claw.node and voice.end_s > _clock_s:
				voice.player.stop()
				voice.end_s = 0.0


func _new_voice(voice_name: String, bus: StringName) -> Voice:
	var voice := Voice.new()
	voice.player = AudioStreamPlayer3D.new()
	voice.player.name = voice_name
	voice.player.bus = bus
	voice.player.process_physics_priority = 100
	add_child(voice.player)
	return voice


func _mouth(claw: Node3D) -> Vector3:
	return claw.global_position + Vector3.UP * MOUTH_HEIGHT_M


func _in_earshot(claw: Node3D) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera == null \
		or camera.global_position.distance_to(claw.global_position) <= Tune.data.jackal_claw_audio_max_distance_m


## A fresh checkout may not have imported the WAVs yet (feel lane gotcha).
static func _load_wav(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	return AudioStreamWAV.load_from_file(path)
