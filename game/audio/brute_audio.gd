class_name BruteAudio
extends Node
## The Brute's voice (#413): a heavy positional presence loop from spawn to death, the gatling's
## roaring fire loop for the length of a sweep, its wind-down, and the metal shatter of the feed drum.
## A child of `brute.tscn`: it listens to the Brute's own signals (`gatling_sweep_started`,
## `gatling_sweep_ended`, `drum_broken`, `died`) and never changes it. The spin-up whine is the
## Brute's own `SpinupWhine` (#375); this node starts the fire loop on the tick the sweep begins,
## right where the whine ends. Players are children of this node, so they travel with the Brute.
## The stomp, the Charge and the rear tank (#475) are heard too: stomp tell + landing, charge wind-up,
## run loop (stops on `charge_ended` or a stagger), wall crunch (only on `hit_wall`) and the tank blast.
## Sounds are baked WAVs (written by `audio/sfx/brute/bake.gd`), preloaded: nothing is synthesized in game.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
## Cue -> baked WAV: the one place to point at other files (the ElevenLabs pass, #732, swaps them here).
const STREAMS: Dictionary = {
	&"presence": preload("res://audio/sfx/brute/presence.wav"),
	&"fire": preload("res://audio/sfx/brute/fire.wav"),
	&"winddown": preload("res://audio/sfx/brute/winddown.wav"),
	&"shatter": preload("res://audio/sfx/brute/shatter.wav"),
	&"stomp_tell": preload("res://audio/sfx/brute/stomp_tell.wav"),
	&"stomp_land": preload("res://audio/sfx/brute/stomp_land.wav"),
	&"charge_windup": preload("res://audio/sfx/brute/charge_windup.wav"),
	&"charge_run": preload("res://audio/sfx/brute/charge_run.wav"),
	&"wall_hit": preload("res://audio/sfx/brute/wall_hit.wav"),
	&"tank_blast": preload("res://audio/sfx/brute/tank_blast.wav"),
}
## A WAV stores no loop settings: these cues repeat seamlessly and are set to loop in code.
const LOOPS: Array[StringName] = [&"presence", &"fire", &"charge_run"]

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
var _stomp_tell: AudioStreamPlayer3D
var _stomp_land: AudioStreamPlayer3D
var _charge_windup: AudioStreamPlayer3D
var _charge_run: AudioStreamPlayer3D
var _wall_hit: AudioStreamPlayer3D
var _tank_blast: AudioStreamPlayer3D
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
	_stomp_tell = _new_player(&"stomp_tell", BODY_LOCAL, Tune.data.brute_audio_stomp_tell_db)
	_stomp_land = _new_player(&"stomp_land", Vector3.ZERO, Tune.data.brute_audio_stomp_land_db)
	_charge_windup = _new_player(&"charge_windup", BODY_LOCAL, Tune.data.brute_audio_charge_windup_db)
	_charge_run = _new_player(&"charge_run", BODY_LOCAL, Tune.data.brute_audio_charge_run_db)
	_wall_hit = _new_player(&"wall_hit", Vector3(0.0, 1.5, -1.8), Tune.data.brute_audio_wall_hit_db)
	_tank_blast = _new_player(&"tank_blast", DRUM_LOCAL, Tune.data.brute_audio_tank_blast_db)
	if _brute != null:
		_brute.connect(&"stomp_tell_started", _on_stomp_tell_started)
		_brute.connect(&"stomp_landed", _on_stomp_landed)
		_brute.connect(&"charge_windup_started", _on_charge_windup_started)
		_brute.connect(&"charge_started", _on_charge_started)
		_brute.connect(&"charge_ended", _on_charge_ended)
		if _brute.has_signal(&"stagger_started"):
			_brute.connect(&"stagger_started", _on_stagger_started)
		_brute.connect(&"tank_detonated", _on_tank_detonated)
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
		&"stomp_tell":
			return _stomp_tell
		&"stomp_land":
			return _stomp_land
		&"charge_windup":
			return _charge_windup
		&"charge_run":
			return _charge_run
		&"wall_hit":
			return _wall_hit
		&"tank_blast":
			return _tank_blast
	return null


## The stomp tell then landing, for callers that drive the cues directly.
func play_stomp(duration_s: float = 0.0) -> void:
	_on_stomp_tell_started(duration_s if duration_s > 0.0 else Tune.data.brute_stomp_tell_s)


## The charge wind-up then the run loop (the loop ends on `charge_ended`).
func play_charge(duration_s: float = 0.0) -> void:
	_on_charge_windup_started(duration_s if duration_s > 0.0 else Tune.data.brute_charge_windup_s)


func is_charge_running() -> bool:
	return _charge_run != null and _charge_run.playing


## The tell lasts exactly `duration_s`: the stream is stretched (pitch) to fit the real tell.
func _on_stomp_tell_started(duration_s: float) -> void:
	if _stopped:
		return
	var len: float = _stomp_tell.stream.get_length()
	_start(_stomp_tell, len / maxf(duration_s, 0.1))


func _on_stomp_landed(_hit_target: bool) -> void:
	if _stopped:
		return
	_stomp_tell.stop()
	_start(_stomp_land)


func _on_charge_windup_started(duration_s: float) -> void:
	if _stopped:
		return
	_charge_run.stop()
	_start(_charge_windup, _charge_windup.stream.get_length() / maxf(duration_s, 0.1))


func _on_charge_started(_direction: Vector3) -> void:
	if _stopped:
		return
	_charge_windup.stop()
	_start(_charge_run)


func _on_charge_ended(hit_wall: bool, _distance_m: float) -> void:
	_charge_run.stop()
	_charge_windup.stop()
	if hit_wall and not _stopped:
		_start(_wall_hit)


## A stagger cuts the Charge short without `charge_ended` (#1601): the wind-up and run fall silent,
## with no wall crunch. `charge_ended` is not sent from here, so a wall hit never counts twice.
func _on_stagger_started(_duration_s: float, _extra_wp_mult: float) -> void:
	_charge_run.stop()
	_charge_windup.stop()


func _on_tank_detonated(_damage: float) -> void:
	if _stopped:
		return
	_start(_tank_blast)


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


func _start(player: AudioStreamPlayer3D, stretch: float = 1.0) -> void:
	player.pitch_scale = _pitch * stretch
	player.play()
	sound_played.emit(StringName(player.get_meta(&"cue", player.name.to_lower())), player)


func _stop_all() -> void:
	_stopped = true
	for player: AudioStreamPlayer3D in [_presence, _fire, _winddown, _shatter, _stomp_tell, _stomp_land,
			_charge_windup, _charge_run, _wall_hit, _tank_blast]:
		if player != null and player.playing:
			player.stop()


## The baked stream for `cue`, with its loop mode set (shared, so set once).
static func _stream_for(cue: StringName) -> AudioStreamWAV:
	var wav: AudioStreamWAV = STREAMS[cue]
	if cue in LOOPS and wav.loop_mode != AudioStreamWAV.LOOP_FORWARD:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / 2
	return wav


func _new_player(cue: StringName, local_pos: Vector3, volume_db: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = String(cue).capitalize().replace(" ", "")
	player.set_meta(&"cue", cue)
	player.stream = _stream_for(cue)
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
