extends Node3D
## Proof scene (#395): left Brute holds the charge wind-up (head down, no cyan), middle Brute
## shows the red stomp ring on the ground, right Brute (seen from behind) has had its rear tank
## shot until it detonated. AI is off so the stills are stable; behaviour is covered by
## test_brute_part2.gd.

const BruteScene := preload("res://enemies/brute/brute.tscn")

var _right: Node3D
var _replay_left: float = 0.0


func _spawn(x: float) -> Node3D:
	var b: Node3D = BruteScene.instantiate()
	b.set("ai_enabled", false)
	b.set("apply_gravity", false)
	b.position = Vector3(x, 0.0, 0.0)
	add_child(b)
	return b


func _ready() -> void:
	var left: Node3D = _spawn(-12.0)
	var mid: Node3D = _spawn(0.0)
	_right = _spawn(12.0)
	await get_tree().process_frame
	await get_tree().process_frame
	left.call(&"get_visual").call(&"set_charge_windup", 1.0)
	mid.call(&"get_visual").call(&"set_stomp_tell", 0.92, 4.0)
	var tank: Node = _right.call(&"get_tank_hitbox")
	for _i: int in 2:
		tank.call(&"hit", 60.0, null)
		await get_tree().create_timer(0.06, true, false, true).timeout


func _process(delta: float) -> void:
	# Keep the blast going so a still always catches the fireball.
	if _right == null or not bool(_right.call(&"is_tank_detonated")):
		return
	_replay_left -= delta
	if _replay_left <= 0.0:
		_replay_left = 0.5
		var visual: Node = _right.call(&"get_visual")
		var blast: CPUParticles3D = visual.get_node("TankBlast") as CPUParticles3D
		blast.restart()
		blast.emitting = true
		var light: OmniLight3D = visual.get_node("TankLight") as OmniLight3D
		light.visible = true
		light.light_energy = 14.0
