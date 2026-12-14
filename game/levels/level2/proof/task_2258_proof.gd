extends Node3D
## #2258 proof: before (left copy, the new colliders removed) and after (as shipped), from matching cameras.
## Red dots: the path of a player-sized body that walks at a container in the Rigger's Gap, and of a real
## early-released grapple pull from the Hanging Derrick's first jib hook.

const GAP := "res://levels/level2/l2_c2a_riggers_gap.tscn"
const DERRICK := "res://levels/level2/l2_a2_hanging_derrick.tscn"
const DT := 1.0 / 60.0
## Distance between the "before" copy and the "after" copy of each pair.
const APART := 300.0

var _dot: SphereMesh = null


func _ready() -> void:
	_dot = SphereMesh.new()
	_dot.radius = 0.3
	_dot.height = 0.6
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color("ff3b30")
	_dot.material = red
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	add_child(sun)
	var gaps: Array[Node3D] = []
	var derricks: Array[Node3D] = []
	for i: int in 2:
		var gap: Node3D = (load(GAP) as PackedScene).instantiate()
		gap.position = Vector3(APART * i, 0.0, 0.0)
		add_child(gap)
		gaps.append(gap)
		var derrick: Node3D = (load(DERRICK) as PackedScene).instantiate()
		derrick.position = Vector3(APART * i, 0.0, 600.0)
		add_child(derrick)
		derricks.append(derrick)
	for body: Node in gaps[0].find_children("Solid", "StaticBody3D", true, false):
		body.free()
	derricks[0].get_node("OOBBlockers").free()
	for i: int in 4:
		await get_tree().physics_frame
	for gap: Node3D in gaps:
		_walk(gap)
	for derrick: Node3D in derricks:
		await _pull(derrick)


## A 0.4 m body walks west from the middle of the yard at the first container stack.
func _walk(gap: Node3D) -> void:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	body.add_child(shape)
	gap.add_child(body)
	body.position = Vector3(-6.0, 1.0, -10.3)
	for step: int in 120:
		body.velocity = Vector3(-7.0, 0.0, 0.0)
		body.move_and_slide()
		if step % 4 == 0:
			_mark(body.global_position)
		if body.position.x < -13.6:
			break
	var mesh := MeshInstance3D.new()
	var pill := CapsuleMesh.new()
	pill.radius = 0.4
	pill.height = 1.8
	pill.material = _dot.material
	mesh.mesh = pill
	body.add_child(mesh)


func _pull(derrick: Node3D) -> void:
	var player: Player = derrick.find_children("Player", "CharacterBody3D", true, false)[0] as Player
	var grapple: Node = player.get_node("Abilities/Grapple")
	player.set_physics_process(false)
	grapple.set_physics_process(false)
	(player.get_node("ToolUnlocks") as ToolUnlocks).start_with(ToolUnlocks.ALL)
	player.global_position = derrick.to_global(Vector3(1.5, 0.1, -5.5))
	await get_tree().physics_frame
	grapple.call(&"_start_pull", derrick.get_node("GrapplePoints/Grapple_Jib1"))
	for step: int in 200:
		if grapple.call(&"is_pulling"):
			if step * DT < 0.16 or not bool(grapple.call(&"release_early")):
				grapple.call(&"step", DT)
		else:
			player.call(&"_physics_process", DT)
		if step % 3 == 0:
			_mark(player.global_position + Vector3.UP)


func _mark(at: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = _dot
	add_child(mesh)
	mesh.global_position = at
