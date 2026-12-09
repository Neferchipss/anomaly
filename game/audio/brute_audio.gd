class_name BruteAudio
extends Node
## The Brute's voice (#413): a heavy positional presence loop from spawn to death, the gatling's
## roaring fire loop for the length of a sweep, its wind-down, and the metal shatter of the feed drum.
## A child of `brute.tscn`: it listens to the Brute's own signals (`gatling_sweep_started`,
## `gatling_sweep_ended`, `drum_broken`, `died`) and never changes it. The spin-up whine is the
## Brute's own `SpinupWhine` (#375); this node starts the fire loop on the tick the sweep begins,
## right where the whine ends. Players are children of this node, so they travel with the Brute.
## Sounds come from `brute_sfx_synth.gd` (built once, cached).

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const SynthScript := preload("res://audio/sfx/brute/brute_sfx_synth.gd")

const BODY_LOCAL := Vector3(0.0, 2.0, 0.0)
const MUZZLE_LOCAL := Vector3(0.9, 2.45, -2.5)
const DRUM_LOCAL := Vector3(0.78, 3.05, -0.55)
const PANNING_STRENGTH := 1.25

## Emitted when a one-shot cue (`winddown`, `shatter`) or a loop starts. `cue` is a synth cue name.
signal sound_played(cue: StringName, player: AudioStreamPlayer3D)

var _brute: Node3D
var _presence: AudioStreamPlayer3D
var _fire: AudioStreamPlayer3D
var _winddown: AudioStreamPlayer3D
var _shatter: AudioStreamPlayer3D
var _pitch: float = 1.0
var _stopped: bool = false


func _ready() -> void:
	_brute = get_parent() as Node3D
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var spread: float = Tune.data.brute_audio_pitch_spread
	_pitch = 1.0 + rng.randf_range(-spread, spread)
	_presence = _new_player(&"presence", BODY_LOCAL, Tune.data.brute_audio_presence_db)
	_fire = _new_player(&"fire", MUZZLE_LOCAL, Tune.data.brute_audio_fire_db)
	_winddown = _new_player(&"winddown", MUZZLE_LOCAL, Tune.data.brute_audio_winddown_db)
	_shatter = _new_player(&"shatter", DRUM_LOCAL, Tune.data.brute_audio_shatter_db)
	if _brute != null:
		_brute.connect(&"gatling_sweep_started", _on_sweep_started)
		_brute.connect(&"gatling_sweep_ended", _on_sweep_ended)
		_brute.connect(&"drum_broken", _on_drum_broken)
		_brute.connect(&"died", _on_died)
		if bool(_brute.get(&"is_dead")):
			_stopped = true
	if not _stopped:
		_start(_presence)


func _exit_tree() -> void:
	_stop_all()


func is_presence_playing() -> bool:
	return _presence != null and _presence.playing


func is_fire_playing() -> bool:
	return _fire != null and _fire.playing


func get_player(cue: StringName) -> AudioStreamPlayer3D:
	match cue:
		&"presence":
			return _presence
		&"fire":
			return _fire
		&"winddown":
			return _winddown
		&"shatter":
			return _shatter
	return null


## Stub for the Stomp (#395 builds the move): the sound arrives in a later task.
func play_stomp() -> void:
	pass


## Stub for the Charge (#395 builds the move): the sound arrives in a later task.
func play_charge() -> void:
	pass


func _on_sweep_started(_duration_s: float) -> void:
	if _stopped:
		return
	_winddown.stop()
	_start(_fire)


func _on_sweep_ended() -> void:
	_fire.stop()
	if _stopped or bool(_brute.get(&"is_dead")):
		return # a dying Brute falls silent, no wind-down
	_start(_winddown)


func _on_drum_broken() -> void:
	if _stopped:
		return
	_fire.stop()
	_winddown.stop() # the shatter replaces the wind-down of the sweep it cancelled
	_start(_shatter)


func _on_died(_source: Node, _by_weakpoint: bool) -> void:
	_stop_all()


func _start(player: AudioStreamPlayer3D) -> void:
	player.pitch_scale = _pitch
	player.play()
	sound_played.emit(StringName(player.name.to_lower()), player)


func _stop_all() -> void:
	_stopped = true
	for player: AudioStreamPlayer3D in [_presence, _fire, _winddown, _shatter]:
		if player != null and player.playing:
			player.stop()


func _new_player(cue: StringName, local_pos: Vector3, volume_db: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = String(cue).capitalize()
	player.stream = SynthScript.get_stream(cue)
	player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	player.volume_db = volume_db
	# up close, 3D gain would push past the cue's own level
	player.max_db = volume_db
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.panning_strength = PANNING_STRENGTH
	player.unit_size = Tune.data.brute_audio_unit_size_m
	player.max_distance = Tune.data.brute_audio_max_distance_m
	player.position = local_pos
	add_child(player)
	return player
