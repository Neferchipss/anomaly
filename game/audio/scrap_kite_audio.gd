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
## See `kb/references/scrap-kite-audio.md`.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const SynthScript := preload("res://audio/sfx/scrap_kite/scrap_kite_sfx_synth.gd")
const KiteScript := preload("res://enemies/scrap_kite/scrap_kite.gd")
const DamageableScript := preload("res://combat/damageable.gd")

const SFX_DIR := "res://audio/sfx/scrap_kite"
## A reflected harpoon this close to the Kite when it disappears has hit the core.
const CORE_REACH_M := 3.0

## `cue` is one of `circle`, `tell`, `throw`, `return` (the throw whoosh again, on the way back
## after a parry), `impact`, `clang`, `core_break`, `crash`.
signal sound_played(cue: StringName, player: AudioStreamPlayer3D)

var _kite: KiteScript
var _streams: Dictionary = {} # cue -> AudioStream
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
	for cue: StringName in SynthScript.CUES:
		_streams[cue] = _load_wav("%s/%s.wav" % [SFX_DIR, cue])
		_players[cue] = _new_player(cue, bus)
	# the loaded stream is shared by every Kite: make sure it loops
	var loop: AudioStreamWAV = _streams[&"circle"] as AudioStreamWAV
	if loop != null:
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = int(loop.get_length() * float(loop.mix_rate))
	_kite.tell_started.connect(_on_tell_started)
	_kite.harpoon_thrown.connect(_on_harpoon_thrown)
	_kite.harpoon_parried.connect(_on_harpoon_parried)
	_kite.core_destroyed.connect(_on_core_destroyed)
	_kite.crashed.connect(_on_crashed)
	var damageable: Node = DamageableScript.find_on(_kite)
	if damageable != null:
		damageable.died.connect(_on_died)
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


func get_stream(cue: StringName) -> AudioStream:
	return _streams.get(cue)


func get_player(cue: StringName) -> AudioStreamPlayer3D:
	return _players.get(cue)


## The circling creak from a random point of its loop, so several Kites are not in step.
func start_circle() -> void:
	var player: AudioStreamPlayer3D = _players[&"circle"]
	_configure(player, _streams[&"circle"], Tune.data.scrap_kite_audio_circle_db, 0.0)
	player.play(_rng.randf_range(0.0, _streams[&"circle"].get_length()))
	_circling = true
	sound_played.emit(&"circle", player)


func stop_circle() -> void:
	_players[&"circle"].stop()
	_circling = false


func stop_tell() -> void:
	_players[&"tell"].stop()
	_ticking = false


func _on_tell_started(duration_s: float) -> void:
	var stretch: float = clampf(SynthScript.TELL_S / maxf(duration_s, 0.1), 0.5, 2.0)
	_play(&"tell", Tune.data.scrap_kite_audio_tell_db, _kite.global_position, stretch)
	_ticking = true


func _on_harpoon_thrown(harpoon: Node3D) -> void:
	stop_tell()
	_whoosh(harpoon, &"throw", 1.0)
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
		_whoosh(harpoon, &"return", 1.3)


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


func _on_died(_source: Node, _by_weakpoint: bool) -> void:
	stop_circle()
	stop_tell()


## One-shot on the cue's own voice, at `at`. `stretch` scales the pitch on top of the Kite's.
func _play(cue: StringName, volume_db: float, at: Vector3, stretch: float = 1.0) -> void:
	var player: AudioStreamPlayer3D = _players[cue]
	var jitter: float = Tune.data.scrap_kite_audio_pitch_jitter
	_configure(player, _streams[cue], volume_db + _rng.randf_range(-1.0, 1.0) * Tune.data.scrap_kite_audio_volume_jitter_db,
		jitter, stretch)
	player.global_position = at
	player.play()
	sound_played.emit(cue, player)


## The whoosh rides on the harpoon so it is heard travelling.
func _whoosh(harpoon: Node3D, cue: StringName, stretch: float) -> void:
	var old: Variant = _whooshes.get(harpoon.get_instance_id()) # may already be freed
	if is_instance_valid(old):
		(old as AudioStreamPlayer3D).queue_free()
	var player := AudioStreamPlayer3D.new()
	player.name = "KiteWhoosh"
	player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_configure(player, _streams[&"throw"], Tune.data.scrap_kite_audio_throw_db, Tune.data.scrap_kite_audio_pitch_jitter, stretch)
	harpoon.add_child(player)
	player.play()
	player.finished.connect(player.queue_free)
	_whooshes[harpoon.get_instance_id()] = player
	sound_played.emit(cue, player)


func _configure(player: AudioStreamPlayer3D, stream: AudioStream, volume_db: float, jitter: float, stretch: float = 1.0) -> void:
	player.stream = stream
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


## A fresh checkout may not have imported the WAVs yet (feel lane gotcha).
static func _load_wav(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	return AudioStreamWAV.load_from_file(path)
