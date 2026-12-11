extends Node
## The Scrap Kite's voice and foley (#398). A child of the Kite (`scrap_kite.tscn`): it listens to
## the Kite's own signals (`tell_started`, `harpoon_thrown`, `harpoon_parried`, `core_destroyed`,
## `crashed`) and its `Damageable`, and never changes the Kite. Positional sounds on the `SFX` bus.
## - spawn: a looping creak of hinges and flapping sail, so the Kite is placed without looking up
## - `tell_started`: winch ratchet that speeds up over the tell and latches as the harpoon leaves
## - `harpoon_thrown`: whoosh that rides on the harpoon; a metal thud where it lands
## - `harpoon_parried`: the return whoosh; a loud clang when it rings the lift core
## - `core_destroyed`: sputtering core break; `crashed`: the landing
## - core break, crash or death: the creak stops
## - shot but not down: a short rattle (`pain`)
## Every sound is a recorded ElevenLabs take (#876): a random take, never the same twice in a row, pitch within +-3%.
## See `kb/references/scrap-kite-audio.md`.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const KiteScript := preload("res://enemies/scrap_kite/scrap_kite.gd")
const DamageableScript := preload("res://combat/damageable.gd")

## cue -> recorded sound id (`res://audio/sfx/enemies/<id>_NN.ogg`)
const SOUND_IDS := {
	&"circle": &"sfx_enemy_kite_circle_loop", &"tell": &"sfx_enemy_kite_tell_ratchet", &"throw": &"sfx_enemy_kite_throw",
	&"return": &"sfx_enemy_kite_return", &"impact": &"sfx_enemy_kite_impact", &"clang": &"sfx_enemy_kite_clang",
	&"core_break": &"sfx_enemy_kite_core_break", &"crash": &"sfx_enemy_kite_crash", &"pain": &"sfx_enemy_kite_pain",
}
const PAIN_DB := -4.0
## Pitch is never moved more than this by the per-sound jitter.
const MAX_JITTER := TakesScript.PITCH_JITTER
## A reflected harpoon this close to the Kite when it disappears has hit the core.
const CORE_REACH_M := 3.0

## `cue` is one of `circle`, `tell`, `throw`, `return` (the whoosh back after a parry), `impact`, `clang`,
## `core_break`, `crash`, `pain`.
signal sound_played(cue: StringName, player: AudioStreamPlayer3D)

var _kite: KiteScript
var _streams: Dictionary = {} # cue -> Array[AudioStream] (the takes)
var _takes := TakesScript.new()
var _players: Dictionary = {} # cue -> AudioStreamPlayer3D (one voice per cue, per Kite)
var _whooshes: Dictionary = {} # harpoon instance id -> AudioStreamPlayer3D
var _pitch: float = 1.0
var _circling: bool = false
var _ticking: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_kite = get_parent() as KiteScript
	if _kite == null:
		push_warning("ScrapKiteAudio must be a child of a Scrap Kite")
		return
	_rng.randomize()
	var spread: float = Tune.data.scrap_kite_audio_voice_spread
	_pitch = 1.0 + _rng.randf_range(-spread, spread)
	var bus: StringName = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	for cue: StringName in SOUND_IDS:
		# the circling creak is set to loop when it is loaded (the stream is shared by every Kite)
		_streams[cue] = TakesScript.load_takes(SOUND_IDS[cue], cue == &"circle")
		_players[cue] = _new_player(cue, bus)
	_kite.tell_started.connect(_on_tell_started)
	_kite.harpoon_thrown.connect(_on_harpoon_thrown)
	_kite.harpoon_parried.connect(_on_harpoon_parried)
	_kite.core_destroyed.connect(_on_core_destroyed)
	_kite.crashed.connect(_on_crashed)
	var damageable: Node = DamageableScript.find_on(_kite)
	if damageable != null:
		damageable.died.connect(_on_died)
		damageable.damaged.connect(_on_damaged)
	start_circle()


func _physics_process(_delta: float) -> void:
	if _kite == null:
		return
	var state: int = _kite.get_state()
	# a falling or dead Kite stops creaking; an attack that was cut short drops its ratchet
	if _circling and (_kite.is_dead or state == KiteScript.State.CRASH):
		stop_circle()
	if _ticking and state != KiteScript.State.STOP and state != KiteScript.State.WINDUP:
		stop_tell()


func is_circling() -> bool:
	return _circling


func is_ticking() -> bool:
	return _ticking


## The stream `cue` last played, else its first take.
func get_stream(cue: StringName) -> AudioStream:
	var player: AudioStreamPlayer3D = _players.get(cue)
	if player != null and player.stream != null:
		return player.stream
	var takes: Array = _streams.get(cue, [])
	return null if takes.is_empty() else takes[0]


## Every take of `cue`.
func get_takes(cue: StringName) -> Array:
	return _streams.get(cue, [])


func get_player(cue: StringName) -> AudioStreamPlayer3D:
	return _players.get(cue)


## The circling creak from a random point of its loop, so several Kites are not in step.
func start_circle() -> void:
	var player: AudioStreamPlayer3D = _players[&"circle"]
	_configure(player, &"circle", Tune.data.scrap_kite_audio_circle_db, 0.0)
	player.play(_rng.randf_range(0.0, player.stream.get_length()))
	_circling = true
	sound_played.emit(&"circle", player)


