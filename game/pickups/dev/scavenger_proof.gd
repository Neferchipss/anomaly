extends Node3D
## Proof scene (#529): on the test arena the player owns Scavenger and kills a Claw through its
## mask with the pistol; the ammo it drops flies back to them. Seen from beside the player's path.

const ArenaScene := preload("res://levels/test/test_arena.tscn")
const PlayerScene := preload("res://player/player.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const KILL_AFTER_S := 0.8
const CLAW_DISTANCE_M := 9.0


func _ready() -> void:
	# in memory only: the proof never writes the skill save
	Skills.set(&"_owned", {&"scavenger": true})
	var arena: Node3D = ArenaScene.instantiate()
	add_child(arena)
	var player: Node3D = PlayerScene.instantiate()
	player.position = (arena.get_node(^"PlayerSpawn") as Node3D).global_position
	add_child(player)
	var gun: Node = player.get_node(^"Camera/MultiF")
	gun.call(&"set_mode", &"pistol")
	var snapshot: Dictionary = gun.call(&"ammo_snapshot")
	snapshot[&"rifle"] = Vector2i(snapshot[&"rifle"].x, 10)
	gun.call(&"restore_ammo", snapshot)

	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	claw.set("auto_cleanup_on_death", false)
	claw.position = player.position + Vector3(0.0, 0.05, -CLAW_DISTANCE_M)
	add_child(claw)

	# a stand-in body, so the outside view shows where the ammo is headed
	var marker := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	marker.mesh = capsule
	marker.position = Vector3(0.0, 0.9, 0.0)
	player.add_child(marker)

	var camera := Camera3D.new()
	camera.fov = 60.0
	add_child(camera)
	var middle: Vector3 = player.position + Vector3(0.0, 0.7, -CLAW_DISTANCE_M * 0.5)
	camera.look_at_from_position(middle + Vector3(7.5, 3.2, 3.0), middle)
	camera.make_current()

	await get_tree().create_timer(KILL_AFTER_S).timeout
	claw.get_node(^"MaskHitbox").call(&"hit", 60.0, null)
