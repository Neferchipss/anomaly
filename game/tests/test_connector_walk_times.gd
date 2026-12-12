extends RefCounted
## Every Level 1-5 connector takes 20-25 s to run (DESIGN.md: "every arena ends with a 20-25 s connector").
## Walk time = Start -> PathWaypoints -> End polyline length / player_run_speed.

const MIN_WALK_SECONDS := 20.0
const MAX_WALK_SECONDS := 25.0
const CONNECTORS: Array[String] = [
	"res://levels/level1/l1_c1a_sunlit_ridge.tscn",
	"res://levels/level1/l1_c1b_siphon_culvert.tscn",
	"res://levels/level1/l1_c2_exit_connector.tscn",
	"res://levels/level2/l2_c2a_riggers_gap.tscn",
	"res://levels/level2/l2_c2b_cable_catwalk.tscn",
	"res://levels/level3/l3_c3a_shanty_overpass.tscn",
	"res://levels/level3/l3_c3b_blast_breach.tscn",
	"res://levels/level4/l4_c4a_perimeter_trench.tscn",
	"res://levels/level4/l4_c4b_armory_gallery.tscn",
	"res://levels/level5/l5_c5a_breach_intake.tscn",
	"res://levels/level5/l5_c5b_spine_catwalk.tscn",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_connector_runs_20_to_25_seconds() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in CONNECTORS:
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			fail("failed to load %s" % path)
			continue
		var scene: Node3D = packed.instantiate() as Node3D
		tree.root.add_child(scene)
		await tree.physics_frame
		var start: Node3D = scene.get_node_or_null("Start") as Node3D
		var end: Node3D = scene.get_node_or_null("End") as Node3D
		if start == null or end == null:
			fail("%s missing Start/End" % path)
		else:
			var pts: Array[Vector3] = [start.global_position]
			var container: Node = scene.get_node_or_null("PathWaypoints")
			if container != null:
				for c: Node in container.get_children():
					if c is Node3D:
						pts.append((c as Node3D).global_position)
			pts.append(end.global_position)
			var len_m: float = 0.0
			for i: int in range(pts.size() - 1):
				len_m += pts[i].distance_to(pts[i + 1])
			var secs: float = len_m / Tune.data.player_run_speed
			print("CONNECTOR_WALK %s %.2f s (%.1f m)" % [path.get_file(), secs, len_m])
			if secs < MIN_WALK_SECONDS or secs > MAX_WALK_SECONDS:
				fail("%s walk %.2f s (%.1f m) outside %.0f-%.0f s" % [path.get_file(), secs, len_m, MIN_WALK_SECONDS, MAX_WALK_SECONDS])
		tree.root.remove_child(scene)
		scene.free()
