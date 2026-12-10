extends Node
## The Jackal Pouncer's voice (#383). Add `jackal_pouncer_audio.tscn` once to a level: it finds every
## Pouncer, now or spawned later, and listens to `tell_started`, `leap_started`, `landed`, `parried`,
## `bottle_burst` and its `Damageable`'s `died`. It never changes the enemy's behaviour, but it takes
## over two sounds the Pouncer made itself: the placeholder crouch whistle (muted here) and the generic
## presence loop (stopped here), so each cue is heard once.
## Positional voices from fixed pools on the `SFX` bus; the whistle starts inside the `tell_started` call,
## the same tick as the cyan tell, and is exactly as long as the tell.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const PouncerScript := preload("res://enemies/jackal_pouncer/jackal_pouncer.gd")
const DamageableScript := preload("res://combat/damageable.gd")

## Baked cues (#786): the one place that names the files, so the sound pass (#732) swaps them in one edit.
## Nothing here is synthesized while playing; rebake with `res://audio/sfx/jackal_pouncer/bake.gd`.
const HISS_STREAM: AudioStreamWAV = preload("res://audio/sfx/jackal_pouncer/hiss.wav")
const CUE_STREAMS: Dictionary = {
	&"chime": preload("res://audio/sfx/jackal_pouncer/chime.wav"),
	&"whoosh": preload("res://audio/sfx/jackal_pouncer/whoosh.wav"),
	&"landing": preload("res://audio/sfx/jackal_pouncer/landing.wav"),
	&"parried": preload("res://audio/sfx/jackal_pouncer/yelp.wav"),
	&"burst": preload("res://audio/sfx/jackal_pouncer/bottle_burst.wav"),
	&"death": preload("res://audio/sfx/jackal_pouncer/death.wav"),
}
## Whistles baked for three tell lengths (seconds); a tell plays the nearest one.
const WHISTLE_STREAMS: Array[Array] = [
	[0.5, preload("res://audio/sfx/jackal_pouncer/whistle_short.wav")],
	[0.7, preload("res://audio/sfx/jackal_pouncer/whistle_normal.wav")],
	[1.0, preload("res://audio/sfx/jackal_pouncer/whistle_long.wav")],
]

const POUNCER_GROUP := &"jackal_pouncer"
const BODY_HEIGHT_M := 1.2
const LOOP_FADE_S := 0.15
const SILENT_DB := -60.0
## Voices per one-shot cue.
const POOL_SIZES := {
	&"whistle": 3, &"chime": 3, &"whoosh": 3, &"landing": 3, &"parried": 2, &"burst": 4, &"death": 3,
}

signal sound_played(cue: StringName, pouncer: Node, player: AudioStreamPlayer3D)

var _hiss: AudioStreamWAV
var _streams: Dictionary = {} # cue -> AudioStreamWAV (everything but the whistle)
var _pools: Dictionary = {} # cue -> Array[Voice]
var _loops: Array[Loop] = []
var _pouncers: Dictionary = {} # instance id -> Pounce
var _clock_s: float = 0.0
var _rng := RandomNumberGenerator.new()


class Voice:
	var player: AudioStreamPlayer3D
	var pouncer: Node3D
	var end_s: float = 0.0


class Loop:
	var player: AudioStreamPlayer3D
	var target: Pounce
	var gain: float = 0.0


class Pounce:
	var node: Node3D
	var damageable: Node
	var pitch: float = 1.0
	## [signal, callable] pairs to undo on detach
	var links: Array[Array] = []


