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
## Walking footfalls, a clang-and-groan when shot and a collapse on death are heard too.
## Every sound is a recorded ElevenLabs take (#876): a random take, never the same twice in a row, pitch within +-3%
## (the per-Brute spread is on top). Nothing is synthesized in game.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
## Cue -> recorded sound id (`res://audio/sfx/enemies/<id>_NN.ogg`)
const SOUND_IDS: Dictionary = {
	&"presence": &"sfx_enemy_brute_presence_loop",
	&"fire": &"sfx_enemy_brute_fire_loop",
	&"winddown": &"sfx_enemy_brute_winddown",
	&"shatter": &"sfx_enemy_brute_shatter",
	&"stomp_tell": &"sfx_enemy_brute_stomp_tell",
	&"stomp_land": &"sfx_enemy_brute_stomp_land",
	&"charge_windup": &"sfx_enemy_brute_charge_windup",
	&"charge_run": &"sfx_enemy_brute_charge_run_loop",
	&"wall_hit": &"sfx_enemy_brute_wall_hit",
	&"tank_blast": &"sfx_enemy_brute_tank_blast",
	&"footstep": &"sfx_enemy_brute_footstep",
	&"pain": &"sfx_enemy_brute_pain",
	&"death": &"sfx_enemy_brute_death",
}
## These cues repeat seamlessly: their streams are set to loop when loaded.
const LOOPS: Array[StringName] = [&"presence", &"fire", &"charge_run"]
## Levels of the cues that have no `Tune` key (it is a core file).
const FOOTSTEP_DB := 0.0
const PAIN_DB := -2.0
const DEATH_DB := 4.0
## Walked distance between two footfalls.
const STRIDE_M := 2.4
const MIN_WALK_SPEED := 0.4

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
var _footstep: AudioStreamPlayer3D
var _pain: AudioStreamPlayer3D
var _death: AudioStreamPlayer3D
var _pitch: float = 1.0
var _stopped: bool = false
var _takes := TakesScript.new()
var _streams: Dictionary = {} # cue -> Array[AudioStream]
var _stride_left_m: float = STRIDE_M * 0.5
var _last_pos: Vector3 = Vector3.ZERO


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
	_footstep = _new_player(&"footstep", Vector3.ZERO, FOOTSTEP_DB, 2)
	_pain = _new_player(&"pain", BODY_LOCAL, PAIN_DB)
	_death = _new_player(&"death", BODY_LOCAL, DEATH_DB)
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
		_brute.connect(&"damaged", _on_damaged)
		_last_pos = _brute.global_position if _brute.is_inside_tree() else Vector3.ZERO
		if bool(_brute.get(&"is_dead")):
			_stopped = true
	if not _stopped:
		_start(_presence)


func _exit_tree() -> void:
	_stop_all()


func _physics_process(delta: float) -> void:
	if _brute == null or _stopped:
		return
	var here: Vector3 = _brute.global_position
	var moved: float = Vector2(here.x - _last_pos.x, here.z - _last_pos.z).length()
	_last_pos = here
	# only a walking Brute has feet on the ground: a charge has its own loop, a knock-back is not a step
	if int(_brute.get(&"_state")) != 0 or moved < MIN_WALK_SPEED * delta:
		return
	_stride_left_m -= moved
	if _stride_left_m <= 0.0:
		_stride_left_m = STRIDE_M
		_start(_footstep)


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
		&"footstep":
			return _footstep
		&"pain":
			return _pain
		&"death":
			return _death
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
	_start(_stomp_tell, duration_s)


func _on_stomp_landed(_hit_target: bool) -> void:
	if _stopped:
		return
	_stomp_tell.stop()
	_start(_stomp_land)


func _on_charge_windup_started(duration_s: float) -> void:
	if _stopped:
		return
	_charge_run.stop()
	_start(_charge_windup, duration_s)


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


## Armour clang and groan; not while one is still sounding, not once it is dying (`died` follows).
func _on_damaged(_amount: float, _source: Node, _is_weakpoint: bool) -> void:
	if _stopped or bool(_brute.get(&"is_dead")) or float(_brute.get(&"health")) <= 0.0 or _pain.playing:
		return
	_start(_pain)


func _on_died(_source: Node, _by_weakpoint: bool) -> void:
	_stop_all()
	_start(_death)


## Plays a random take of the player's cue. `fit_s` > 0 stretches it (by pitch) to last that long.
func _start(player: AudioStreamPlayer3D, fit_s: float = 0.0) -> void:
	var cue: StringName = player.get_meta(&"cue")
	player.stream = _takes.pick(cue, _streams[cue])
	var stretch: float = 1.0
	if fit_s > 0.0:
		stretch = player.stream.get_length() / maxf(fit_s, 0.1)
	player.pitch_scale = _pitch * stretch * _takes.pitch()
	player.play()
	sound_played.emit(cue, player)


func _stop_all() -> void:
	_stopped = true
	for player: AudioStreamPlayer3D in [_presence, _fire, _winddown, _shatter, _stomp_tell, _stomp_land,
			_charge_windup, _charge_run, _wall_hit, _tank_blast, _footstep, _pain]:
		if player != null and player.playing:
			player.stop()


func _new_player(cue: StringName, local_pos: Vector3, volume_db: float, polyphony: int = 1) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = String(cue).capitalize().replace(" ", "")
	player.set_meta(&"cue", cue)
	_streams[cue] = TakesScript.load_takes(SOUND_IDS[cue], cue in LOOPS)
	player.stream = _streams[cue][0] if not _streams[cue].is_empty() else null
	player.max_polyphony = polyphony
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
