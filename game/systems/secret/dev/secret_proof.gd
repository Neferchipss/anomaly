extends Node3D
## Proof capture only (#651): a padlock pocket shut, the same kind opened, a grapple pocket and a
## satchel pocket shut (their tools not owned, so the hook is dead and the plate sealed).

const PocketScene := preload("res://systems/secret/secret_pocket.tscn")
const PadlockScene := preload("res://systems/secret/secret_padlock.tscn")


func _ready() -> void:
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.name == "ScreenshotRig":
		parent_node.process_mode = Node.PROCESS_MODE_ALWAYS
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 30)
	shape.shape = box
	floor_body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.32, 0.3)
	mesh.material_override = mat
	floor_body.add_child(mesh)
	floor_body.position = Vector3(0, -0.5, -6)
	add_child(floor_body)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 25, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.5, 0.45)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	add_child(env)
	# the player owns nothing: tool pockets stay shut
	var kit := Node.new()
	kit.name = "ToolUnlocks"
	kit.set_script(preload("res://player/tool_unlocks.gd"))
	var carrier := Node3D.new()
	carrier.add_to_group(&"player")
	carrier.add_child(kit)
	add_child(carrier)
	kit.call(&"start_with", [] as Array[StringName])
	_pocket(&"", Vector3(-9, 0, 0), true)
	var opened: SecretPocket = _pocket(&"", Vector3(-3, 0, 0), true)
	_pocket(&"grapple", Vector3(3, 0, 0), false)
	_pocket(&"satchel", Vector3(9, 0, 0), false)
	opened.open.call_deferred()


func _pocket(tool: StringName, at: Vector3, with_lock: bool) -> SecretPocket:
	var pocket: SecretPocket = PocketScene.instantiate()
	pocket.level_id = &"level_1"
	pocket.secret_id = StringName("proof_%d" % int(at.x))
	pocket.tool = tool
	pocket.position = at
	add_child(pocket)
	if with_lock:
		var lock: SecretPadlock = PadlockScene.instantiate()
		lock.position = at + Vector3(0, 1.2, 0.5)
		add_child(lock)
		lock.pocket = lock.get_path_to(pocket)
	return pocket
