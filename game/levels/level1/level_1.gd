class_name Level1
extends Node3D
## Level 1 (#1509): Onboarding -> A1 Dry Cistern -> A2 Windmill Basin -> the Rigger's Gap (grapple pickup) ->
## A1 Crusher Pit -> exit. No walking connectors: the arenas join doorway to doorway (`Joins` in
## `level_1.tscn`), and the Rigger's Gap is cut down to `GAP_ENTRY_Z`..`GAP_EXIT_Z` (about 8 s of walking).
## The pieces are instanced whole (no geometry is copied) and, before they enter the tree, this node removes
## what only makes sense stand-alone (extra sun / sky, own Player + HUD + spawn markers, the walls that closed
## each joint, duplicate wrecks). Piece scene files are untouched.
##
## The Ledger and dressing layers are the old Level 1 and Level 2 ones. Their items were placed in the old
## levels' space, so `_place_layers` moves them with their piece (or, for the dropped connectors, to a new spot).

const InkHullMerge := preload("res://levels/level1/ink_hull_merge.gd")
const FlushTrim := preload("res://levels/flush_trim.gd")
const Reveal := preload("res://art/env/level1/l1_reveal_dressing.gd")

## #1774: each join wall wears the painted material of a wall in the arena beside it
## (join wall -> that wall; both relative to this node).
const JOIN_PAINT: Dictionary = {
	"Joins/CisternWest": CISTERN_WALL, "Joins/CisternEast": CISTERN_WALL, "Joins/CisternHeader": CISTERN_WALL,
	"Joins/ExitSideWest": CISTERN_WALL, "Joins/ExitSideEast": CISTERN_WALL,
	"Joins/BasinWest": BASIN_WALL, "Joins/BasinEast": BASIN_WALL, "Joins/BasinHeader": BASIN_WALL,
	"LoopBack/GateFillWest": BASIN_WALL, "LoopBack/GateFillEast": BASIN_WALL, "LoopBack/GateFillTop": BASIN_WALL,
	"Joins/GapJoins/TerraceWest": BASIN_WALL, "Joins/GapJoins/TerraceEast": BASIN_WALL,
	"Joins/GapJoins/EntryWest": GAP_WALL, "Joins/GapJoins/EntryEast": GAP_WALL,
	"Joins/GapJoins/EntryHeader": GAP_WALL,
	"Joins/GapJoins/PitWest": PIT_WALL, "Joins/GapJoins/PitEast": PIT_WALL, "Joins/GapJoins/PitHeader": PIT_WALL,
}
const CISTERN_WALL := "A1DryCistern/BakedMeshes/BakedMesh_6_wall_lower_mat"
const BASIN_WALL := "A2WindmillBasin/BakedMeshes/BakedMesh_2_wall_lower_mat"
const GAP_WALL := "RiggersGap/Geometry/Walls/WallWest"
const PIT_WALL := "CrusherPit/BakedMeshes/BakedMesh_3_m_wall"

## Nodes (paths relative to each piece) removed from the assembled level.
const STRIP: Dictionary = {
	&"Onboarding": ["Player", "HUD", "PlayerSpawn", "Geometry/ExitBack"],
	&"A1DryCistern": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD", "PlayerSpawn",
		"Geometry/Walls/EntryAlcoveWallBack", "Geometry/WreckLandmark",
	],
	&"A2WindmillBasin": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD",
		"Geometry/Walls/EntryTunnelBack",
	],
	&"RiggersGap": [
		"WorldEnvironment", "DirectionalLight3D", "Geometry/Walls/WallBack", "Geometry/Walls/WallExit",
		"Geometry/Story/ExitFrame", "Geometry/Backdrop/WreckSilhouette", "ExitWarm",
	],
	&"CrusherPit": [
		"WorldEnvironment", "DirectionalLight3D", "Player", "HUD", "PlayerSpawn",
		"Geometry/Walls/AlcoveWallBack", "Geometry/WreckLandmark", "CombatMusic",
	],
}

## Trim flush with the wall behind it, and how far it is lifted off (#2259).
const FLUSH_TRIMS: Dictionary = {
	"A1DryCistern/BakedMeshes/BakedMesh_5_archway_bright_mat": 0.005,
	"A1DryCistern/BakedMeshes/BakedMesh_7_wall_upper_mat": 0.003,
	"A2WindmillBasin/BakedMeshes/BakedMesh_1_plank_mat": 0.004,
	"CrusherPit/BakedMeshes/BakedMesh_5_m_alcove": 0.006,
	"CrusherPit/BakedMeshes/BakedMesh_4_m_wall_hi": 0.003,
}

