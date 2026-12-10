extends Node3D
## Dev only (#532 proof): the real player is blast-launched from the middle of a pack of Jackal Claws
## and Pouncers; landing triggers Comet, which knocks down the fodder within 4 m (a Brute and a Claw
## 6 m out are untouched). Prints the physics frame of the landing so shots can be timed.

const CLAW_SCENE := "res://enemies/jackal_claw/jackal_claw.tscn"
const POUNCER_SCENE := "res://enemies/jackal_pouncer/jackal_pouncer.tscn"
const BRUTE_SCENE := "res://enemies/brute/brute.tscn"
const PLAYER_SCENE := "res://player/player.tscn"
const LAUNCH_AT_FRAME := 20

var _frame: int = 0
var _player: Node3D
var _pack: Array[Node3D] = []


func _ready() -> void:
	Skills.set(&"_owned", {&"comet": true})
	_build_world()
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate()
	add_child(_player)
	for p: Vector3 in [Vector3(1.8, 0, -1.2), Vector3(-1.9, 0, -1.6), Vector3(0.4, 0, -2.8), Vector3(2.6, 0, 1.4),
			Vector3(-2.4, 0, 1.2), Vector3(-0.6, 0, 2.4)]:
		_pack.append(_spawn(CLAW_SCENE, p))
	_pack.append(_spawn(POUNCER_SCENE, Vector3(1.2, 0, 2.9)))
	_spawn(CLAW_SCENE, Vector3(6.0, 0, 0.0))
	_spawn(BRUTE_SCENE, Vector3(-3.0, 0, -6.5))
	Events.player_landed.connect(_on_landed)


func _on_landed(cause: StringName, _at: Vector3, _t: float) -> void:
	var down: int = 0
	for c: Node3D in _pack:
		if bool(c.call(&"is_staggered")):
			down += 1
	print("[demo] landed cause=%s frame=%d knocked_down=%d of %d" % [cause, _frame, down, _pack.size()])


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == LAUNCH_AT_FRAME:
		_player.call(&"launch", Vector3(0.0, 9.0, 0.0), &"blast")


func _spawn(path: String, at: Vector3) -> Node3D:
	var enemy: Node3D = (load(path) as PackedScene).instantiate()
	enemy.set("ai_enabled", false)
	enemy.set("auto_cleanup_on_death", false)
	enemy.position = at
	enemy.rotation.y = atan2(-at.x, -at.z)
	add_child(enemy)
	return enemy


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.85, 0.4, 0.26)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.74, 0.68)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	add_child(sun)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	ground.add_child(shape)
	var mesh := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = box.size
	mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.757, 0.675, 0.569)
	mesh.material_override = mat
	ground.add_child(mesh)
	ground.position = Vector3(0.0, -0.5, 0.0)
	add_child(ground)
