class_name L3LedgerLayer
extends Node3D
## Level 3's fun layer (#663, D-006 proposal C): the marked props, Remnants, Secrets and signs placed on
## top of the four pieces. Positions are in Level 3 space (the pieces are laid end to end along -Z).
## The one job code has here: the Slanted Bazaar's three step crates are plain CSG boxes the arena test
## measures, so each `CoverCrate_*` Breakable sits exactly on one and takes over its collision; breaking
## the Breakable hides the CSG box too, and restoring
## it shows the box again.

const LEVEL_ID := &"level_3"
## Cover crate name -> the step crate (path from the parent Level 3) it replaces.
const COVER_LINKS := {
	"CoverCrate_A1_1": "A1SlantedBazaar/Geometry/Cover/BusHull_1_StepCrate",
	"CoverCrate_A1_2": "A1SlantedBazaar/Geometry/Cover/BusHull_2_StepCrate",
	"CoverCrate_A1_3": "A1SlantedBazaar/Geometry/Cover/BusHull_3_StepCrate",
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
		var step := host.get_node_or_null(NodePath(COVER_LINKS[crate_name])) as CSGShape3D
		if crate == null or step == null:
			continue
		step.use_collision = false
		crate.connect(&"broken", func(_prop: Node) -> void: step.visible = false)
		crate.connect(&"restored", func() -> void: step.visible = true)
