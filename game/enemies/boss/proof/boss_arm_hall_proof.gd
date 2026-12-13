extends Node3D
## Proof scene (#851): the real boss hall with its four modelled Piston Arms posed for the camera:
## two mid-slam, one torn out at the knuckle, one idle. Not shipped in the game.

const HALL := preload("res://levels/level5/l5_boss_heart.tscn")
const STEP := 1.0 / 60.0


class Dummy:
	extends Node3D

	func apply_damage(_a: float, _s: Node = null) -> void:
		pass


func _ready() -> void:
	var hall: Node = HALL.instantiate()
	add_child(hall)
	for n: String in ["Player", "HUD"]:
		var node: Node = hall.get_node_or_null(n)
		if node != null:
			hall.remove_child(node)
			node.free()
	var boss: Node3D = load("res://enemies/boss/boss_heart.tscn").instantiate()
	hall.add_child(boss)
	await get_tree().process_frame
	boss.set_process(false)
	boss.set_physics_process(false)
	var arms: Array[BossArm] = []
	for i: int in 4:
		var arm := boss.get_node("Arm%d" % i) as BossArm
		arm.set_physics_process(false)
		arms.append(arm)
	for i: int in 2:
		var arm: BossArm = arms[i]
		var t := Dummy.new()
		add_child(t)
		t.global_position = arm.global_position + arm.global_basis * Vector3(float(i) * 3.0 - 1.5, 0.0, -9.0)
		arm.set_target(t)
		arm.set_active(true)
		arm.attack(&"slam")
		_step(arm, 1.0 + 0.4 * float(i)) # tell, then into the strike
	arms[2].kill_weakpoint()
	_step(arms[2], Tune.data.boss_arm_tear_fall_s + 0.3)
	arms[3].set_active(true)
	_step(arms[3], 0.5)


func _step(arm: BossArm, seconds: float) -> void:
	for _i: int in int(round(seconds / STEP)):
		arm.advance(STEP)
