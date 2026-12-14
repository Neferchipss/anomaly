class_name KillingYardController
extends Node3D
## Level 4 Arena 2 (The Killing Yard) scene controller.
## When Wave 3 begins a tremor from the wreck blows both east Munitions Bunker `BlastShutter`s open:
## the yard grows by 15 m, a flank loop and a supply cache open, and the Brute and Herald stride out.
## Re-locks the bunker on arena reset and triggers `SpawnChute` tells for each wave.

const ArenaScript := preload("res://levels/arena/arena.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")
const BlastShutterScript := preload("res://levels/props/blast_shutter.gd")

## Emitted once per fight when the east bunker shutters begin to open.
signal bunker_opened()

## Dressing that looks solid and gets a box the size of what is drawn (node-name prefixes under `Dressing/`).
const SOLID_DRESSING: Array[String] = ["Walls/Panel", "Bunker/PanelPier", "Annex/Panel"]
## Dressing taken out of the yard (node-name prefixes under `Dressing/`): crate stacks and gantry rails could be
## walked through, and solid ones would be illegal cover or cut the deck off its hooks; the two gantry floodlights
## stood on a beam that floated at head height. Hidden here, because the baked piece keeps every blockout node.
const REMOVED_DRESSING: Array[String] = [
	"Floor/Crate", "Annex/AnnexCrate", "Gantry/Rail", "Lights/GantryFlood",
]
const FlushTrim := preload("res://levels/flush_trim.gd")
## Trim flush with the wall behind it, and how far it is lifted off (#2259).
const FLUSH_TRIMS: Dictionary = {
	"BakedMeshes/BakedMesh_5_m_wall_upper": 0.002,
	"BakedMeshes/BakedMesh_7_m_bunker": 0.004,
	"BakedMeshes/BakedMesh_8_m_lip": 0.005,
}
## Floodlights are a thin mast on spread legs: only the mast is solid.
const FLOOD_MAST_M := 0.5
## Invisible walls above the 18 m yard walls: a chain of satchel jumps tops them. `[centre, size]`, piece-local.
const SKY_WALL_FROM_M := 17.5
const SKY_WALL_TO_M := 60.0
const SKY_WALLS: Array[Rect2] = [
	Rect2(-30.2, -25.2, 1.2, 50.4), Rect2(29.0, -25.2, 1.2, 50.4),
	Rect2(-30.2, -25.2, 60.4, 1.2), Rect2(-30.2, 24.0, 60.4, 1.2),
	Rect2(44.0, -13.2, 1.2, 26.4), Rect2(29.0, -13.2, 16.2, 1.2), Rect2(29.0, 12.0, 16.2, 1.2),
]

## 1-based wave index that blows open the east bunker.
@export_range(1, 10, 1) var bunker_wave_index: int = 3
## How far the yard grows east when the bunker opens (metres).
@export var expansion_m: float = 15.0

var _bunker_open: bool = false

@onready var _arena: ArenaScript = get_node_or_null(^"Arena") as ArenaScript
@onready var _shutter_north: BlastShutterScript = get_node_or_null(^"BunkerNorthShutter") as BlastShutterScript
@onready var _shutter_south: BlastShutterScript = get_node_or_null(^"BunkerSouthShutter") as BlastShutterScript
@onready var _annex_roof: Node3D = get_node_or_null(^"Geometry/AnnexProps/AnnexRoof") as Node3D


func _ready() -> void:
	FlushTrim.lift(self, FLUSH_TRIMS)
	_use_lite_meshes()
	_strip_small_shadows()
	_add_reach_solids()
	if not Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.connect(_on_wave_started)
	if not Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.connect(_on_arena_cleared)
	if _arena != null and not _arena.arena_reset.is_connected(_on_arena_reset):
		_arena.arena_reset.connect(_on_arena_reset)


