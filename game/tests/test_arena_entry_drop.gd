extends RefCounted
## All nine arenas: the entry lip you drop in from is 3.5-5 m above the arena floor (D-003 proposal C,
## "elevated survey lip"; Task #1209). Lip = first solid under the entry point (PlayerSpawn, or the
## entry door for an arena with none). Floor = first solid under a point inside the fight.

const MIN_DROP_M := 3.5
const MAX_DROP_M := 5.0
const EPS := 0.01

# [scene, entry xz (used when there is no PlayerSpawn), floor xz]. Floor points are inside the fight, clear of pits, piers and ramps.
const ARENAS: Array = [
	["res://levels/level1/l1_a1_dry_cistern.tscn", Vector2(0.0, 16.5), Vector2(0.0, 8.2)],
	["res://levels/level1/l1_a2_windmill_basin.tscn", Vector2(0.0, 16.5), Vector2(0.0, 10.2)],
	["res://levels/level2/l2_a1_crusher_pit.tscn", Vector2(0.0, 18.0), Vector2(0.0, 10.5)],
	["res://levels/level2/l2_a2_hanging_derrick.tscn", Vector2(0.0, 21.0), Vector2(0.0, 13.0)],
	["res://levels/level3/l3_a1_slanted_bazaar.tscn", Vector2(0.0, 25.81426), Vector2(0.0, 17.91332)],
	["res://levels/level3/l3_a2_overpass_plaza.tscn", Vector2(0.0, 22.8), Vector2(0.0, 14.5)],
	["res://levels/level4/l4_a1_checkpoint_rampart.tscn", Vector2(0.0, 17.6), Vector2(3.0, 10.8)],
	["res://levels/level4/l4_a2_killing_yard.tscn", Vector2(0.0, 28.2), Vector2(0.0, 19.5)],
	["res://levels/level5/l5_a1_furnace_foundry.tscn", Vector2(0.0, 27.5), Vector2(0.0, 12.5)],
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_arena_entry_lip_is_3_5_to_5_m_above_the_floor() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for row: Array in ARENAS:
		var path: String = row[0]
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			fail("failed to load %s" % path)
			continue
		var scene: Node3D = packed.instantiate() as Node3D
		tree.root.add_child(scene)
		for _i: int in range(4):
			await tree.physics_frame
		var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
		var entry_xz: Vector2 = row[1]
		var start_y: float = 5.0
		var spawn := scene.get_node_or_null("PlayerSpawn") as Node3D
		if spawn != null:
			entry_xz = Vector2(spawn.global_position.x, spawn.global_position.z)
			start_y = spawn.global_position.y + 0.5
		var lip_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
				Vector3(entry_xz.x, start_y, entry_xz.y), Vector3(entry_xz.x, -20.0, entry_xz.y)))
		var floor_xz: Vector2 = row[2]
		var floor_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
				Vector3(floor_xz.x, start_y, floor_xz.y), Vector3(floor_xz.x, -20.0, floor_xz.y)))
		if lip_hit.is_empty() or floor_hit.is_empty():
			fail("%s: no surface under the entry lip or the arena floor" % path.get_file())
		else:
			var lip_y: float = (lip_hit["position"] as Vector3).y
			var floor_y: float = (floor_hit["position"] as Vector3).y
			var drop: float = lip_y - floor_y
			print("ENTRY_DROP %s lip=%.2f floor=%.2f drop=%.2f" % [path.get_file(), lip_y, floor_y, drop])
			if drop < MIN_DROP_M - EPS or drop > MAX_DROP_M + EPS:
				fail("%s: entry lip is %.2f m above the floor, need %.1f-%.1f m" % [path.get_file(), drop, MIN_DROP_M, MAX_DROP_M])
		var arena: Node = scene.get_node_or_null("Arena")
		if arena != null:
			arena.set("_tearing_down", true)
		tree.root.remove_child(scene)
		scene.free()