func _ready() -> void:
	# after the enemies in the same physics tick, so 3D players start on the tick that asked
	process_physics_priority = 100
	_rng.randomize()
	var bus: StringName = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_hiss = HISS_STREAM
	_streams = CUE_STREAMS
	for cue: StringName in POOL_SIZES:
		var pool: Array[Voice] = []
		for i: int in POOL_SIZES[cue]:
			pool.append(_new_voice("%s%d" % [cue, i], bus))
		_pools[cue] = pool
	for i: int in Tune.data.jackal_pouncer_audio_max_idle_loops:
		var loop := Loop.new()
		loop.player = _new_player("hiss%d" % i, bus)
		loop.player.stream = _hiss
		_loops.append(loop)
	get_tree().node_added.connect(_on_node_added)
	for node: Node in get_tree().get_nodes_in_group(POUNCER_GROUP):
		_on_node_added(node)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)
	for id: int in _pouncers.keys():
		_detach(id)


func _physics_process(delta: float) -> void:
	step(delta)


## Advances the voice clock, keeps voices on their Pouncer, drops a whistle whose crouch was cut short
## and hands the idle hiss to the nearest circling Pouncers.
func step(dt: float) -> void:
	_clock_s += dt
	for cue: StringName in _pools:
		for voice: Voice in _pools[cue]:
			if voice.end_s > _clock_s and is_instance_valid(voice.pouncer) and voice.pouncer.is_inside_tree():
				voice.player.global_position = _body(voice.pouncer)
	for voice: Voice in _pools[&"whistle"]:
		if voice.end_s > _clock_s and _whistle_cut_short(voice):
			_stop_voice(voice)
	_update_loops(dt)


## Voices of `cue` still sounding.
func active_count(cue: StringName) -> int:
	var count: int = 0
	for voice: Voice in _pools.get(cue, []):
		if voice.end_s > _clock_s:
			count += 1
	return count


## Circling hisses audible right now (fading out ones don't count).
func active_loop_count() -> int:
	var count: int = 0
	for loop: Loop in _loops:
		if loop.target != null:
			count += 1
	return count


func tracked_count() -> int:
	return _pouncers.size()


func get_hiss_stream() -> AudioStreamWAV:
	return _hiss


func get_stream(cue: StringName) -> AudioStreamWAV:
	return _streams.get(cue)


## The baked whistle whose length is nearest a tell of `duration_s`.
func get_whistle_stream(duration_s: float) -> AudioStreamWAV:
	var best: Array = WHISTLE_STREAMS[0]
	for entry: Array in WHISTLE_STREAMS:
		if absf(entry[0] - duration_s) < absf(best[0] - duration_s):
			best = entry
	return best[1]


func _on_node_added(node: Node) -> void:
	if not is_instance_of(node, PouncerScript) or _pouncers.has(node.get_instance_id()):
		return
	var pounce := Pounce.new()
	pounce.node = node as Node3D
	pounce.damageable = DamageableScript.find_on(node)
	var spread: float = Tune.data.jackal_pouncer_audio_voice_spread
	pounce.pitch = 1.0 + _rng.randf_range(-spread, spread)
	var id: int = node.get_instance_id()
	_link(pounce, node.tell_started, _on_tell.bind(pounce))
	_link(pounce, node.leap_started, _on_leap.bind(pounce))
	_link(pounce, node.parry_chime, _on_chime.bind(pounce))
	_link(pounce, node.landed, _on_landed.bind(pounce))
	_link(pounce, node.parried, _on_parried.bind(pounce))
	_link(pounce, node.bottle_burst, _on_bottle_burst.bind(pounce))
	if pounce.damageable != null:
		_link(pounce, pounce.damageable.died, _on_died.bind(pounce))
	_link(pounce, node.tree_exiting, _detach.bind(id))
	_pouncers[id] = pounce
	# the Pouncer builds its stock sounds in its own `_ready`, which runs after `node_added`
	_silence_stock_audio.call_deferred(pounce)


func _link(pounce: Pounce, sig: Signal, target: Callable) -> void:
	sig.connect(target)
	pounce.links.append([sig, target])


func _detach(id: int) -> void:
	var pounce: Pounce = _pouncers.get(id)
	if pounce == null:
		return
	for link: Array in pounce.links:
		var sig: Signal = link[0]
		if sig.is_connected(link[1]):
			sig.disconnect(link[1])
	_silence(pounce, [&"whistle", &"whoosh", &"landing", &"parried", &"burst"])
	_release_loop(pounce, true)
	_pouncers.erase(id)


