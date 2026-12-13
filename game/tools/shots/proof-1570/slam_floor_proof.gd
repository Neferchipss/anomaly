extends Node3D
## Proof scene (#1570): the real boss hall with the boss mounted on `BossAnchor` as the stage does,
## so the arms sit 4.5 m up. Arm 0 is in its slam tell at a stand-in player on the hall floor: the
## white circle lies on the floor around the player's feet. Not shipped in the game.

const HALL := preload("res://levels/level5/l5_boss_heart.tscn")
const BOSS := preload("res://enemies/boss/boss_heart.tscn")
const STEP := 1.0 / 60.0


class StandIn:
	extends Node3D

	func apply_damage(_a: float, _s: Node = null) -> void:
		pass


func _ready() -> void:
	var hall: Node3D = HALL.instantiate()
	add_child(hall)
	for n: String in ["Player", "HUD"]:
		var node: Node = hall.get_node_or_null(n)
		if node != null:
			hall.remove_child(node)
			node.free()
	var boss: Node3D = BOSS.instantiate()
	(hall.get_node("BossAnchor") as Node3D).add_child(boss)
	# Let the hall's collision shapes build so the arm can find the floor.
	for _i: int in 3:
		await get_tree().physics_frame
	boss.set_process(false)
	boss.set_physics_process(false)
	var arm := boss.get_node("Arm0") as BossArm
	arm.set_physics_process(false)
	var player := StandIn.new()
	player.name = "PlayerStandIn"
	add_child(player)
	player.global_position = Vector3(9.0, 0.0, 12.0)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	body.mesh = capsule
	body.position = Vector3(0.0, 0.9, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.45, 0.8)
	body.material_override = mat
	player.add_child(body)
	arm.set_target(player)
	arm.set_active(true)
	arm.attack(&"slam")
	for _i: int in int(round(0.6 / STEP)): # mid-tell: the arm is up and the circle is showing
		arm.advance(STEP)
