extends Node3D
## Proof stage for #2046: the real player, HUD and a Jackal Claw in the test arena, frozen at one
## state. The rig spawns it with `spawn_position.x` = the state:
## 0-3 the swing (anticipation, smear, stop, miss drop), 4 normal parry, 5 perfect impact frame,
## 6 the same 0.15 s later, 7-8 the perfect with the flash option off, 9 a perfect x3.

const ARENA := preload("res://levels/test/test_arena.tscn")
const PLAYER := preload("res://player/player.tscn")
const HUD := preload("res://ui/hud/hud.tscn")
const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const SWING_T: Array[float] = [0.02, 0.06, 0.12, 0.21]

var _state: int = -1


func _process(_delta: float) -> void:
	if _state >= 0:
		return
	_state = roundi(global_position.x)
	global_position = Vector3.ZERO
	Tune.data.parry_flash_enabled = _state != 7 and _state != 8
	add_child(ARENA.instantiate())
	var player: Node3D = PLAYER.instantiate()
	player.position = Vector3(0.0, 0.0, 3.0)
	add_child(player)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	(player.get_node(^"Camera") as Camera3D).make_current()
	var claw: Node3D = CLAW.instantiate()
	claw.position = Vector3(0.0, 0.0, 0.6)
	claw.rotation.y = PI
	add_child(claw)
	claw.set_physics_process(false)
	var hud: Node = HUD.instantiate()
	add_child(hud)
	_show.call_deferred(player, claw, hud)


func _show(player: Node3D, claw: Node3D, hud: Node) -> void:
	var arm: Node3D = player.get_node(^"Camera/ParryArm")
	if _state < 4:
		arm.call(&"show_at", SWING_T[_state])
		return
	var fx: CanvasLayer = hud.get_node(^"ParryFeedback")
	var perfect: bool = _state >= 5
	if claw.has_method(&"apply_stagger"):
		claw.call(&"apply_stagger", 5.0, 1.5)
	if perfect:
		player.get_node(^"Abilities/Parry").set(&"perfect_streak", 3 if _state == 9 else 1)
		Events.parry_perfect.emit(claw)
	Events.parry_succeeded.emit(claw)
	fx.process_mode = Node.PROCESS_MODE_DISABLED
	arm.call(&"show_at", 0.12, 0.085)
	match _state:
		4:
			fx.call(&"step", 0.05)
		5, 7:
			fx.call(&"step", 0.05)
		6, 8, 9:
			fx.call(&"step", 0.1)
			fx.call(&"step", 0.05)
