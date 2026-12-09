extends Node3D
## Proof scene (#479): in the Level 1 Dry Cistern the player, pistol in hand and rifle nearly empty,
## kills a Claw through its mask; the ammo pickup it drops rests on the floor beside it.

const CisternScene := preload("res://levels/level1/l1_a1_dry_cistern.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")


func _ready() -> void:
	var level: Node = CisternScene.instantiate()
	level.get_node(^"HUD").queue_free()
	add_child(level)
	var player: Node3D = level.get_node(^"Player")
	var gun: Node = player.get_node(^"Camera/MultiF")
	gun.call(&"set_mode", &"pistol")
	var snapshot: Dictionary = gun.call(&"ammo_snapshot")
	snapshot[&"rifle"] = Vector2i(snapshot[&"rifle"].x, 10)
	gun.call(&"restore_ammo", snapshot)

	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	claw.set("auto_cleanup_on_death", false)
	claw.position = player.global_position + Vector3(0.0, 0.05, -4.0)
	claw.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	add_child(claw)
	await get_tree().physics_frame
	await get_tree().physics_frame
	claw.get_node(^"MaskHitbox").call(&"hit", 60.0, null)
