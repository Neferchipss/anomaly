class_name PlayerMovementAudio
extends Node
## The player's own footsteps, jump, landing (#607, #886) and hurt sound (#845). Child of
## `Player`; it only reads the parent's `is_on_floor()` and `velocity` and never changes movement.
## All are recorded takes (`audio/sfx/player/`). A landing is soft on sand and scrap, hard on
## concrete and a clang on metal and grating.
## Steps: one per `player_footstep_stride_m` travelled on the ground, silent in the air and
## while an ability holds the player (`motion_locked`). The floor picks the surface: a group
## `surface_<name>` on the piece, else metal by name (`METAL_NAME_PREFIXES`), else the level's
## ground (`LEVEL_SURFACES`). Level 5 is factory grating, its named metal pieces included.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const MoveSfx := preload("res://audio/sfx/move_sfx.gd")

const METAL_GROUP := &"surface_metal"
## A floor piece whose name starts with one of these is metal (#1805).
const METAL_NAME_PREFIXES: Array[String] = ["Gantry", "Catwalk", "WestSpurCatwalk",
		"EastSpurCatwalk", "BridgeDeck", "BridgeX_", "BridgeZ_", "GalleryDeck"]
const SURFACES: Array[StringName] = [&"sand", &"concrete", &"scrap", &"metal", &"grating"]
const LEVEL_SURFACES: Dictionary = {
	"res://levels/level1/": &"sand",
	"res://levels/level2/": &"scrap",
	"res://levels/level3/": &"concrete",
	"res://levels/level4/": &"concrete",
	"res://levels/level5/": &"grating",
}
const TAKE_DIR := "res://audio/sfx/player"
const HURT_ID := &"sfx_player_hurt"
## Louder than the footsteps, level with the impacts (no `Tune` key: core file).
const HURT_DB: float = -6.0
## Damage over time hits every tick; one cry per this long.
const HURT_COOLDOWN_S: float = 0.25
const VOICES := 4

## `cue` is `&"step"`, `&"jump"` or `&"landing"`; `volume_db` is what the voice plays at.
signal sound_played(cue: StringName, volume_db: float, metal: bool)
## A recorded footstep or hurt take started: its sound id and the file's stream.
signal take_played(id: StringName, stream: AudioStream)
## The same for a jump or landing take (#886).
signal move_take_played(id: StringName, stream: AudioStream)

var _was_grounded: bool = true
var _travelled_m: float = 0.0
var _takes: Dictionary = {} # id -> Array[AudioStream]
var _picker := EnemySfxTakes.new()
var _hurt_voice: AudioStreamPlayer
var _hurt_wait_s: float = 0.0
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
	_hurt_voice = AudioStreamPlayer.new()
	_hurt_voice.bus = bus
	add_child(_hurt_voice)
	Events.player_damaged.connect(_on_player_damaged)
	Events.player_landed.connect(_on_player_landed)


## `Player` emits this in the same tick, before this node's own physics step.
func _on_player_landed(cause: StringName, _at: Vector3, _air_time_s: float) -> void:
	_grapple_arrival = cause == &"grapple"


func _physics_process(delta: float) -> void:
	var body := get_parent() as CharacterBody3D
	if body == null:
		return
	var locked: bool = bool(body.get(&"motion_locked"))
	var surface: StringName = _floor_surface(body)
	step(delta, body.is_on_floor(), body.velocity, _is_metallic(surface), locked, surface)


## One tick of the sound logic, with the body state passed in (the headless tests drive this).
## Returns the cues played this tick. With no `surface`, `metal` picks between metal and concrete.
func step(delta: float, grounded: bool, velocity: Vector3, metal: bool = false, locked: bool = false,
		surface: StringName = &"") -> Array[StringName]:
	var played: Array[StringName] = []
	var tune := Tune.data
	_hurt_wait_s = maxf(_hurt_wait_s - delta, 0.0)
	if surface == &"":
		surface = &"metal" if metal else &"concrete"
	metal = _is_metallic(surface)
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
				_play_take(&"landing", landing_id(surface), landing_db(fall), metal)
				played.append(&"landing")
			_travelled_m = 0.0
		var flat_speed: float = Vector2(velocity.x, velocity.z).length()
		if flat_speed >= tune.player_footstep_min_speed_mps:
			_travelled_m += flat_speed * delta
			if _travelled_m >= tune.player_footstep_stride_m:
				_travelled_m -= tune.player_footstep_stride_m
				var id := StringName("sfx_player_footstep_%s" % surface)
				var take: AudioStream = _pick(id)
				_play(&"step", take, tune.player_footstep_db, _picker.pitch(), metal)
				take_played.emit(id, take)
				played.append(&"step")
	elif _was_grounded and velocity.y > 0.5:
		_play_take(&"jump", &"sfx_player_jump", tune.player_footstep_jump_db, metal)
		played.append(&"jump")
	_last_vy = velocity.y if not grounded else 0.0
	_was_grounded = grounded
	return played