func stop_circle() -> void:
	_players[&"circle"].stop()
	_circling = false


func stop_tell() -> void:
	_players[&"tell"].stop()
	_ticking = false


func _on_tell_started(duration_s: float) -> void:
	_play(&"tell", Tune.data.scrap_kite_audio_tell_db, _kite.global_position, duration_s)
	_ticking = true


func _on_harpoon_thrown(harpoon: Node3D) -> void:
	stop_tell()
	_whoosh(harpoon, &"throw")
	var attack: Node = harpoon.get_node_or_null(^"Attack")
	if attack != null:
		attack.landed.connect(_on_harpoon_landed.bind(harpoon))
	harpoon.tree_exiting.connect(_on_harpoon_exiting.bind(harpoon))


func _on_harpoon_landed(_target: Node, harpoon: Node3D) -> void:
	if is_instance_valid(harpoon):
		_play(&"impact", Tune.data.scrap_kite_audio_impact_db, harpoon.global_position)


func _on_harpoon_parried(_by: Node) -> void:
	# the shot turns round: its first whoosh is cut, a higher one flies it back
	var harpoon: Node3D = _kite.harpoon as Node3D
	if harpoon != null and is_instance_valid(harpoon):
		_whoosh(harpoon, &"return")


func _on_harpoon_exiting(harpoon: Node3D) -> void:
	_whooshes.erase(harpoon.get_instance_id())
	if harpoon.get(&"reflected") != true:
		return
	if harpoon.global_position.distance_to(_kite.global_position) > CORE_REACH_M:
		return # it timed out or hit a wall on the way
	_play(&"clang", Tune.data.scrap_kite_audio_clang_db, harpoon.global_position)


func _on_core_destroyed(_source: Node) -> void:
	stop_circle()
	stop_tell()
	_play(&"core_break", Tune.data.scrap_kite_audio_core_break_db, _kite.global_position)


func _on_crashed(landing_point: Vector3, hurt_enemies: bool) -> void:
	stop_circle()
	var db: float = Tune.data.scrap_kite_audio_crash_db if hurt_enemies else Tune.data.scrap_kite_audio_crash_soft_db
	_play(&"crash", db, landing_point)


func _on_damaged(_amount: float, _source: Node, _is_weakpoint: bool) -> void:
	var damageable: Node = DamageableScript.find_on(_kite)
	if _kite.is_dead or (damageable != null and damageable.health <= 0.0):
		return # `died` follows
	if (_players[&"pain"] as AudioStreamPlayer3D).playing:
		return
	_play(&"pain", PAIN_DB, _kite.global_position)


func _on_died(_source: Node, _by_weakpoint: bool) -> void:
	stop_circle()
	stop_tell()


## One-shot on the cue's own voice, at `at`. `fit_s` > 0 stretches the take (by pitch) to last that long.
func _play(cue: StringName, volume_db: float, at: Vector3, fit_s: float = 0.0) -> void:
	var player: AudioStreamPlayer3D = _players[cue]
	var jitter: float = Tune.data.scrap_kite_audio_pitch_jitter
	_configure(player, cue, volume_db + _rng.randf_range(-1.0, 1.0) * Tune.data.scrap_kite_audio_volume_jitter_db,
		jitter, fit_s)
	player.global_position = at
	player.play()
	sound_played.emit(cue, player)


## The whoosh rides on the harpoon so it is heard travelling.
func _whoosh(harpoon: Node3D, cue: StringName) -> void:
	var old: Variant = _whooshes.get(harpoon.get_instance_id()) # may already be freed
	if is_instance_valid(old):
		(old as AudioStreamPlayer3D).queue_free()
	var player := AudioStreamPlayer3D.new()
	player.name = "KiteWhoosh"
	player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_configure(player, cue, Tune.data.scrap_kite_audio_throw_db, Tune.data.scrap_kite_audio_pitch_jitter)
	harpoon.add_child(player)
	player.play()
	player.finished.connect(player.queue_free)
	_whooshes[harpoon.get_instance_id()] = player
	sound_played.emit(cue, player)


## Picks a take of `cue` (never the same twice in a row) and sets level and pitch on `player`.
func _configure(player: AudioStreamPlayer3D, cue: StringName, volume_db: float, jitter: float, fit_s: float = 0.0) -> void:
	player.stream = _takes.pick(cue, _streams[cue])
	jitter = minf(jitter, MAX_JITTER)
	var stretch: float = 1.0
	if fit_s > 0.0:
		stretch = clampf(player.stream.get_length() / maxf(fit_s, 0.1), 0.5, 2.0)
	player.pitch_scale = _pitch * stretch * (1.0 + _rng.randf_range(-jitter, jitter))
	player.volume_db = volume_db
	# up close, 3D gain would push past the cue's own level
	player.max_db = volume_db
	player.unit_size = Tune.data.scrap_kite_audio_unit_size_m
	player.max_distance = Tune.data.scrap_kite_audio_max_distance_m


func _new_player(voice_name: StringName, bus: StringName) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = String(voice_name).capitalize().replace(" ", "")
	player.bus = bus
	add_child(player)
	return player