## The kept stretch of the Rigger's Gap (its local z): from just before the perch to just past the trench.
const GAP_ENTRY_Z := -64.0
const GAP_EXIT_Z := -158.0
## Gap geometry that ran the whole 231 m, resized to the kept stretch: node -> [local z centre, z length].
const GAP_RESIZE: Dictionary = {
	# ends where the takeoff lip starts: both floors are at the same height, so an overlap flickers (#2259)
	"Geometry/Floors/StartYard": [-85.0, 42.0],
	"Geometry/Floors/Landing": [-153.0, 10.0],
	"Geometry/Walls/WallWest": [-111.0, 94.0],
	"Geometry/Walls/WallEast": [-111.0, 94.0],
}
## Gap groups whose children beyond the kept stretch are removed.
const GAP_TRIM: Array[String] = [
	"Dressing/ScrapStacks", "Dressing/ScrapPiles", "Dressing/Trench", "Dressing/CraneRig", "Dressing/Cables",
	"Dressing/Exit", "Geometry/Story", "LevelSigns",
]

## Where each piece stood in the old level its layers were authored for.
const OLD_A1 := Vector3(0.0, -6.5, -246.5)
const OLD_A2 := Vector3(0.0, -10.0, -522.6)
const OLD_PIT := Vector3(0.0, -3.5, -256.0)

## Old Level 1 Ledger items that stood on the dropped connectors: new world spots.
const LEDGER_SPOTS: Dictionary = {
	"Props/RidgeCrateVista": Vector3(5.0, 0.0, -17.0),
	"Props/RidgeJunkSpill": Vector3(-5.0, 0.0, -46.0),
	"Props/RidgeDrumParapet": Vector3(5.0, 0.0, -70.0),
	"Props/RidgeCrateArch": Vector3(-5.0, 0.0, -100.0),
	# #1976: stood in mid-air; rests on the floor by the wall.
	"Props/CulvertLampCable": Vector3(-5.5, 1.11, -55.0),
	# #1976: was inside the wrecked truck.
	"Props/CulvertDrumBulkhead": Vector3(-5.3, 0.0, -34.2), # #2290: behind the padlocked pocket
	"Props/CulvertJarLedge": Vector3(5.0, 0.0, -52.0),
	"Remnants/R1_RationTag": Vector3(5.0, 0.0, -31.0),
	"Remnants/R2_Boot": Vector3(-5.0, 0.0, -67.0),
	"Remnants/R4_WorkCard": Vector3(5.0, 0.0, -96.0),
	"Toys/VistaSign": Vector3(-5.2, 0.0, -40.0),
	"Toys/CulvertShell": Vector3(5.2, 0.0, -85.5), # #1976: overlapped a reload drum at -88
	# #1514: the loop-back cache, on the basin's drop-in ledge (hidden until `LoopBack` opens).
	"Props/BasinCrateWestDune": Vector3(-2.2, -6.5, -202.0),
}
## Items that move with their arena.
const LEDGER_A1: Array[String] = ["Props/CisternJarRim", "Props/CisternCrateRim"]
## The exit-connector Remnant now lies beside the level exit (Crusher Pit local).
const PIT_REMNANT := Vector3(-2.2, 0.0, -19.0)
## The culvert's padlocked pocket and everything that goes with it, moved together.
const OPEN_POCKET: Array[String] = [
	"Secret/Pocket", "Secret/Padlock", "Secret/PadlockPost", "Secret/RemnantSpot",
	"Props/PocketCrate", "Props/PocketJar",
]
## #2290: on the west side (the pump cable runs up the east), its door facing the player coming up the
## hall, the padlock on it.
const OPEN_POCKET_NEW := Transform3D(Basis.IDENTITY, Vector3(-4.5, 0.0, -29.0))
## The padlock on the door (pocket local), drawn larger so it reads from the hall.
const PADLOCK_ON_DOOR := Vector3(0.0, 1.25, 0.38)
const PADLOCK_SCALE := 1.8
const PADLOCK_GROUP := &"lesson_padlock"
## What waits behind the door (pocket local), beside its crate and jar.
const POCKET_STOCK: Array[Array] = [
	[preload("res://pickups/health_large.tscn"), Vector3(0.0, 0.05, -1.9)],
	[preload("res://pickups/ammo_rifle_pickup.tscn"), Vector3(-0.6, 0.05, -1.1)],
	[preload("res://pickups/ammo_rifle_pickup.tscn"), Vector3(0.6, 0.05, -1.1)],
]
## The grapple pocket (shut on a first run) sits on the onboarding path's west side.
const TOOL_POCKET_NEW := Vector3(-3.0, 0.0, -50.0)

