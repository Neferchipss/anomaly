class_name BossArmJoint
extends Damageable
## Health of a Piston Arm's knuckle joint (contract `boss`, #554). Weakpoint damage is x1.0 normally
## and `boss_arm_joint_exposed_multiplier` (x1.5) while a parried jab has the joint exposed.

var exposed: bool = false


func damage_for(amount: float, is_weakpoint := false) -> float:
	if _dead:
		return 0.0
	var scaled: float = amount
	if is_weakpoint and exposed:
		scaled *= Tune.data.boss_arm_joint_exposed_multiplier
	return clampf(scaled, 0.0, health)
