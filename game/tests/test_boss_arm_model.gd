extends RefCounted
## Headless tests for the Piston Arm's model (#851): `piston_arm.glb` loads, the knuckle part exists and
## carries the weakpoint, four arms share one mesh resource, and a torn arm hides the intact fist.

const ArmScene := preload("res://enemies/boss/boss_arm.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _arm(root: Node3D) -> BossArm:
	var arm: BossArm = ArmScene.instantiate()
	arm.set_physics_process(false)
	root.add_child(arm)
	return arm


## Adds the arms, then waits a frame so the scene tree has run their `_ready`.
func _ready_arms(root: Node3D, count: int) -> Array[BossArm]:
	var arms: Array[BossArm] = []
	for i: int in count:
		arms.append(_arm(root))
	await (Engine.get_main_loop() as SceneTree).process_frame
	return arms


func _root() -> Node3D:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	return root


func test_model_loads_with_knuckle() -> void:
	var packed := load("res://art/enemies/boss/piston_arm.glb") as PackedScene
	if packed == null:
		fail("piston_arm.glb did not load")
		return
	var root := _root()
	var arm: BossArm = (await _ready_arms(root, 1))[0]
	if arm.joint_mesh == null or arm.joint_mesh.name != &"knuckle_joint":
		fail("the arm has no knuckle_joint part")
	elif absf(arm.joint_mesh.get_aabb().get_center().z - arm.joint_hurtbox.get_parent().position.z) > 0.8:
		fail("the Joint hitbox is not on the knuckle part")
	if arm.fist_mesh == null or arm.torn_mesh == null:
		fail("fist or torn_cables part missing")
	elif arm.torn_mesh.visible:
		fail("torn cables shown on an intact arm")
	root.free()


func test_four_arms_share_one_mesh() -> void:
	var root := _root()
	var arms: Array[BossArm] = await _ready_arms(root, 4)
	for i: int in 3:
		if arms[i].fist_mesh.mesh != arms[3].fist_mesh.mesh or arms[i].joint_mesh.mesh != arms[3].joint_mesh.mesh:
			fail("arm %d does not share the mesh resource" % i)
		if arms[i].fist_mesh == arms[3].fist_mesh:
			fail("arms share a node, not just the resource")
	root.free()


func test_torn_state_hides_fist() -> void:
	var root := _root()
	var arm: BossArm = (await _ready_arms(root, 1))[0]
	arm.set_active(true)
	if not arm.fist_mesh.visible:
		fail("intact fist hidden before tearing")
	arm.kill_weakpoint()
	arm.advance(0.1)
	if arm.fist_mesh.visible:
		fail("torn arm still shows the intact fist")
	if not arm.torn_mesh.visible:
		fail("torn arm does not show the torn cables")
	root.free()
