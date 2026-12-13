extends RefCounted
## Arena cover rules (Task #1210). DESIGN.md (Arena rules): "cover only 1.1 m or 2.2 m, open-backed".
## Over all nine arenas, every free-standing collider (cover or prop, under any parent) whose own height
## is 0.8-3.0 m must be 1.1 m or 2.2 m tall (a cap box stacked on top counts), and must be open-backed:
## on one horizontal axis of the piece BOTH opposite sides have a standing spot (a 0.3 m sphere fits 0.4 m
## under the top, 0.7 m off the face) with a clear 1.5 m run away from the piece. A piece jammed against a wall or
## another piece on one side, or inside an L / U pocket, has no such pair and fails.
## Exempt: the arena shell and platforms the player walks on (floors, walls, ramps, berms, terraces,
## container tiers, perches, ledges, bridges, doors, spawn-chute casings, ceilings, trusses, lips) and
## anything under 0.8 m (breakables, trim, sandbag rows) or over 3 m.

const SCENES: Array[String] = [
	"res://levels/level1/l1_a1_dry_cistern.tscn",
	"res://levels/level1/l1_a2_windmill_basin.tscn",
	"res://levels/level2/l2_a1_crusher_pit.tscn",
	"res://levels/level2/l2_a2_hanging_derrick.tscn",
	"res://levels/level3/l3_a1_slanted_bazaar.tscn",
	"res://levels/level3/l3_a2_overpass_plaza.tscn",
	"res://levels/level4/l4_a1_checkpoint_rampart.tscn",
	"res://levels/level4/l4_a2_killing_yard.tscn",
	"res://levels/level5/l5_a1_furnace_foundry.tscn",
]
const COVER_HEIGHTS: Array[float] = [1.1, 2.2]
const HEIGHT_TOLERANCE_M := 0.05
const MIN_CHECKED_M := 0.8
const MAX_CHECKED_M := 3.0
const SPOT_OFFSET_M := 0.7
const SPOT_RADIUS_M := 0.3
const RUN_M := 1.5
## Path segments (lower case, substring match on any node name from the scene root) that mark the shell
## or a walkable platform rather than cover.
const SHELL_WORDS: Array[String] = [
	"floor", "wall", "ramp", "berm", "terrace", "dune", "container", "perch", "overpass", "ledge",
	"containment", "door", "spawnpoints", "casing", "street", "gantry", "bridge", "truss", "entry",
	"exitstub", "lip", "ceiling", "roof", "header", "lintel", "pillar", "slab", "bunkers", "shutter",
]
## Leaf node names that are shell even under a non-shell parent (the leaf is the collider itself).
const LEAF_WORDS: Array[String] = [
	"floor", "wall", "ramp", "ceiling", "lip", "roof", "header", "lintel", "pillar", "slab", "deck", "terrace",
	"abutment", "span", "slope", "hutch", "truss_", "mast",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_cover_is_1_1_or_2_2_and_open_backed_in_all_nine_arenas() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for scene_path: String in SCENES:
		var packed: PackedScene = load(scene_path) as PackedScene
		if packed == null:
			fail("cannot load %s" % scene_path)
			continue
		var inst: Node3D = packed.instantiate() as Node3D
		tree.root.add_child(inst)
		for _i: int in range(4):
			await tree.physics_frame
		var pieces: Array[Dictionary] = _collect(inst, inst)
		var checked := 0
		for p: Dictionary in pieces:
			_stack_caps(p, pieces)
		for p: Dictionary in pieces:
			var h: float = p["h"]
			if h < MIN_CHECKED_M or h > MAX_CHECKED_M:
				continue
			checked += 1
			var label := "%s %s" % [scene_path.get_file(), p["path"]]
			var ok_height := false
			for want: float in COVER_HEIGHTS:
				if absf(h - want) <= HEIGHT_TOLERANCE_M:
					ok_height = true
			if not ok_height:
				fail("%s is %.2f m tall, cover must be 1.1 or 2.2 m" % [label, h])
			var why: String = _open_backed(inst, p)
			if why != "":
				fail("%s has no axis with both opposite sides open (pocket): %s" % [label, why])
		if checked < 4:
			fail("%s: only %d cover pieces were checked, the collector is not seeing the arena" % [scene_path.get_file(), checked])
		tree.root.remove_child(inst)
		inst.free()


## All box / cylinder colliders that are not shell, as {path, c (centre), ax, az (unit horizontal axes),
## hx, hz (half extents along them), base, top, h, round}.
func _collect(root: Node, n: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p: Dictionary = _piece(root, n)
	if not p.is_empty():
		out.append(p)
	for c: Node in n.get_children():
		out.append_array(_collect(root, c))
	return out


func _piece(root: Node, n: Node) -> Dictionary:
	var local := Vector3.ZERO
	var is_round := false
	if n is CSGBox3D:
		var b := n as CSGBox3D
		if not b.use_collision or b.operation != CSGShape3D.OPERATION_UNION:
			return {}
		local = b.size
	elif n is CSGCylinder3D:
		var cy := n as CSGCylinder3D
		if not cy.use_collision or cy.operation != CSGShape3D.OPERATION_UNION:
			return {}
		local = Vector3(cy.radius * 2.0, cy.height, cy.radius * 2.0)
		is_round = true
	elif n is CollisionShape3D and (n.get_parent() is StaticBody3D or n.get_parent() is AnimatableBody3D) and (n as CollisionShape3D).shape != null:
		var shape: Shape3D = (n as CollisionShape3D).shape
		if shape is BoxShape3D:
			local = (shape as BoxShape3D).size
		elif shape is CylinderShape3D:
			local = Vector3((shape as CylinderShape3D).radius * 2.0, (shape as CylinderShape3D).height, (shape as CylinderShape3D).radius * 2.0)
			is_round = true
		elif shape is ConvexPolygonShape3D and n.has_meta(&"csg_path"):
			# A baked CSGCylinder3D (#791).
			var bounds := AABB()
			for point: Vector3 in (shape as ConvexPolygonShape3D).points:
				bounds = bounds.expand(point)
			local = bounds.size
			is_round = true
		else:
			return {}
	else:
		return {}
	var path := String(root.get_path_to(n))
	if n.has_meta(&"csg_path"):
		path = String(n.get_meta(&"csg_path"))
	var parts: PackedStringArray = path.to_lower().split("/")
	# A generic CollisionShape3D is named after its body, so its body is the leaf. A baked arena (#1045,
	# tools/bake_csg.gd) keeps each old CSG piece's name on its CollisionShape3D, so that name stays the leaf.
	if n is CollisionShape3D and String(n.name).to_lower().begins_with("collisionshape"):
		parts.remove_at(parts.size() - 1)
	for i: int in range(parts.size()):
		var is_leaf: bool = i == parts.size() - 1
		for word: String in (LEAF_WORDS if is_leaf else SHELL_WORDS):
			if parts[i].contains(word):
				return {}
	var gt: Transform3D = (n as Node3D).global_transform
	var sx: float = gt.basis.x.length()
	var sy: float = gt.basis.y.length()
	var sz: float = gt.basis.z.length()
	var ax := Vector3(gt.basis.x.x, 0.0, gt.basis.x.z).normalized()
	var az := Vector3(gt.basis.z.x, 0.0, gt.basis.z.z).normalized()
	var h: float = local.y * sy
	return {
		"path": path, "c": gt.origin, "ax": ax, "az": az,
		"hx": local.x * sx * 0.5, "hz": local.z * sz * 0.5,
		"base": gt.origin.y - h * 0.5, "top": gt.origin.y + h * 0.5, "h": h, "round": is_round,
	}


## A cap box sitting on a piece (same footprint, base on its top) adds its height: the pier + cap is one 2.2 m pier.
func _stack_caps(p: Dictionary, all: Array[Dictionary]) -> void:
	for q: Dictionary in all:
		if q == p:
			continue
		if absf(float(q["base"]) - float(p["top"])) > 0.06:
			continue
		var d: Vector3 = (q["c"] as Vector3) - (p["c"] as Vector3)
		var dx: float = absf(d.dot(p["ax"] as Vector3))
		var dz: float = absf(d.dot(p["az"] as Vector3))
		if dx <= float(p["hx"]) + 0.05 and dz <= float(p["hz"]) + 0.05 and float(q["h"]) < MIN_CHECKED_M:
			p["h"] = float(p["h"]) + float(q["h"])
			p["top"] = float(p["top"]) + float(q["h"])


## "" when open-backed, else which spots are blocked (for the failure message).
func _open_backed(scene: Node3D, p: Dictionary) -> String:
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var y: float = float(p["top"]) - 0.4
	var c: Vector3 = p["c"]
	var why: PackedStringArray = []
	for axis: String in ["ax", "az"]:
		var dir: Vector3 = p[axis]
		var half: float = float(p["hx"]) if axis == "ax" else float(p["hz"])
		var both := true
		for sign_v: float in [1.0, -1.0]:
			var d: Vector3 = dir * sign_v
			var spot := Vector3(c.x, y, c.z) + d * (half + SPOT_OFFSET_M)
			if not _spot_clear(space, spot):
				both = false
				why.append("%s%s spot (%.1f, %.1f) is inside a collider" % ["+" if sign_v > 0.0 else "-", axis, spot.x, spot.z])
			elif not _run_clear(space, spot, spot + d * RUN_M):
				both = false
				why.append("%s%s run from (%.1f, %.1f) is blocked within %.1f m" % ["+" if sign_v > 0.0 else "-", axis, spot.x, spot.z, RUN_M])
		if both:
			return ""
	return "; ".join(why)


func _spot_clear(space: PhysicsDirectSpaceState3D, spot: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = SPOT_RADIUS_M
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, spot)
	q.collide_with_areas = false
	return space.intersect_shape(q, 1).is_empty()


func _run_clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = false
	return space.intersect_ray(q).is_empty()
