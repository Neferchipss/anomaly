extends Node3D
## Proof for #611: a Jackal Claw is blasted off a ledge, falls out of the world, and is carried
## back to its spawn chute with the dust + clang tell.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const ChuteScene := preload("res://levels/props/spawn_chute.tscn")

var _claw: Node3D
var _t: float = 0.0
var _ticks: int = 0
var _log: PackedStringArray = []


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.1, 0.09, 0.1)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	add_child(sun)

	var ledge := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10.0, 1.0, 6.0)
	col.shape = box
	ledge.add_child(col)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	mesh.mesh = bm
	ledge.add_child(mesh)
	ledge.position = Vector3(0.0, -0.5, 0.0)
	add_child(ledge)

	var chute: Node3D = ChuteScene.instantiate()
	chute.position = Vector3(-3.5, 0.0, -2.6)
	chute.rotation_degrees.y = 90.0
	add_child(chute)

	var raw: Node = ClawScene.instantiate()
	_claw = raw as Node3D
	_claw.position = Vector3(2.5, 0.0, 1.2)
	add_child(_claw)
	_claw.call("set_spawn_position", Vector3(-3.5, 0.0, 1.2))

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 3.0, 11.0)
	cam.fov = 60.0
	add_child(cam)
	cam.look_at(Vector3(0.0, 0.6, 0.0))
	cam.current = true


func _flush() -> void:
	var f := FileAccess.open("res://proof_out/proof611_log.txt", FileAccess.WRITE)
	f.store_string("\n".join(_log))
	f.close()


func _physics_process(delta: float) -> void:
	_t += delta
	_ticks += 1
	if is_instance_valid(_claw):
		# Blast: a sustained shove off the right edge of the ledge (like a satchel).
		if _t > 1.0 and _t < 1.6:
			_claw.call("apply_knockback", Vector3(6.0, 1.2, 0.0), self)
		if _ticks % 6 == 0:
			_log.append("t=%.2f pos=%s rec=%s" % [_t, _claw.global_position, _claw.call("is_recovering")])
	if _ticks % 60 == 0:
		_flush()