## Level 2 Ledger items kept (Rigger's Gap; value = new gap-local position) and the Crusher Pit's jar
## (moved to the pit's entry alcove: at most 3 marked props stand inside arenas).
## Its Remnants stay out: Level 2 already uses their ids (#1517 settles the final totals).
const L2_GAP_ITEMS: Dictionary = {
	"Breakables/M01_YardCrate": Vector3(8.0, 0.0, -68.0),
	"Breakables/M02_ScrapJunk": Vector3(-9.0, 0.0, -90.0),
	"Breakables/M03_LipDrum": Vector3(7.0, 0.0, -103.0),
	"Breakables/M04_LandingCrate": Vector3(-9.0, 0.0, -153.0),
	"Secrets/OpenSecret": Vector3(11.5, 0.0, -80.0),
	"Signs/Sign_YardScrawl": Vector3(-9.0, 0.0, -104.0),
	"Signs/Sign_SwingChalk": Vector3(8.5, 0.0, -153.0),
	"Toys/PitShell": Vector3(-9.5, 0.0, -100.0),
}
const L2_PIT_ITEM := "Breakables/M05_PitRoofJar"
const L2_PIT_ITEM_SPOT := Vector3(-3.5, 3.5, 19.5)

## Old camp dressing of the dropped connectors, stacked against the onboarding path's walls (inner face x = +-6)
## in small groups (#1946).
const CAMP_SPOTS: Dictionary = {
	"Ridge/LanternR1": Vector3(-5.65, 0.0, -43.3), "Ridge/JerryR1": Vector3(-5.6, 0.0, -43.9),
	"Ridge/TankR2": Vector3(5.25, 0.0, -60.0), "Ridge/LanternR2": Vector3(5.7, 0.0, -61.0),
	"Culvert/CrateC1": Vector3(5.35, 0.0, -80.0), "Culvert/JerryC1": Vector3(5.6, 0.0, -80.8),
	"Culvert/BarrelC2": Vector3(-5.5, 0.0, -80.3), "Culvert/LanternC2": Vector3(-5.7, 0.0, -81.0),
	"Culvert/TarpC2": Vector3(-5.45, 0.0, -81.9),
}

## #1976: invisible walls over the Dry Cistern's walls, so no climb, satchel or grapple carries the player out
## of the level (the street has its own `Solids/SkyFence`). Each is [min corner, max corner] in level space and
## starts at the top of the visible wall under it.
const BOUNDS_TOP_Y := 40.0
const BOUNDS: Array[Array] = [
	# the wall over the cistern doorway
	[Vector3(-6.6, 8.0, -154.1), Vector3(6.6, BOUNDS_TOP_Y, -153.5)],
	# cistern: survey door frame, south, sides, north
	[Vector3(-5.1, 7.5, -160.3), Vector3(5.1, BOUNDS_TOP_Y, -159.5)],
	[Vector3(-15.0, 7.5, -161.4), Vector3(-4.5, BOUNDS_TOP_Y, -160.4)],
	[Vector3(4.5, 7.5, -161.4), Vector3(15.0, BOUNDS_TOP_Y, -160.4)],
	[Vector3(-15.0, 7.5, -186.4), Vector3(-14.0, BOUNDS_TOP_Y, -160.4)],
	[Vector3(14.0, 7.5, -186.4), Vector3(15.0, BOUNDS_TOP_Y, -160.4)],
	[Vector3(-15.0, 5.0, -186.4), Vector3(-4.5, BOUNDS_TOP_Y, -185.4)],
	[Vector3(4.5, 5.0, -186.4), Vector3(15.0, BOUNDS_TOP_Y, -185.4)],
	# north archway bay, the exit wall, and the passage to the Windmill Basin
	[Vector3(-5.1, 7.5, -189.6), Vector3(-4.5, BOUNDS_TOP_Y, -185.4)],
	[Vector3(4.5, 7.5, -189.6), Vector3(5.1, BOUNDS_TOP_Y, -185.4)],
	[Vector3(-6.6, 5.1, -189.6), Vector3(6.6, BOUNDS_TOP_Y, -188.8)],
	[Vector3(-6.6, -1.5, -189.5), Vector3(-4.8, 7.5, -188.9)],
	[Vector3(4.8, -1.5, -189.5), Vector3(6.6, 7.5, -188.9)],
	[Vector3(-6.6, 6.5, -199.2), Vector3(-6.0, BOUNDS_TOP_Y, -189.1)],
	[Vector3(6.0, 6.5, -199.2), Vector3(6.6, BOUNDS_TOP_Y, -189.1)],
	[Vector3(-6.6, 6.5, -199.2), Vector3(6.6, BOUNDS_TOP_Y, -198.6)],
]

