extends Node3D
## Proof scene (#2254): the real Killing Yard with its HUD, a Tannoy behind a Brute and two Claws he
## has cabled, and two Claws he has not. A body shot bounces off a shield at BOUNCE_FRAME; at
## BREAK_FRAME five pistol shots take the horns. AI is off so the stills are stable. Runs on the
## code before #2254 too, for the "before" pictures.

const YardScene := preload("res://levels/level4/l4_a2_killing_yard.tscn")
const HeraldScene := preload("res://enemies/herald/herald.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const BruteScene := preload("res://enemies/brute/brute.tscn")
const BOUNCE_FRAME := 76
const BREAK_FRAME := 98

var _herald: Node3D
var _cabled_claw: Node3D
var _frame: int = 0


func _ready() -> void:
	var yard: Node = YardScene.instantiate()
	add_child(yard)
	yard.get_node(^"Player").process_mode = Node.PROCESS_MODE_DISABLED
	_herald = _place(HeraldScene, Vector3(-0.5, 0.05, -3.0))
	_place(BruteScene, Vector3(-4.0, 0.05, 4.0))
	_cabled_claw = _place(ClawScene, Vector3(0.4, 0.05, 6.0))
	_place(ClawScene, Vector3(4.0, 0.05, 4.5))
	_place(ClawScene, Vector3(-8.0, 0.05, 0.0))
	_place(ClawScene, Vector3(8.0, 0.05, -1.0))
	await get_tree().process_frame
	await get_tree().process_frame
	_herald.call(&"refresh_cables_now")


func _place(scene: PackedScene, at: Vector3) -> Node3D:
	var node: Node3D = scene.instantiate()
	node.set("ai_enabled", false)
	node.set("apply_gravity", false)
	node.position = at
	node.rotation.y = PI # facing the player (+z)
	add_child(node)
	return node


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == BOUNCE_FRAME or _frame == BOUNCE_FRAME + 5:
		Events.hit_landed.emit(_cabled_claw, _cabled_claw.global_position + Vector3(0.0, 1.1, 0.5),
				Vector3.BACK, 7.5, false, false)
	if _frame >= BREAK_FRAME and _frame < BREAK_FRAME + 5:
		_herald.call(&"get_crown_hitbox").call(&"hit", Tune.data.pistol_damage, null)
