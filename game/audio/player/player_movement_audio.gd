class_name PlayerMovementAudio
extends Node
## The player's own footsteps, jump clank and landing thump (#607). Child of `Player`; it only
## reads the parent's `is_on_floor()` and `velocity` and never changes movement.
## Steps: one per `player_footstep_stride_m` travelled on the ground, silent in the air and
## while an ability holds the player (`motion_locked`). Metal floors (collider in group
## `surface_metal`, or a floor piece named as in `METAL_NAME_PREFIXES`) use the metal set.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const SynthScript := preload("res://audio/player/player_sfx_synth.gd")

const METAL_GROUP := &"surface_metal"
## A floor piece whose name starts with one of these is metal (#1805).
const METAL_NAME_PREFIXES: Array[String] = ["Gantry", "Catwalk", "WestSpurCatwalk",
		"EastSpurCatwalk", "BridgeDeck", "BridgeX_", "BridgeZ_", "GalleryDeck"]
const VOICES := 4

## `cue` is `&"step"`, `&"jump"` or `&"landing"`; `volume_db` is what the voice plays at.
signal sound_played(cue: StringName, volume_db: float, metal: bool)

var _was_grounded: bool = true
var _travelled_m: float = 0.0
var _variant: int = 0
var _last_vy: float = 0.0
## Set by a grapple-flight landing (#702): the exit hop falls no faster than the silent threshold.
var _grapple_arrival: bool = false
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# after the Player's own physics step, so we see this tick's result
	process_physics_priority = 100
	_rng.randomize()
	var bus: StringName = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	for i: int in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = bus
		add_child(voice)
		_voices.append(voice)
	Events.player_landed.connect(_on_player_landed)


## `Player` emits this in the same tick, before this node's own physics step.
func _on_player_landed(cause: StringName, _at: Vector3, _air_time_s: float) -> void:
	_grapple_arrival = cause == &"grapple"


func _physics_process(delta: float) -> void:
	var body := get_parent() as CharacterBody3D
	if body == null:
		return
	var locked: bool = bool(body.get(&"motion_locked"))
	step(delta, body.is_on_floor(), body.velocity, _floor_is_metal(body), locked)


## One tick of the sound logic, with the body state passed in (the headless tests drive this).
## Returns the cues played this tick.
func step(delta: float, grounded: bool, velocity: Vector3, metal: bool = false, locked: bool = false) -> Array[StringName]:
	var played: Array[StringName] = []
	var tune := Tune.data
	if locked:
		# a grapple or dash owns the body: no steps, and no landing for the fall it ends
		_was_grounded = false
		_last_vy = 0.0
		return played
	if grounded:
		if not _was_grounded:
			var fall: float = -_last_vy
			if _grapple_arrival:
				# a perch landing is always heard, at least at the softest level
				fall = maxf(fall, tune.player_footstep_land_min_mps)
				_grapple_arrival = false
			if fall >= tune.player_footstep_land_min_mps:
				_play(&"landing", SynthScript.get_landing(), landing_db(fall), 1.0, metal)
				played.append(&"landing")
			_travelled_m = 0.0
		var flat_speed: float = Vector2(velocity.x, velocity.z).length()
		if flat_speed >= tune.player_footstep_min_speed_mps:
			_travelled_m += flat_speed * delta
			if _travelled_m >= tune.player_footstep_stride_m:
				_travelled_m -= tune.player_footstep_stride_m
				var jitter: float = tune.player_footstep_pitch_jitter
				_play(&"step", SynthScript.get_step(_variant, metal), tune.player_footstep_db,
						1.0 + _rng.randf_range(-jitter, jitter), metal)
				_variant = 1 - _variant
				played.append(&"step")
	elif _was_grounded and velocity.y > 0.5:
		_play(&"jump", SynthScript.get_jump(), tune.player_footstep_jump_db, 1.0, metal)
		played.append(&"jump")
	_last_vy = velocity.y if not grounded else 0.0
	_was_grounded = grounded
	return played


## Landing level for a fall of `fall_mps`: silent (-INF) under the minimum, rising to the hard level.
func landing_db(fall_mps: float) -> float:
	var tune := Tune.data
	if fall_mps < tune.player_footstep_land_min_mps:
		return -INF
	var t: float = clampf(inverse_lerp(tune.player_footstep_land_min_mps,
			tune.player_footstep_land_max_mps, fall_mps), 0.0, 1.0)
	return lerpf(tune.player_footstep_land_soft_db, tune.player_footstep_land_hard_db, t)


func _floor_is_metal(body: CharacterBody3D) -> bool:
	if not body.is_on_floor():
		return false
	for i: int in body.get_slide_collision_count():
		var hit: KinematicCollision3D = body.get_slide_collision(i)
		if hit.get_normal().y <= 0.7:
			continue
		# a CSG floor is the collider itself; a baked arena's one body holds every floor as a shape
		if _is_metal_piece(hit.get_collider()) or _is_metal_piece(hit.get_collider_shape()):
			return true
	return false


func _is_metal_piece(piece: Object) -> bool:
	var node := piece as Node
	if node == null:
		return false
	if node.is_in_group(METAL_GROUP):
		return true
	var piece_name := String(node.name)
	return METAL_NAME_PREFIXES.any(func(prefix: String) -> bool: return piece_name.begins_with(prefix))


func _play(cue: StringName, stream: AudioStreamWAV, volume_db: float, pitch: float, metal: bool) -> void:
	sound_played.emit(cue, volume_db, metal)
	if _voices.is_empty():
		return
	var voice: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.play()