## Route order of the pieces, for section streaming (#779), and the world z where each begins.
const PIECE_ORDER: Array[String] = ["Onboarding", "A1DryCistern", "A2WindmillBasin", "RiggersGap", "CrusherPit"]
const PIECE_STARTS: Array[float] = [0.0, -153.5, -198.9, -238.0, -304.5]

## Contract `tool-unlocks`: the run starts with pistol + AR only (both always owned), so no tools.
const START_TOOLS: Array[StringName] = []

## The Ledger reads this when a prop under this node reports Salvage.
var level_id: StringName = &"level_1"

@export var ambience_path: NodePath = NodePath("TraversalAmbience")
## The one wreck kept (the Windmill Basin's). The ambience groans come from it.
@export var wreck_path: NodePath = NodePath("A2WindmillBasin/Geometry/WreckLandmark")
## Where the wreck lives once streaming has lifted it out of its piece (#779): it is the beacon seen from every piece.
const WRECK_HOME := "WreckLandmark"

var _ambience: Node = null
var _wreck: Node3D = null
## #779: pieces more than one away from the player's piece are hidden and not processed.
var _streaming: LevelStreaming = null
var _piece_starts: PackedFloat32Array = PackedFloat32Array()
var _player: Node3D = null
var _piece_index: int = -1


func _enter_tree() -> void:
	for piece_name: StringName in STRIP:
		var piece: Node = get_node_or_null(NodePath(String(piece_name)))
		if piece == null:
			continue
		for rel: String in STRIP[piece_name]:
			var victim: Node = piece.get_node_or_null(NodePath(rel))
			if victim != null:
				_remove(victim)
	_trim_gap()
	_place_layers()
	paint_joins(self, JOIN_PAINT)


## Gives each wall in `paint` the material its source wall wears (the same resource, so later detail
## passes on the arena reach the join too). Level 2 and 3 use it for their joins.
static func paint_joins(level: Node, paint: Dictionary) -> void:
	for path: String in paint:
		var wall := level.get_node_or_null(NodePath(path)) as CSGBox3D
		var source: Node = level.get_node_or_null(NodePath(String(paint[path])))
		if wall == null or source == null:
			continue
		if source is MeshInstance3D:
			wall.material = (source as MeshInstance3D).get_active_material(0)
		else:
			wall.material = (source as CSGBox3D).material