## Mutes the placeholder crouch whistle and stops the generic presence loop: both are ours now.
func _silence_stock_audio(pounce: Pounce) -> void:
	if not is_instance_valid(pounce.node) or not _pouncers.has(pounce.node.get_instance_id()):
		return
	var whistle := pounce.node.get_node_or_null("Whistle") as AudioStreamPlayer3D
	if whistle != null:
		whistle.volume_db = -80.0
	if pounce.node.has_method(&"stop_presence_audio"):
		pounce.node.call(&"stop_presence_audio")


func _on_tell(duration_s: float, pounce: Pounce) -> void:
	_play(&"whistle", pounce, Tune.data.jackal_pouncer_audio_whistle_db, get_whistle_stream(duration_s))


func _on_leap(_landing_point: Vector3, pounce: Pounce) -> void:
	_play(&"whoosh", pounce, Tune.data.jackal_pouncer_audio_whoosh_db)


## The thwip and parry chime, just before contact: the cue the parry is timed by.
func _on_chime(_contact_in_s: float, pounce: Pounce) -> void:
	_play(&"chime", pounce, Tune.data.jackal_pouncer_audio_whistle_db)


func _on_landed(pounce: Pounce) -> void:
	_silence(pounce, [&"whoosh"])
	_play(&"landing", pounce, Tune.data.jackal_pouncer_audio_landing_db)


func _on_parried(_parrier: Node, _stagger_s: float, pounce: Pounce) -> void:
	_silence(pounce, [&"whistle", &"chime", &"whoosh"])
	_play(&"parried", pounce, Tune.data.jackal_pouncer_audio_parried_db)


func _on_bottle_burst(_weakpoint_id: StringName, pounce: Pounce) -> void:
	_silence(pounce, [&"whistle", &"whoosh"])
	_play(&"burst", pounce, Tune.data.jackal_pouncer_audio_burst_db)


func _on_died(_source: Node, _by_weakpoint: bool, pounce: Pounce) -> void:
	_silence(pounce, [&"whistle", &"whoosh"])
	_release_loop(pounce, true)
	_play(&"death", pounce, Tune.data.jackal_pouncer_audio_death_db)


## True when the Pouncer that owns this whistle is no longer crouching (stagger, knockback, death).
func _whistle_cut_short(voice: Voice) -> bool:
	var node := voice.pouncer as PouncerScript
	if node == null or not is_instance_valid(node) or node.is_dead:
		return true
	var state: PouncerScript.State = node.get_state()
	return state != PouncerScript.State.CROUCH and state != PouncerScript.State.LEAP


func _update_loops(dt: float) -> void:
	var listener: Vector3 = _listener_position()
	var reach: float = Tune.data.jackal_pouncer_audio_max_distance_m
	var wanted: Array[Pounce] = []
	var ranked: Array[Array] = []
	for pounce: Pounce in _pouncers.values():
		var node := pounce.node as PouncerScript
		if node.is_dead or node.get_state() != PouncerScript.State.ORBIT:
			continue
		var dist: float = listener.distance_to(node.global_position)
		if dist <= reach:
			ranked.append([dist, pounce])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i: int in mini(ranked.size(), _loops.size()):
		wanted.append(ranked[i][1])
	# a voice whose Pouncer stopped circling or lost its place fades out and is freed for the next
	for loop: Loop in _loops:
		if loop.target != null and not wanted.has(loop.target):
			loop.target = null
	for pounce: Pounce in wanted:
		if _loop_of(pounce) == null:
			var free: Loop = _free_loop()
			if free != null:
				_start_loop(free, pounce)
	for loop: Loop in _loops:
		var goal: float = 1.0 if loop.target != null else 0.0
		loop.gain = move_toward(loop.gain, goal, dt / LOOP_FADE_S)
		if loop.target != null:
			loop.player.global_position = _body(loop.target.node)
		if loop.gain <= 0.0 and loop.player.playing:
			loop.player.stop()
		elif loop.gain > 0.0:
			loop.player.volume_db = Tune.data.jackal_pouncer_audio_idle_db + linear_to_db(loop.gain)


