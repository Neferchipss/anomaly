class_name L5LedgerLayer
extends Node3D
## Level 5's fun layer (#665, D-006 proposal C): the marked props, Remnants, Secrets and signs placed on
## top of the three walked pieces. Positions are in Level 5 space (the pieces run along -Z and down, see
## `README.md`). The one job code has here: the Furnace Foundry's four low cover boxes are kept as their own
## meshes by the bake (`tools/bake_csg.gd --keep=`), with their colliders in the piece's `BakedCollision`, so
## each `CoverCrate_*` Breakable sits exactly on one and takes over its collision; breaking the Breakable
## hides the mesh too, and restoring it shows the mesh again. The furnace vents are never touched.

const LEVEL_ID := &"level_5"
## Cover crate name -> the cover box (path from the parent Level 5) it replaces.
const COVER_LINKS := {
	"CoverCrate_N1": "A1Foundry/Geometry/Cover/Cover_N1",
	"CoverCrate_N2": "A1Foundry/Geometry/Cover/Cover_N2",
	"CoverCrate_S1": "A1Foundry/Geometry/Cover/Cover_S1",
	"CoverCrate_S2": "A1Foundry/Geometry/Cover/Cover_S2",
}


func _ready() -> void:
	# the padlock hangs on the door, so it goes when the door opens (it would float in the doorway)
	var open_pocket: Node = get_node_or_null(^"Secrets/OpenSecret")
	var padlock: Node = get_node_or_null(^"Secrets/OpenSecret/Padlock")
	if open_pocket != null and padlock != null:
		open_pocket.connect(&"opened", padlock.queue_free)
	var host: Node = get_parent()
	if host == null:
		return
	for crate_name: String in COVER_LINKS:
		var crate: Node = get_node_or_null(NodePath("Breakables/" + crate_name))
		var box := host.get_node_or_null(NodePath(COVER_LINKS[crate_name])) as MeshInstance3D
		if crate == null or box == null:
			continue
		var shape := host.get_node_or_null(NodePath("A1Foundry/BakedCollision/" + box.name)) as CollisionShape3D
		if shape != null:
			shape.disabled = true
		crate.connect(&"broken", func(_prop: Node) -> void: box.visible = false)
		crate.connect(&"restored", func() -> void: box.visible = true)