static func landing_id(surface: StringName) -> StringName:
	if _is_metallic(surface):
		return &"sfx_player_land_metal"
	return &"sfx_player_land_hard" if surface == &"concrete" else &"sfx_player_land_soft"


func _play_take(cue: StringName, id: StringName, volume_db: float, metal: bool) -> void:
	var take: AudioStream = MoveSfx.next(id)
	_play(cue, take, volume_db, MoveSfx.pitch(), metal)
	move_take_played.emit(id, take)


## Landing level for a fall of `fall_mps`: silent (-INF) under the minimum, rising to the hard level.
func landing_db(fall_mps: float) -> float:
	var tune := Tune.data
	if fall_mps < tune.player_footstep_land_min_mps:
		return -INF
	var t: float = clampf(inverse_lerp(tune.player_footstep_land_min_mps,
			tune.player_footstep_land_max_mps, fall_mps), 0.0, 1.0)
	return lerpf(tune.player_footstep_land_soft_db, tune.player_footstep_land_hard_db, t)


func _on_player_damaged(_amount: float, _health_left: float, _source: Node) -> void:
	if _hurt_wait_s > 0.0:
		return
	_hurt_wait_s = HURT_COOLDOWN_S
	var take: AudioStream = _pick(HURT_ID)
	sound_played.emit(&"hurt", HURT_DB, false)
	_hurt_voice.stream = take
	_hurt_voice.volume_db = HURT_DB
	_hurt_voice.pitch_scale = _picker.pitch()
	_hurt_voice.play()
	take_played.emit(HURT_ID, take)


## A random recorded take of `id`, never the same twice in a row. Takes load once.
func _pick(id: StringName) -> AudioStream:
	if not _takes.has(id):
		var found: Array = []
		for n: int in range(1, EnemySfxTakes.MAX_TAKES + 1):
			var stream: AudioStream = EnemySfxTakes._load("%s/%s_%02d.ogg" % [TAKE_DIR, id, n])
			if stream != null:
				found.append(stream)
		_takes[id] = found
	return _picker.pick(id, _takes[id])


## The surface under the body: a metal piece wins over any other floor contact.
func _floor_surface(body: CharacterBody3D) -> StringName:
	var surface: StringName = &"concrete"
	if not body.is_on_floor():
		return surface
	for i: int in body.get_slide_collision_count():
		var hit: KinematicCollision3D = body.get_slide_collision(i)
		if hit.get_normal().y <= 0.7:
			continue
		# a CSG floor is the collider itself; a baked arena's one body holds every floor as a shape
		var piece := hit.get_collider_shape() as Node
		var whole := hit.get_collider() as Node
		if piece == null or _named_surface(whole) != &"":
			piece = whole
		if piece == null:
			continue
		surface = surface_of_piece(piece)
		if _is_metallic(surface):
			return surface
	return surface


static func surface_of_piece(piece: Node) -> StringName:
	var level: StringName = _level_surface(piece)
	var named: StringName = _named_surface(piece)
	if named == &"":
		return level
	# Level 5's metal is the factory's grating
	if named == &"metal" and level == &"grating" and not piece.is_in_group(METAL_GROUP):
		return level
	return named


## What the piece says about itself: its `surface_<name>` group or a metal name; &"" if nothing.
static func _named_surface(piece: Node) -> StringName:
	if piece == null:
		return &""
	for surface: StringName in SURFACES:
		if piece.is_in_group(StringName("surface_%s" % surface)):
			return surface
	var piece_name := String(piece.name)
	if METAL_NAME_PREFIXES.any(func(prefix: String) -> bool: return piece_name.begins_with(prefix)):
		return &"metal"
	return &""


static func _level_surface(piece: Node) -> StringName:
	var node: Node = piece
	while node != null:
		for prefix: String in LEVEL_SURFACES:
			if node.scene_file_path.begins_with(prefix):
				return LEVEL_SURFACES[prefix]
		node = node.get_parent()
	return &"concrete"


static func _is_metallic(surface: StringName) -> bool:
	return surface == &"metal" or surface == &"grating"


func _play(cue: StringName, stream: AudioStream, volume_db: float, pitch: float, metal: bool) -> void:
	sound_played.emit(cue, volume_db, metal)
	if _voices.is_empty():
		return
	var voice: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.play()