func _remove(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


## Cuts the Rigger's Gap down to its kept stretch.
func _trim_gap() -> void:
	var gap: Node3D = get_node_or_null(^"RiggersGap") as Node3D
	if gap == null:
		return
	for path: String in GAP_RESIZE:
		var box: CSGBox3D = gap.get_node_or_null(NodePath(path)) as CSGBox3D
		if box != null:
			box.position.z = GAP_RESIZE[path][0]
			box.size.z = GAP_RESIZE[path][1]
	for path: String in GAP_TRIM:
		var group: Node = gap.get_node_or_null(NodePath(path))
		if group != null:
			_trim_to_kept(group)


## Removes the children of `group` that stand outside the kept stretch of the gap (gap-local z; the
## groups themselves all sit at z = 0).
func _trim_to_kept(group: Node) -> void:
	for child: Node in group.get_children():
		var item: Node3D = child as Node3D
		if item != null and (item.position.z > GAP_ENTRY_Z or item.position.z < GAP_EXIT_Z):
			_remove(item)


func _place_layers() -> void:
	var a1: Node3D = get_node_or_null(^"A1DryCistern") as Node3D
	var a2: Node3D = get_node_or_null(^"A2WindmillBasin") as Node3D
	var gap: Node3D = get_node_or_null(^"RiggersGap") as Node3D
	var pit: Node3D = get_node_or_null(^"CrusherPit") as Node3D
	if a1 == null or a2 == null or gap == null or pit == null:
		return
	var a1_shift: Vector3 = a1.position - OLD_A1
	var a2_shift: Vector3 = a2.position - OLD_A2
	var from_old_pit: Transform3D = pit.transform * Transform3D(Basis.IDENTITY, -OLD_PIT)
	_place_ledger(a1_shift, pit)
	_place_l2_ledger(gap, pit)
	_place_camp(a1_shift, a2_shift)
	_place_junk(gap, from_old_pit)


func _place_ledger(a1_shift: Vector3, pit: Node3D) -> void:
	var layer: Node = get_node_or_null(^"Ledger")
	if layer == null:
		return
	for path: String in LEDGER_SPOTS:
		_move_to(layer, path, LEDGER_SPOTS[path])
	for path: String in LEDGER_A1:
		_shift(layer, path, a1_shift)
	_move_to(layer, "Remnants/R3_WeddingWire", pit.transform * PIT_REMNANT)
	_move_to(layer, "Secret/ToolPocket", TOOL_POCKET_NEW)
	var pocket: Node3D = layer.get_node_or_null(^"Secret/Pocket") as Node3D
	if pocket != null:
		var move: Transform3D = OPEN_POCKET_NEW * pocket.transform.affine_inverse()
		for path: String in OPEN_POCKET:
			var item: Node3D = layer.get_node_or_null(NodePath(path)) as Node3D
			if item != null:
				item.transform = move * item.transform
		_dress_open_pocket(layer, pocket)


## #2290: the padlock hangs on the door with a chain across it (both fall when it is shot), and there is
## something worth the shot inside.
func _dress_open_pocket(layer: Node, pocket: Node3D) -> void:
	var post: Node = layer.get_node_or_null(^"Secret/PadlockPost")
	if post != null:
		_remove(post)
	var lock := layer.get_node_or_null(^"Secret/Padlock") as Node3D
	var holder: Node = pocket.get_parent()
	for row: Array in POCKET_STOCK:
		var item := (row[0] as PackedScene).instantiate() as Node3D
		item.position = pocket.transform * (row[1] as Vector3)
		holder.add_child(item)
	if lock == null:
		return
	lock.transform = pocket.transform * Transform3D(Basis.from_scale(Vector3.ONE * PADLOCK_SCALE), PADLOCK_ON_DOOR)
	lock.add_to_group(PADLOCK_GROUP)
	var chain := _door_chain()
	chain.transform = pocket.transform
	holder.add_child(chain)
	pocket.connect(&"opened", _drop_lock.bind(lock, chain))


func _door_chain() -> Node3D:
	var chain := Node3D.new()
	chain.name = "LockChain"
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.18, 0.18)
	iron.metallic = 0.5
	iron.roughness = 0.55
	var link := TorusMesh.new()
	link.inner_radius = 0.055
	link.outer_radius = 0.1
	# #2317: the default torus is 4096 triangles, 73k for the chain; a link this small needs 256
	link.rings = 16
	link.ring_segments = 8
	link.material = iron
	# two runs from the door's edges down to the padlock's shackle
	for side: float in [-1.0, 1.0]:
		var from := Vector3(side * 1.2, 2.35, 0.36)
		var to := Vector3(side * 0.14, 1.9, 0.36)
		var along: Vector3 = to - from
		var count: int = int(along.length() / 0.13)
		for i: int in count + 1:
			var mi := MeshInstance3D.new()
			mi.mesh = link
			mi.position = from + along * (float(i) / count)
			var flat: float = PI * 0.5 if i % 2 == 0 else 0.25
			mi.basis = Basis(Vector3.BACK, atan2(along.y, along.x)) * Basis(Vector3.RIGHT, flat) \
					* Basis.from_scale(Vector3(1.35, 1.0, 1.0))
			chain.add_child(mi)
		# the eye each run is bolted to
		var eye := MeshInstance3D.new()
		var block := BoxMesh.new()
		block.size = Vector3(0.22, 0.22, 0.14)
		block.material = iron
		eye.mesh = block
		eye.position = from
		chain.add_child(eye)
	return chain


