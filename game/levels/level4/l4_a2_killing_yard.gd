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
	_use_lite_meshes()
	_strip_small_shadows()
	if not Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.connect(_on_wave_started)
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


func _exit_tree() -> void:
	if Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.disconnect(_on_wave_started)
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
	_set_annex_roof(true)
	for shutter: BlastShutterScript in get_bunker_shutters():
		shutter.lock(true)
