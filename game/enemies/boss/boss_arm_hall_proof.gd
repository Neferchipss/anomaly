extends Node3D
## Proof driver for Task #1006: the real boss hall with the four rigged Piston Arms, each stepped by hand
## (so the stills are exact) into a moment of its attack. Not shipped in the game.
## `mode` 0-3 = one slam, frozen at 0.0 / 0.7 / 1.2 s of its tell and 0.1 s into the strike (frame strip);
## 4 = all four arms at once: slam tell, sweep wind-up, jab tell (cyan held lit), joint torn loose.

const STAGE_SCENE := preload("res://levels/level5/l5_boss_heart.tscn")
const HeartScene := preload("res://enemies/boss/boss_heart.tscn")
const STEP := 1.0 / 60.0
const SLAM_FRAMES: Array[float] = [0.0, 0.7, 1.2, 1.3]

@export_range(0, 4) var mode: int = 0


class Dummy:
	extends Node3D

	func apply_damage(_a: float, _s: Node = null) -> void:
		pass


func _ready() -> void:
	var stage := STAGE_SCENE.instantiate() as BossHeartStage
	add_child(stage)
	# The player's own camera would hide the rig's.
	for n: String in ["Player", "HUD"]:
		var node: Node = stage.get_node_or_null(n)
		if node != null:
			stage.remove_child(node)
			node.free()
	var heart: Node3D = HeartScene.instantiate()
	stage.get_boss_anchor().add_child(heart)
	heart.set_process(false)
	heart.set_physics_process(false)
	var target := Dummy.new()
	stage.add_child(target)
	target.position = Vector3(5.0, 0.0, 6.0)
	for i: int in 4:
		var arm := heart.get_node("Arm%d" % i) as BossArm
		arm.set_physics_process(false)
		arm.set_target(target)
		arm.set_active(true)
	var arms: Array[BossArm] = [heart.get_node("Arm0"), heart.get_node("Arm1"), heart.get_node("Arm2"), heart.get_node("Arm3")]
	if mode < 4:
		arms[0].attack(&"slam")
		_step(arms[0], SLAM_FRAMES[mode])
		return
	arms[0].attack(&"slam")
	_step(arms[0], 1.15)
	arms[1].attack(&"sweep")
	_step(arms[1], 0.95)
	arms[2].attack(&"jab")
	_step(arms[2], 0.5)
	arms[2].parry_tell.start_tell(INF) # the cyan tell runs on real time; hold it lit for the capture
	arms[3].kill_weakpoint()
	_step(arms[3], Tune.data.boss_arm_tear_fall_s + 0.3)


func _step(arm: BossArm, seconds: float) -> void:
	for _i: int in int(round(seconds / STEP)):
		arm._physics_process(STEP)