func _drop_lock(lock: Node3D, chain: Node3D) -> void:
	for part: Node in lock.get_children():
		if part is CollisionObject3D:
			(part as CollisionObject3D).set_deferred(&"collision_layer", 0)
	chain.visible = false
	var fall: Tween = lock.create_tween().set_parallel()
	fall.tween_property(lock, "position", Vector3(lock.position.x, 0.18, lock.position.z + 0.55), 0.4) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(lock, "rotation:x", -PI * 0.5, 0.4)


func _place_l2_ledger(gap: Node3D, pit: Node3D) -> void:
	var layer: Node = get_node_or_null(^"L2Ledger")
	if layer == null:
		return
	for group: String in ["Breakables", "Remnants", "Secrets", "Signs", "Toys"]:
		var holder: Node = layer.get_node_or_null(NodePath(group))
		if holder == null:
			continue
		for child: Node in holder.get_children():
			var path: String = "%s/%s" % [group, child.name]
			var item: Node3D = child as Node3D
			if L2_GAP_ITEMS.has(path):
				var spot: Vector3 = L2_GAP_ITEMS[path]
				item.transform = gap.transform * Transform3D(item.transform.basis, spot)
			elif path == L2_PIT_ITEM:
				item.position = pit.transform * L2_PIT_ITEM_SPOT
			else:
				_remove(item)
	for node: Node in layer.find_children("*", "", true, false):
		if &"level_id" in node:
			node.set(&"level_id", level_id)


func _place_camp(a1_shift: Vector3, a2_shift: Vector3) -> void:
	var camp: Node = get_node_or_null(^"CampDressing")
	if camp == null:
		return
	for path: String in CAMP_SPOTS:
		_move_to(camp, path, CAMP_SPOTS[path])
	_shift(camp, "A1", a1_shift)
	# the jerry can stood in the entry alcove, which is gone: next to its lantern instead
	var lantern: Node3D = camp.get_node_or_null(^"A1/LanternA1") as Node3D
	var jerry: Node3D = camp.get_node_or_null(^"A1/JerryA1") as Node3D
	if lantern != null and jerry != null:
		jerry.position = lantern.position + Vector3(0.8, 0.0, 0.0)
	_shift(camp, "A2", a2_shift)


## The junkyard dressing was authored in old Level 2 space, where the gap stood at the origin.
func _place_junk(gap: Node3D, from_old_pit: Transform3D) -> void:
	var junk: Node = get_node_or_null(^"JunkDressing")
	if junk == null:
		return
	for group: String in ["Catwalk", "A2"]:
		var old_group: Node = junk.get_node_or_null(NodePath(group))
		if old_group != null:
			_remove(old_group)
	var yard: Node3D = junk.get_node_or_null(^"RiggersGap") as Node3D
	if yard != null:
		_trim_to_kept(yard)
		yard.transform = gap.transform
	var crusher: Node3D = junk.get_node_or_null(^"A1") as Node3D
	if crusher != null:
		crusher.transform = from_old_pit


func _move_to(layer: Node, path: String, spot: Vector3) -> void:
	var item: Node3D = layer.get_node_or_null(NodePath(path)) as Node3D
	if item != null:
		item.position = spot


func _shift(layer: Node, path: String, by: Vector3) -> void:
	var item: Node3D = layer.get_node_or_null(NodePath(path)) as Node3D
	if item != null:
		item.position += by


func _ready() -> void:
	_ambience = get_node_or_null(ambience_path)
	_wreck = get_node_or_null(wreck_path) as Node3D
	_drop_flat_shadows(self)
	FlushTrim.lift(self, FLUSH_TRIMS)
	# Contract `tool-unlocks`: Level 1 starts with no tools, so the grapple pocket is seen shut on a first run.
	# A replay adds every tool earned since (#1074).
	var unlocks: Node = get_node_or_null(^"Player/ToolUnlocks")
	if unlocks != null:
		unlocks.call(&"start_with", START_TOOLS + ToolUnlocks.earned_tools(Progress.shared()))
	InkHullMerge.merge(self)
	_build_bounds()
	# #2154: the walk's picture-only fixes.
	Reveal.light_yard(get_node_or_null(^"RiggersGap") as Node3D, Reveal.GAP_LIGHTS)
	Reveal.light_yard(get_node_or_null(^"CrusherPit") as Node3D, Reveal.PIT_LIGHTS)
	Reveal.paint_over_stand_in_signs(self)
	_setup_streaming()
	# Read now: once this level runs, play time counts up and the check no longer holds.
	if Flyover.is_new_game_start(scene_file_path, get_node_or_null(^"/root/SaveSlots"), Progress.shared()):
		_play_new_game_flyover.call_deferred()


