extends Node3D
## The Jackal Pouncer's entrance (#2021), 2 s: it coils on a ledge with its bottles filling with light,
## leaps at the lens and stops a hand away. `hero.res` (baked by `hero_bake.gd`) drives everything and holds
## its last pose; this only builds what it moves (the real Pouncer visual, the ledge, the dust, the voices).
## `plate_at` (metadata) is the second its name slams in. Plays by itself; the Pouncer ends at the origin
## facing -Z.

const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const Sculpt := preload("res://enemies/jackal_pouncer/hero_sculpt.gd")
const COMIC: Shader = preload("res://shaders/comic/spatial_comic_surface.gdshader")

const SOUND_IDS := {
	&"hiss": &"sfx_enemy_pouncer_hiss_loop",
	&"whistle": &"sfx_enemy_pouncer_whistle",
	&"whoosh": &"sfx_enemy_pouncer_whoosh",
	&"landing": &"sfx_enemy_pouncer_landing",
}
## The whistle is pitched to end as it leaves the ledge.
const WHISTLE_S := 0.94
const LEDGE_TOP_M := 1.55

const INK := Color("#141012")
const STONE := Color("#6b5348")
const RUST := Color("#7a2e2a")
const DUST := Color("#b89c7c")
const GRIT := Color("#57433a")

## Keyed by `hero`: 0 = the back arms' claws as built, 1 = turned forward beside the head.
@export var claws_forward: float = 0.0
## Keyed by `hero`: 0 = mouth shut, 1 = open with the teeth showing.
@export var jaw_open: float = 0.0

@onready var _visual: JackalPouncerVisual = $Enemy/Visual
@onready var _player: AnimationPlayer = $AnimationPlayer
@onready var _camera: Camera3D = $Shot

var _voices: Dictionary = {} # cue -> AudioStreamPlayer3D
var _sculpt: Sculpt


func _ready() -> void:
	# The name `hero`'s track paths use (the loaded glb's root gets a generated one).
	_visual.get_node("RigRoot/Model").get_child(0).name = "Rig"
	# The clip owns the bones; nothing here may hurt or be hit.
	_visual.get_animation_tree().active = false
	for area: Node in _visual.find_children("*", "CollisionObject3D", true, false):
		(area as CollisionObject3D).collision_layer = 0
		(area as CollisionObject3D).collision_mask = 0
	_sculpt = Sculpt.new(_visual)
	_build_ledge()
	_build_dust()
	for cue: StringName in SOUND_IDS:
		var voice := AudioStreamPlayer3D.new()
		voice.name = "Voice_%s" % cue
		voice.bus = &"SFX"
		voice.unit_size = 8.0
		$Enemy.add_child(voice)
		_voices[cue] = voice
	if get_viewport().find_world_3d().environment == null:
		_build_stage()
		_camera.make_current()
	_player.play(&"hero")
	_player.advance(0.0)


func _process(_delta: float) -> void:
	_sculpt.apply(claws_forward, jaw_open)


## Method track of `hero`.
func play_sound(cue: StringName) -> void:
	var voice: AudioStreamPlayer3D = _voices.get(cue)
	var takes: Array = TakesScript.load_takes(SOUND_IDS.get(cue, &""))
	if voice == null or takes.is_empty():
		return
	voice.stream = takes[0]
	voice.pitch_scale = voice.stream.get_length() / WHISTLE_S if cue == &"whistle" else 1.0
	voice.volume_db = -9.0 if cue == &"hiss" else 0.0
	if cue == &"whoosh" and _voices.has(&"hiss"):
		(_voices[&"hiss"] as AudioStreamPlayer3D).stop()
	voice.play()


## A broken slab on a rusted base: its top is where the Pouncer perches.
func _build_ledge() -> void:
	var props: Node3D = $Props
	_box(props, "LedgeBase", Vector3(2.3, LEDGE_TOP_M - 0.22, 0.9), Vector3(0.0, (LEDGE_TOP_M - 0.22) * 0.5, 2.55), STONE)
	_box(props, "LedgeSlab", Vector3(2.8, 0.22, 1.3), Vector3(0.0, LEDGE_TOP_M - 0.11, 2.45), STONE.lightened(0.12))
	_box(props, "LedgeLip", Vector3(2.82, 0.07, 0.08), Vector3(0.0, LEDGE_TOP_M - 0.2, 1.8), RUST)
	for i: int in 4:
		var bar: MeshInstance3D = _box(props, "Rebar%d" % i, Vector3(0.035, 0.45, 0.035),
			Vector3(-1.2 + 0.78 * float(i), LEDGE_TOP_M - 0.35, 1.82), RUST.darkened(0.3))
		bar.rotation = Vector3(0.5, 0.0, 0.35 if i % 2 == 0 else -0.25)
	for i: int in 5:
		var rock: MeshInstance3D = _box(props, "Rubble%d" % i, Vector3.ONE * (0.16 + 0.05 * float(i % 3)),
			Vector3(-1.5 + 0.72 * float(i), 0.09, 1.75 + 0.12 * float(i % 2)), STONE.darkened(0.2))
		rock.rotation = Vector3(0.4 * float(i), 0.9 * float(i), 0.3)


## The puffs `hero` throws: grit off the ledge, dust where it lands.
func _build_dust() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 9
	sphere.rings = 5
	for i: int in 6 + 14:
		var grit: bool = i < 6
		var puff := MeshInstance3D.new()
		puff.name = "Grit%d" % i if grit else "Dust%d" % (i - 6)
		puff.mesh = sphere
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = GRIT if grit else (DUST if i % 2 == 0 else DUST.darkened(0.18))
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.visible = false
		$Props.add_child(puff)


func _box(parent: Node3D, node_name: String, size: Vector3, at: Vector3, colour: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := ShaderMaterial.new()
	mat.shader = COMIC
	mat.set_shader_parameter(&"albedo_color", colour)
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	parent.add_child(node)
	return node


## Opened on its own (no level around it): a floor, a wall behind, sun and sky.
func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#c98a5e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8c6f73")
	env.ambient_light_energy = 0.8
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(150.0), 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	_box($Props, "Floor", Vector3(16.0, 0.2, 16.0), Vector3(0.0, -0.1, 0.0), Color("#8a6a52"))
	_box($Props, "BackWall", Vector3(14.0, 3.6, 0.3), Vector3(0.0, 1.8, 5.2), Color("#4b2c30"))