func _loop_of(pounce: Pounce) -> Loop:
	for loop: Loop in _loops:
		if loop.target == pounce:
			return loop
	return null


## A voice with no Pouncer, preferring one already silent.
func _free_loop() -> Loop:
	var best: Loop = null
	for loop: Loop in _loops:
		if loop.target == null and (best == null or loop.gain < best.gain):
			best = loop
	return best


func _start_loop(loop: Loop, pounce: Pounce) -> void:
	loop.target = pounce
	var player: AudioStreamPlayer3D = loop.player
	player.pitch_scale = pounce.pitch
	player.max_db = Tune.data.jackal_pouncer_audio_idle_db
	player.unit_size = Tune.data.jackal_pouncer_audio_unit_size_m
	player.max_distance = Tune.data.jackal_pouncer_audio_max_distance_m
	player.global_position = _body(pounce.node)
	if not player.playing:
		# desynchronise two hisses on the same take
		player.volume_db = SILENT_DB
		player.play(_rng.randf() * _hiss.get_length())


func _release_loop(pounce: Pounce, immediately: bool) -> void:
	for loop: Loop in _loops:
		if loop.target == pounce:
			loop.target = null
			if immediately:
				loop.gain = 0.0
				loop.player.stop()


func _play(cue: StringName, pounce: Pounce, volume_db: float, stream: AudioStreamWAV = null) -> void:
	var pool: Array[Voice] = _pools[cue]
	var voice: Voice = pool[0]
	for other: Voice in pool: # a free voice, else the one closest to finishing
		if other.end_s < voice.end_s:
			voice = other
	var jitter: float = Tune.data.jackal_pouncer_audio_pitch_jitter
	var db_jitter: float = Tune.data.jackal_pouncer_audio_volume_jitter_db
	var player: AudioStreamPlayer3D = voice.player
	player.stream = stream if stream != null else _streams[cue]
	# the whistle's pitch is the countdown to take-off: keep it exact, vary only the voice
	player.pitch_scale = pounce.pitch if cue == &"whistle" else pounce.pitch * (1.0 + _rng.randf_range(-jitter, jitter))
	player.volume_db = volume_db + _rng.randf_range(-db_jitter, db_jitter)
	# up close, 3D gain would push past the cue's own level
	player.max_db = volume_db + db_jitter
	player.unit_size = Tune.data.jackal_pouncer_audio_unit_size_m
	player.max_distance = Tune.data.jackal_pouncer_audio_max_distance_m
	player.global_position = _body(pounce.node)
	player.play()
	voice.pouncer = pounce.node
	voice.end_s = _clock_s + player.stream.get_length() / player.pitch_scale
	sound_played.emit(cue, pounce.node, player)


func _silence(pounce: Pounce, cues: Array[StringName]) -> void:
	for cue: StringName in cues:
		for voice: Voice in _pools[cue]:
			if voice.pouncer == pounce.node and voice.end_s > _clock_s:
				_stop_voice(voice)


func _stop_voice(voice: Voice) -> void:
	voice.player.stop()
	voice.end_s = 0.0


func _new_voice(voice_name: String, bus: StringName) -> Voice:
	var voice := Voice.new()
	voice.player = _new_player(voice_name, bus)
	return voice


func _new_player(player_name: String, bus: StringName) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = player_name
	player.bus = bus
	player.process_physics_priority = 100
	add_child(player)
	return player


func _body(pouncer: Node3D) -> Vector3:
	return pouncer.global_position + Vector3.UP * BODY_HEIGHT_M


func _listener_position() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		return camera.global_position
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	return player.global_position if player != null else Vector3.ZERO
