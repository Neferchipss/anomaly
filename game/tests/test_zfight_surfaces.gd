extends RefCounted
## #2259: no flickering surfaces. Loads each assembled level, lets it run (runtime merges, sand sheets, decals and
## baked meshes exist by then), and finds pairs of visible, overlapping, nearly coplanar faces (`ZFightScan`).
## Every piece must stay at or under its budget in `BUDGET` (0 unless listed, with the reason).

const LEVELS: Array[String] = [
	"res://levels/level1/level_1.tscn",
	"res://levels/level2/level_2.tscn",
	"res://levels/level3/level_3.tscn",
	"res://levels/level4/level_4.tscn",
	"res://levels/level5/level_5.tscn",
]

## "<level file>/<piece>" -> allowed pair count (0 when absent). This is a ratchet, not a clean bill: it holds the
## counts found on 2026-12-14 (#2259) so no piece gets worse; lower a number when you fix pairs. Hanging Derrick
## (A2HangingDerrick) is only budgeted: its layout is frozen. Slanted Bazaar and Killing Yard wait for their PRs.
const BUDGET: Dictionary = {
	"level_1.tscn/Onboarding": 25, "level_1.tscn/A1DryCistern": 127, "level_1.tscn/Joins": 6,
	"level_1.tscn/A2WindmillBasin": 41, "level_1.tscn/LoopBack": 2, "level_1.tscn/RiggersGap": 20,
	"level_1.tscn/CrusherPit": 66,
	"level_2.tscn/A2HangingDerrick": 36, "level_2.tscn/Ledger": 6, "level_2.tscn/A1SlantedBazaar": 80,
	"level_2.tscn/A2OverpassPlaza": 160, "level_2.tscn/Loopback": 6, "level_2.tscn/ExitCorridor": 8,
	"level_3.tscn/A1CheckpointRampart": 54, "level_3.tscn/L4Ledger": 8, "level_3.tscn/A2KillingYard": 68,
	"level_3.tscn/A1Foundry": 19, "level_3.tscn/ExitRun": 10,
	"level_4.tscn/C4APerimeterTrench": 67, "level_4.tscn/TrenchPatch": 2, "level_4.tscn/A1CheckpointRampart": 58,
	"level_4.tscn/L4Ledger": 8, "level_4.tscn/C4BArmoryGallery": 29, "level_4.tscn/A2KillingYard": 63,
	"level_4.tscn/ExitRun": 8,
	"level_5.tscn/C5AIntake": 224, "level_5.tscn/C5BCatwalk": 233, "level_5.tscn/A1Foundry": 17,
	"level_5.tscn/L5Ledger": 1, "level_5.tscn/BossHall": 51, "level_5.tscn/IntakeWalls": 2,
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_scanner_finds_a_sheet_lying_on_a_floor() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	tree.root.add_child(root)
	root.add_child(_quad("Floor", Vector2(10, 10), 0.0))
	root.add_child(_quad("Sheet", Vector2(4, 4), 0.005))
	var found: Array = ZFightScan.scan(root)
	if found.is_empty():
		fail("a sheet 5 mm over a floor was not found")
	root.get_child(1).position.y = 0.2
	if not ZFightScan.scan(root).is_empty():
		fail("a sheet 20 cm over a floor is not a flicker")
	root.free()


func test_scanner_lets_an_ordered_decal_pass() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	tree.root.add_child(root)
	var floor_quad := _quad("Floor", Vector2(10, 10), 0.0, 0)
	var decal := _quad("Decal", Vector2(4, 4), 0.0, 1)
	root.add_child(floor_quad)
	root.add_child(decal)
	if not ZFightScan.scan(root).is_empty():
		fail("two blended layers with different render_priority are ordered, not flickering")
	root.free()


func test_assembled_levels_do_not_flicker() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var only: String = OS.get_environment("ZFIGHT_LEVEL") # dev: scan just one level, e.g. level_4
	for path: String in LEVELS:
		if only != "" and not path.contains(only):
			continue
		Progress.shared().reset()
		var inst: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(inst)
		for i: int in 6:
			await tree.physics_frame
		for c: Node in inst.get_children():
			if c is Node3D and not (c as Node3D).visible:
				(c as Node3D).visible = true
		await tree.process_frame
		var found: Array = ZFightScan.scan(inst)
		var per_piece: Dictionary = ZFightScan.by_piece(found, inst)
		print("ZFIGHT ", path.get_file(), " total ", found.size(), " ", per_piece)
		if found.size() > 0:
			print(ZFightScan.report(found, inst, 25))
		for piece: String in per_piece:
			var allowed: int = int(BUDGET.get("%s/%s" % [path.get_file(), piece], 0))
			if int(per_piece[piece]) > allowed:
				fail("%s / %s: %d flickering pairs (allowed %d)" % [path.get_file(), piece, per_piece[piece], allowed])
		tree.root.remove_child(inst)
		inst.free()
		await tree.process_frame


func _quad(node_name: String, size: Vector2, y: float, priority: int = -1) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = node_name
	var q := QuadMesh.new()
	q.size = size
	q.orientation = PlaneMesh.FACE_Y
	var mat := StandardMaterial3D.new()
	if priority >= 0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.render_priority = priority
	q.material = mat
	m.mesh = q
	m.position.y = y
	return m