## #1793: `yard_prop.gd` reads `lite` only for MultiMesh batches, so the yard's single pieces marked `lite` swap
## here to their `kit_lite/` mesh. Only the mesh changes: transform, material and shadow setting stay as built.
func _use_lite_meshes() -> void:
	var lite_meshes: Dictionary = {}
	for piece: Node in find_children("*", "Node3D", true, false):
		if piece.get(&"lite") != true or not (piece.get(&"instances") as Array).is_empty():
			continue
		var kit: String = piece.get(&"kit")
		if not lite_meshes.has(kit):
			var source: Node = (load("res://levels/level4/kit_lite/%s_lite.glb" % kit) as PackedScene).instantiate()
			lite_meshes[kit] = (source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
			source.free()
		for n: Node in piece.find_children("*", "MeshInstance3D", true, false):
			(n as MeshInstance3D).mesh = lite_meshes[kit]


## #1148: the yard's shadow pass stays under the speed budget (300 casters). Grapple-point hardware is
## all under 0.7 m and never reads as a shadow at play distance, so it stays out of the sun's shadow map.
func _strip_small_shadows() -> void:
	var points: Node = get_node_or_null(^"GrapplePoints")
	if points == null:
		return
	for n: Node in points.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## #1981: what you see is what you hit, and nothing leaves the yard. The navmesh bake runs `_ready`, so it sees these.
func _add_reach_solids() -> void:
	var body := StaticBody3D.new()
	body.name = "ReachSolids"
	add_child(body)
	# In every assembled level (the game plays the yard in Level 3). Not on the piece standing alone under the root:
	# that is measured for its wall tops and inward lips (test_arena_wall_height.gd), and a 60 m barrier reads as wall.
	for wall: Rect2 in (SKY_WALLS if get_parent() != get_tree().root else []):
		var centre: Vector2 = wall.get_center()
		var height: float = SKY_WALL_TO_M - SKY_WALL_FROM_M
		_add_box(body, AABB(Vector3(wall.position.x, SKY_WALL_FROM_M, wall.position.y), Vector3(wall.size.x, height, wall.size.y)), "SkyWall")
	# The kerb along the west bunker roof's edge is drawn by the blockout mesh and had no collider.
	_add_box(body, AABB(Vector3(-26.0, 6.5, -9.6), Vector3(12.0, 0.6, 0.6)), "RoofKerb")
	var dressing: Node = get_node_or_null(^"Dressing")
	if dressing == null:
		return
	for prefix: String in REMOVED_DRESSING:
		var parts: PackedStringArray = prefix.split("/")
		for piece: Node in dressing.get_node(parts[0]).get_children():
			if String(piece.name).begins_with(parts[1]):
				(piece as Node3D).visible = false
	var chutes: Array[AABB] = []
	for shape: Node in find_children("*Col", "CollisionShape3D", true, false):
		if String(shape.get_path()).contains("/chute_"):
			var box := (shape as CollisionShape3D).shape as BoxShape3D
			chutes.append(_to_local_box(shape as Node3D, AABB(-box.size * 0.5, box.size)))
	for prefix: String in SOLID_DRESSING:
		var parts: PackedStringArray = prefix.split("/")
		for piece: Node in dressing.get_node(parts[0]).get_children():
			if not String(piece.name).begins_with(parts[1]):
				continue
			var drawn: AABB = _drawn_box(piece)
			# A wall panel behind a spawn chute would poke into the chute and trap what comes out of it.
			if parts[1].begins_with("Panel") and chutes.any(func(c: AABB) -> bool: return c.intersects(drawn)):
				continue
			_add_box(body, drawn, "PanelWall")
	for light: Node in dressing.get_node(^"Lights").get_children():
		if not (light as Node3D).visible:
			continue
		var drawn: AABB = _drawn_box(light)
		var at: Vector3 = drawn.get_center()
		_add_box(body, AABB(Vector3(at.x - FLOOD_MAST_M * 0.5, drawn.position.y, at.z - FLOOD_MAST_M * 0.5),
				Vector3(FLOOD_MAST_M, drawn.size.y, FLOOD_MAST_M)), "FloodMast")
	# The sandbag arcs on the two roofs: their own triangles, so the open middle of the arc stays open.
	for piece: Node in dressing.get_node(^"Roofs").get_children():
		if not String(piece.name).begins_with("Emplacement"):
			continue
		for mesh: Node in piece.find_children("*", "MeshInstance3D", true, false):
			var shape := CollisionShape3D.new()
			shape.shape = (mesh as MeshInstance3D).mesh.create_trimesh_shape()
			shape.name = "RoofSandbags"
			body.add_child(shape, true)
			shape.global_transform = (mesh as MeshInstance3D).global_transform


func _to_local_box(node: Node3D, box: AABB) -> AABB:
	return global_transform.affine_inverse() * node.global_transform * box


## Everything `piece` draws, piece-local.
func _drawn_box(piece: Node) -> AABB:
	var whole := AABB()
	var first: bool = true
	for n: Node in piece.find_children("*", "MeshInstance3D", true, false):
		var mesh := n as MeshInstance3D
		if mesh.mesh == null:
			continue
		var box: AABB = _to_local_box(mesh, mesh.mesh.get_aabb())
		whole = box if first else whole.merge(box)
		first = false
	return whole


## The name says what the box is: the arena cover rules tell walls and platforms from cover by it.
func _add_box(body: StaticBody3D, box: AABB, what: String) -> void:
	if box.size == Vector3.ZERO:
		return
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = box.size
	shape.shape = solid
	shape.position = box.get_center()
	shape.name = what
	body.add_child(shape, true)


func _exit_tree() -> void:
	if Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.disconnect(_on_wave_started)
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)
	if _arena != null and _arena.arena_reset.is_connected(_on_arena_reset):
		_arena.arena_reset.disconnect(_on_arena_reset)


