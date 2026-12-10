extends Node3D
## Proof scene (#554): three Piston Arms frozen mid-state, stepped by hand so the stills are exact.
## Left: slam tell (white floor circle). Middle: jab tell (cyan knuckle). Right: torn loose.

const ArmScene := preload("res://enemies/boss/boss_arm.tscn")
const STEP := 1.0 / 60.0


class Dummy:
	extends Node3D

	func apply_damage(_a: float, _s: Node = null) -> void:
		pass


func _make_arm(x: float, target_z: float) -> BossArm:
	var arm: BossArm = ArmScene.instantiate()
	arm.position = Vector3(x, 0.0, 0.0)
	add_child(arm)
	arm.set_physics_process(false) # after add_child: entering the tree re-enables it
	var t := Dummy.new()
	t.position = Vector3(x, 0.0, target_z)
	add_child(t)
	arm.set_target(t)
	arm.set_active(true)
	return arm


func _step(arm: BossArm, seconds: float) -> void:
	for _i: int in int(round(seconds / STEP)):
		arm._physics_process(STEP)


func _ready() -> void:
	var slam := _make_arm(-30.0, -10.0)
	slam.attack(&"slam")
	_step(slam, 1.0)
	var jab := _make_arm(0.0, -10.0)
	jab.attack(&"jab")
	_step(jab, 0.3)
	# the cyan tell runs on real time; hold it lit so the capture catches it
	jab.parry_tell.start_tell(INF)
	var torn := _make_arm(30.0, -10.0)
	torn.joint_damageable.apply_damage(1.0e6, null, true)
	_step(torn, Tune.data.boss_arm_tear_fall_s + 0.3)