## Only the level being played opens with it, not one a test or a proof rig instanced.
func _play_new_game_flyover() -> void:
	if is_inside_tree() and get_tree().current_scene == self:
		play_flyover()


## #2027: takes the player's camera for the 8 s flyover; the controls wake when it lands.
func play_flyover() -> Flyover:
	var flyover := Flyover.new()
	flyover.name = "Flyover"
	add_child(flyover)
	flyover.begin(self)
	return flyover


## Every piece drawn, for a camera in the air. `restore_streaming` undoes it.
func show_all_pieces() -> void:
	for piece_name: String in PIECE_ORDER:
		var piece := get_node_or_null(NodePath(piece_name)) as Node3D
		if piece != null:
			piece.visible = true


func restore_streaming() -> void:
	if _streaming != null:
		_streaming.update(_piece_index)


func _build_bounds() -> void:
	var body := StaticBody3D.new()
	body.name = "Bounds"
	for box: Array in BOUNDS:
		var lo: Vector3 = box[0]
		var hi: Vector3 = box[1]
		var shape := BoxShape3D.new()
		shape.size = hi - lo
		var node := CollisionShape3D.new()
		node.shape = shape
		node.position = (lo + hi) * 0.5
		body.add_child(node)
	add_child(body)


func _setup_streaming() -> void:
	# The wreck is seen from the whole route, so it must not switch off with the Windmill Basin.
	if _wreck != null and _wreck.get_parent() != self:
		_wreck.reparent(self, true)
		_wreck.name = WRECK_HOME
		# Only a direction for the groans now: its blockout beams stood in front of the team's wreck (`WreckBackdrop`).
		_wreck.visible = false
	# So is the sun: the onboarding's one lights the whole level.
	var sun: Node = get_node_or_null(^"Onboarding/DirectionalLight3D")
	if sun != null:
		sun.reparent(self, true)
	var pieces: Array[Node3D] = []
	for i: int in PIECE_ORDER.size():
		var piece := get_node_or_null(NodePath(PIECE_ORDER[i])) as Node3D
		if piece != null:
			pieces.append(piece)
			_piece_starts.append(PIECE_STARTS[i])
	_player = get_node_or_null(^"Player") as Node3D
	_streaming = LevelStreaming.new(pieces, 1)
	_stream_to_player()


## The piece the player stands in (route order); the pieces beside it stay on.
func current_piece_index() -> int:
	return _piece_index


## Re-evaluates the player's piece and switches the pieces if it changed (also called at level start).
func _stream_to_player() -> void:
	if _streaming == null:
		return
	var z: float = _player.global_position.z if _player != null else 0.0
	var idx: int = LevelStreaming.index_for_z(_piece_starts, z)
	if idx != _piece_index:
		_piece_index = idx
		_streaming.update(idx)


func _process(_delta: float) -> void:
	_stream_to_player()
	if _ambience == null or _wreck == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		# The wreck is hundreds of metres away; groans would be inaudible there, so point at it from 30-80 m.
		var to_wreck: Vector3 = _wreck.global_position - cam.global_position
		_ambience.set("wreck_offset", to_wreck.normalized() * clampf(to_wreck.length(), 30.0, 80.0))


## #782: floors, ceilings, scatter and tiny CSG pieces stop casting into the sun's shadow map; walls and
## cover keep casting. Per-piece pass so the piece scenes stay untouched.
const NO_SHADOW_WORDS: Array[String] = ["floor", "ceiling", "scatter", "litter", "laundry", "decal", "silt", "rubble", "debris"]


func _drop_flat_shadows(root: Node) -> void:
	for n: Node in root.find_children("*", "CSGShape3D", true, false):
		var csg := n as CSGShape3D
		var lower: String = String(csg.name).to_lower()
		var off: bool = false
		for w: String in NO_SHADOW_WORDS:
			if w in lower:
				off = true
		if not off and csg is CSGBox3D:
			var s: Vector3 = (csg as CSGBox3D).size * csg.global_transform.basis.get_scale().abs()
			off = maxf(s.x, maxf(s.y, s.z)) < 1.0
		if off:
			csg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var dims: Vector3 = ((mi.global_transform * mi.mesh.get_aabb()) as AABB).size
		if maxf(dims.x, maxf(dims.y, dims.z)) < 1.0:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