## True once the east bunker has been blown open this fight.
func is_bunker_open() -> bool:
	return _bunker_open


## Both east bunker shutters (north first).
func get_bunker_shutters() -> Array[BlastShutterScript]:
	var shutters: Array[BlastShutterScript] = []
	if _shutter_north != null:
		shutters.append(_shutter_north)
	if _shutter_south != null:
		shutters.append(_shutter_south)
	return shutters


func _on_wave_started(started_arena_id: StringName, wave: int) -> void:
	if _arena == null or started_arena_id != _arena.resolved_arena_id():
		return
	if wave == bunker_wave_index and not _bunker_open:
		open_bunker()
	if wave == bunker_wave_index + 1:
		_show_wave3_pickup(true)


## #2363: a save loads a finished arena with no waves, so the clear itself must leave the bunker as the fight did.
func _on_arena_cleared(cleared_arena_id: StringName) -> void:
	if _arena == null or cleared_arena_id != _arena.resolved_arena_id():
		return
	if not _bunker_open:
		open_bunker(true)
	_show_wave3_pickup(true)


## #2260: one health pickup that appears when wave 3 is over (wave 4 starts); hidden before that and after a
## reset. Looked up each time: the arena's reset may have put a fresh copy in its place.
func _show_wave3_pickup(shown: bool) -> void:
	var pickup := get_node_or_null(^"PickupSpots/HealthSmall_AfterWave3") as Area3D
	if pickup == null:
		return
	# Already out: showing it again would redraw one the player has taken and is waiting to respawn.
	if shown and pickup.process_mode != Node.PROCESS_MODE_DISABLED:
		return
	pickup.visible = shown
	pickup.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED


## Blows the east bunker open (roof slab gone, both shutters lifting). `instant` skips the shutter animation.
func open_bunker(instant: bool = false) -> void:
	_bunker_open = true
	_set_annex_roof(false)
	for shutter: BlastShutterScript in get_bunker_shutters():
		shutter.unlock(instant)
	bunker_opened.emit()


## The tremor blows the bunker's roof slab off: it stops being solid and visible, so the open yard
## reads as having grown from above. Restored on arena reset.
func _set_annex_roof(present: bool) -> void:
	if _annex_roof == null:
		return
	_annex_roof.visible = present
	# Baked (#792): the slab is a collider body under the roof node; the blockout has a CSG slab instead.
	var body: Node = _annex_roof.get_node_or_null(^"BakedCollision")
	if body != null:
		for shape: Node in body.get_children():
			if shape is CollisionShape3D:
				(shape as CollisionShape3D).set_deferred(&"disabled", not present)
	var slab := _annex_roof.get_node_or_null(^"RoofSlab") as CSGShape3D
	if slab != null:
		slab.use_collision = present


func _on_arena_reset() -> void:
	_bunker_open = false
	_show_wave3_pickup(false)
	_set_annex_roof(true)
	for shutter: BlastShutterScript in get_bunker_shutters():
		shutter.lock(true)
