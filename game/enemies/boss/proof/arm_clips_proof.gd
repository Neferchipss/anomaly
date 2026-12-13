extends Node3D
## Proof scene (#1006): nine Piston Arms on a plain floor, mounted 3 m up as on the boss, each frozen at
## one moment of an attack at a stand-in player 9 m out: the end of the tell (wind-up), the moment the
## blow lands, and 0.6 s into the pull-back. Columns run slam, sweep, jab, 40 m apart. Not shipped.

const ARM := preload("res://enemies/boss/boss_arm.tscn")
const STEP := 1.0 / 60.0
const KINDS: Array[StringName] = [&"slam", &"sweep", &"jab"]
const SPACING := 40.0


class StandIn:
	extends Node3D

	func apply_damage(_a: float, _s: Node = null) -> void:
		pass


func _ready() -> void:
	_stage()
	for a: int in KINDS.size():
		for m: int in 3:
			_freeze(KINDS[a], m, Vector3(float(a * 3 + m) * SPACING, 3.0, 0.0))


func _stage() -> void:
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(500.0, 200.0)
	floor_mesh.mesh = plane
	floor_mesh.position = Vector3(160.0, 0.0, -20.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.3, 0.28)
	floor_mesh.material_override = mat
	add_child(floor_mesh)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	sun.light_energy = 1.2
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.62, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	add_child(env)


## moment 0: tell end, 1: the blow lands, 2: 0.6 s into the pull-back.
func _freeze(kind: StringName, moment: int, at: Vector3) -> void:
	var arm: BossArm = ARM.instantiate()
	arm.position = at
	add_child(arm)
	var player := StandIn.new()
	add_child(player)
	player.global_position = Vector3(at.x, 0.0, -9.0)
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
	_run(arm, 2.5) # out of the wall
	arm.attack(kind)
	_run(arm, arm.tell_seconds(kind) - STEP)
	if moment >= 1:
		var strike: float = {&"slam": Tune.data.boss_arm_slam_strike_s * 0.5, &"sweep": Tune.data.boss_arm_sweep_swing_s * 0.5,
				&"jab": Tune.data.boss_arm_jab_strike_s * 0.5}[kind]
		_run(arm, strike + 2.0 * STEP)
	if moment == 2:
		while arm.is_busy():
			arm.advance(STEP)
		_run(arm, 0.6)
	var fist: Vector3 = arm.fist_node.global_position - at
	print("proof-1006 %s %s fist %s" % [kind, ["tell", "hit", "recover"][moment], fist])


func _run(arm: BossArm, seconds: float) -> void:
	for _i: int in int(round(seconds / STEP)):
		arm.advance(STEP)
