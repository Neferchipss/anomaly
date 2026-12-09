extends Node3D
## Proof scene (#556): left cable is mid-lash, frozen in its 0.5 s cyan tell with the amber anchor
## up at the girder; right cable's anchor was shot out and it lies slack on the floor.
## Time is stepped by hand (1/60 s per frame) so the stills are the same every run.

const CableScene := preload("res://enemies/boss/boss_cable.tscn")
const STEP := 1.0 / 60.0
const FREEZE_LASH_AT := 0.36

var _lashing: BossCable
var _cut: BossCable
var _t: float = 0.0


func _ready() -> void:
	var floor_mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(60.0, 0.2, 60.0)
	floor_mi.mesh = box
	floor_mi.position = Vector3(0.0, -0.1, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.44, 0.34)
	floor_mi.material_override = mat
	add_child(floor_mi)
	var girder := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(30.0, 1.2, 1.6)
	girder.mesh = gbox
	girder.position = Vector3(0.0, 18.0, 0.0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.2, 0.18, 0.2)
	girder.material_override = gmat
	add_child(girder)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.05, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.5, 0.55)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var player := Node3D.new()
	player.add_to_group(&"player")
	player.position = Vector3(-3.0, 0.0, 6.0)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.4
	cap.height = 1.8
	body.mesh = cap
	body.position = Vector3(0.0, 0.9, 0.0)
	player.add_child(body)
	add_child(player)

	_lashing = _make_cable(Vector3(-3.0, 17.0, 0.0))
	_cut = _make_cable(Vector3(4.0, 17.0, 0.0))
	_lashing.lash(player)
	_cut.get_node("Damageable").apply_damage(10000.0, null, true)


func _make_cable(pos: Vector3) -> BossCable:
	var cable: BossCable = CableScene.instantiate()
	cable.position = pos
	add_child(cable)
	cable.set_process(false)
	cable.set_core_point(Vector3(pos.x, 3.0, 2.0))
	return cable


func _process(_delta: float) -> void:
	_t += STEP
	if _t < FREEZE_LASH_AT:
		_lashing.advance(STEP)
	_cut.advance(STEP)
