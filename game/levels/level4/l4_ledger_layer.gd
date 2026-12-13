class_name L4LedgerLayer
extends Node3D
## Level 4's fun layer (#664, D-006 proposal C): the marked props, Remnants, Secrets and signs placed on
## top of the walked pieces. Positions are in Level 4 space (the route runs along -Z, see `README.md`).
## Code does two jobs. (1) The two arenas' low sandbag slabs are CSG boxes the arena tests measure, so each
## slab is swapped for a row of 1.1 m `cover_crate` Breakables placed from the slab's own transform; the slab
## stops colliding and hides, and its kit-dressing twin is freed. (2) The padlock hangs on its door, so it
## goes when the door opens.

const LEVEL_ID := &"level_4"
const CoverCrateScene := preload("res://systems/breakable/cover_crate.tscn")
const PropArt := preload("res://art/props/breakables/breakable_prop.gd")
const CRATE_M := 1.1
## Arena id -> slab paths (from the parent Level 4) swapped for cover crates.
const COVER_SLABS := {
	&"l4_a1_checkpoint_rampart": [
		"A1CheckpointRampart/Geometry/Cover/Sandbags_SW", "A1CheckpointRampart/Geometry/Cover/Sandbags_SE",
		"A1CheckpointRampart/Geometry/Cover/Sandbags_NW", "A1CheckpointRampart/Geometry/Cover/Sandbags_NE",
	],
	&"l4_a2_killing_yard": [
		"A2KillingYard/Geometry/Cover/Barrier1", "A2KillingYard/Geometry/Cover/Barrier2",
		"A2KillingYard/Geometry/Cover/Barrier3", "A2KillingYard/Geometry/Cover/Barrier4",
		"A2KillingYard/Geometry/Cover/Barrier5", "A2KillingYard/Geometry/Cover/Barrier6",
	],
}


func _ready() -> void:
	var open_pocket: Node = get_node_or_null(^"Secrets/OpenSecret")
	var padlock: Node = get_node_or_null(^"Secrets/OpenSecret/Padlock")
	if open_pocket != null and padlock != null:
		open_pocket.connect(&"opened", padlock.queue_free)
	var host: Node = get_parent()
	var holder: Node3D = get_node_or_null(^"Breakables") as Node3D
	if host == null or holder == null:
		return
	for arena_id: StringName in COVER_SLABS:
		for path: String in COVER_SLABS[arena_id]:
			var slab := host.get_node_or_null(NodePath(path)) as Node3D
			if slab is CSGBox3D:
				var box := slab as CSGBox3D
				box.use_collision = false
				_swap_slab(host, holder, slab, box.size, path, arena_id)
			elif slab is MeshInstance3D:
				# Baked arena (#792): the slab is a kept mesh, its box is the shape of the same name in BakedCollision
				# (the piece root's, or beside the slab when its group was baked as its own scope, #1792).
				var shape := slab.get_parent().get_node_or_null(NodePath("BakedCollision/%s" % slab.name)) as CollisionShape3D
				if shape == null:
					shape = host.get_node_or_null(NodePath("%s/BakedCollision/%s" % [path.get_slice("/", 0), slab.name])) as CollisionShape3D
				if shape != null and shape.shape is BoxShape3D:
					shape.disabled = true
					_swap_slab(host, holder, slab, (shape.shape as BoxShape3D).size, path, arena_id)
	for group: String in ["Breakables", "Secrets", "Signs", "Remnants"]:
		var node: Node = get_node_or_null(NodePath(group))
		if node != null:
			_no_shadows(node)


func _swap_slab(host: Node, holder: Node3D, slab: Node3D, size: Vector3, path: String, arena_id: StringName) -> void:
	var along_x: bool = size.x >= size.z
	var length: float = size.x if along_x else size.z
	var count: int = maxi(1, roundi(length / CRATE_M))
	var step: float = length / float(count)
	var axis: Vector3 = Vector3.RIGHT if along_x else Vector3.BACK
	for i: int in count:
		var crate := CoverCrateScene.instantiate() as Breakable
		crate.name = "Cover_%s_%d" % [slab.name, i]
		crate.level_id = LEVEL_ID
		crate.arena_id = arena_id
		# one plain kit crate, no ink pass and no hidden broken twin: two dozen of them are a lot of draw items
		crate.use_kit_art = false
		var art: Node3D = PropArt.new()
		art.kind = "crate"
		art.outline = false
		art.name = "Visual"
		art.scale = Vector3.ONE * (1.1 / 0.9)
		crate.add_child(art)
		var offset: float = (float(i) + 0.5) * step - length / 2.0
		# a Breakable's origin is its bottom centre; the slab's centre is half its height up
		var at: Vector3 = axis * offset + Vector3.DOWN * (size.y / 2.0)
		# placed before it enters the tree, so the physics body never sits at the origin on its first step
		var world := Transform3D(slab.global_basis, slab.global_transform * at)
		crate.transform = holder.global_transform.affine_inverse() * world
		holder.add_child(crate)
	slab.visible = false
	var dressing := host.get_node_or_null(NodePath(path.replace("/Geometry/", "/Dressing/"))) as Node3D
	if dressing != null:
		# freed, not hidden: a hidden mesh still counts against the level's perf budget
		dressing.queue_free()


## Perf trim: small props throw no shadows.
func _no_shadows(root: Node) -> void:
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
