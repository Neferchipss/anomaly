extends SceneTree
## CSG baker: turns a greybox piece built from CSG boxes into a few merged meshes plus simple colliders.
##
## Why: every CSG box is its own CSG root, so it is its own draw call, shadow caster and trimesh collider, rebuilt on
## the CPU at every load (playtest/perf-audit.md finding 7). The baked piece looks and collides the same, loads fast.
##
## What it does to a piece scene (the "blockout", which keeps the CSG and is never instanced in the game):
## - every CSG shape that is a root (plain unions only) is read through `CSGShape3D.get_meshes()`, the same mesh the
##   renderer draws today, and merged into one `MeshInstance3D` per (material, cast_shadow) under `BakedMeshes`;
## - every CSG with `use_collision` becomes one `CollisionShape3D` under one `StaticBody3D` named `BakedCollision`
##   (same transform; a `BoxShape3D` of the same size for a `CSGBox3D`, a `ConvexPolygonShape3D` of the mesh points for
##   anything else, never a trimesh), collision layer/mask copied (1/1 on main);
## - the CSG nodes are removed; everything else (markers, lights, props, instanced scenes) stays at its path.
## - A CSG with art hung on it (non-CSG children) leaves a `Node3D` of the same name holding that art. A CSG with
##   `layers = 0` (collision only, the art draws instead) is collided but not drawn.
## - A "scope" is a node path (relative to the piece root) that stays its own group: its own merged meshes and its own
##   `StaticBody3D`, so a script that finds or strips that node (`Level1.STRIP`, `wreck_path`) takes all of it along. A
##   scope that is itself a CSG node becomes a `StaticBody3D` with the same name, transform and parent.
## - A "kept" CSG (a part something finds by name, like a gun barrel) is not merged: it draws as its own
##   `MeshInstance3D` under its old name and path. Its collision, if any, goes into `BakedCollision` like the others.
## - A "trimesh" CSG collides with its mesh triangles, as CSG does, instead of a solid box or hull: for the rare part
##   where that difference shows (a body spawned touching it, like a Kite on its bracket). Keep these few.
## - Collision shape nodes are named after their CSG node (flat, under `BakedCollision`); a repeated name gets the parent
##   names in front (`NWWall_LeftLower`). Tests read size and position of a named piece from that shape.
##
## Run headless (from the repo root):
##   godot --headless --path game --script res://tools/bake_csg.gd -- <blockout.tscn> <out.tscn> [--scope=Geometry/Walls/X]... [--keep=Geometry/Y/Part]... [--trimesh=Geometry/Z/Part]...
## or from a test: `await load("res://tools/bake_csg.gd").bake(tree, blockout_path, out_path, scopes)`.
## Levels 2 to 5 reuse it the same way: copy the piece to `<level>/blockout/<piece>_blockout.tscn`, run it, keep both.

const BODY_NAME := "BakedCollision"
const MESHES_NAME := "BakedMeshes"
## Set on every baked CollisionShape3D: the blockout path of its CSG node, so tests can still find it by group.
const SOURCE_META := &"csg_path"
## Vertices closer than this are one point of a convex shape.
const POINT_EPS := 0.0005


func _initialize() -> void:
	var paths: Array[String] = []
	var scopes: Array[String] = []
	var keeps: Array[String] = []
	var trimeshes: Array[String] = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scope="):
			scopes.append(arg.trim_prefix("--scope="))
		elif arg.begins_with("--keep="):
			keeps.append(arg.trim_prefix("--keep="))
		elif arg.begins_with("--trimesh="):
			trimeshes.append(arg.trim_prefix("--trimesh="))
		else:
			paths.append(arg)
	if paths.size() != 2:
		printerr("usage: --script res://tools/bake_csg.gd -- <blockout.tscn> <out.tscn> [--scope=<node path>]... [--keep=<node path>]... [--trimesh=<node path>]...")
		quit(2)
		return
	var result: Dictionary = await bake(self, paths[0], paths[1], scopes, keeps, trimeshes)
	print("bake_csg: ", result)
	quit(0 if bool(result.get("ok", false)) else 1)


## Bakes `blockout_path` into `out_path`. Returns {ok, error, csg, meshes, shapes, scopes}.
static func bake(tree: SceneTree, blockout_path: String, out_path: String, scopes: Array[String] = [],
		keeps: Array[String] = [], trimeshes: Array[String] = []) -> Dictionary:
	var packed: PackedScene = load(blockout_path) as PackedScene
	if packed == null:
		return {"ok": false, "error": "cannot load %s" % blockout_path}
	var root: Node3D = packed.instantiate() as Node3D
	if root == null:
		return {"ok": false, "error": "%s root is not a Node3D" % blockout_path}
	# The piece itself never enters the tree: its scripts must not run, or their runtime state (generated children,
	# moved nodes) would be saved into the baked scene.

	var csgs: Array[CSGShape3D] = []
	_collect_csg(root, root, csgs)
	var problems: Array[String] = []
	var groups: Dictionary = {}  # scope path ("" = main) -> Array[CSGShape3D]
	for csg: CSGShape3D in csgs:
		var err: String = _check_supported(csg)
		if not err.is_empty():
			problems.append(err)
		var scope: String = _scope_of(root, csg, scopes)
		if not groups.has(scope):
			groups[scope] = [] as Array[CSGShape3D]
		(groups[scope] as Array[CSGShape3D]).append(csg)
	for s: String in scopes:
		if root.get_node_or_null(NodePath(s)) == null:
			problems.append("scope %s does not exist" % s)
	for k: String in keeps:
		var kept: Node = root.get_node_or_null(NodePath(k))
		if not (kept is CSGShape3D) or kept is CSGCombiner3D or k in scopes:
			problems.append("keep %s is not a plain CSG node" % k)
	for t: String in trimeshes:
		if not (root.get_node_or_null(NodePath(t)) is CSGShape3D):
			problems.append("trimesh %s is not a CSG node" % t)
	if not problems.is_empty():
		root.free()
		return {"ok": false, "error": "; ".join(problems)}

	var meshes: Dictionary = await _build_meshes(tree, csgs)
	var stats := {"csg": csgs.size(), "meshes": 0, "shapes": 0, "scopes": groups.size()}
	# Scopes first (deepest paths), the main group last, so a scope node is intact while its group is read.
	var order: Array = groups.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for scope: String in order:
		var members: Array[CSGShape3D] = groups[scope]
		var err: String = _bake_group(root, scope, members, meshes, stats, keeps, trimeshes)
		if not err.is_empty():
			root.free()
			return {"ok": false, "error": err}

	# Everything new is owned by the root so it is saved.
	_own_all(root, root)
	var out: PackedScene = PackedScene.new()
	var pack_err: int = out.pack(root)
	if pack_err != OK:
		root.free()
		return {"ok": false, "error": "pack failed: %d" % pack_err}
	root.free()
	var save_err: int = ResourceSaver.save(out, out_path)
	if save_err != OK:
		return {"ok": false, "error": "save failed: %d" % save_err}
	stats["ok"] = true
	stats["error"] = ""
	return stats


## The mesh each CSG shape draws, built on scratch copies in the tree (CSG builds its mesh on the next frame).
static func _build_meshes(tree: SceneTree, csgs: Array[CSGShape3D]) -> Dictionary:
	var scratch := Node3D.new()
	var copies: Dictionary = {}  # instance id of the original -> copy
	for csg: CSGShape3D in csgs:
		var copy: CSGShape3D = csg.duplicate(Node.DUPLICATE_USE_INSTANTIATION) as CSGShape3D
		copy.transform = Transform3D.IDENTITY
		copy.visible = true  # a hidden node (a toggled slag floor) is still baked; its holder keeps `visible`
		scratch.add_child(copy)
		copies[csg.get_instance_id()] = copy
	tree.root.add_child(scratch)
	await tree.process_frame
	await tree.process_frame
	var out: Dictionary = {}
	for id: int in copies:
		var parts: Array = (copies[id] as CSGShape3D).get_meshes()
		if parts.size() >= 2 and parts[1] is Mesh:
			out[id] = (parts[1] as Mesh).duplicate()
	scratch.free()
	return out


## Transform of `node` relative to `root`, from the stored transforms (the piece is not in the tree).
static func _relative(node: Node3D, root: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


static func _collect_csg(node: Node, root: Node, into: Array[CSGShape3D]) -> void:
	for child: Node in node.get_children():
		# Only this scene's own nodes: an instanced scene (crate, door) keeps its own CSG, if any.
		if child.owner != root:
			continue
		if child is CSGShape3D:
			into.append(child as CSGShape3D)
		# A combiner is baked as one unit (its children may subtract), so its children are not collected.
		if not (child is CSGCombiner3D):
			_collect_csg(child, root, into)


static func _check_supported(csg: CSGShape3D) -> String:
	var path: String = csg.name
	if csg.get_parent() is CSGShape3D:
		return "%s is a child of a CSG node (only root unions are baked)" % path
	if csg.operation != CSGShape3D.OPERATION_UNION:
		return "%s is not a union" % path
	if csg is CSGPolygon3D:
		return "%s: %s is not supported" % [path, csg.get_class()]
	for child: Node in csg.get_children():
		if not (child is CSGShape3D):
			# Art hung on a greybox box (a facade, a kit shell): the box becomes a plain holder, see `_retire`.
			if csg is CSGCombiner3D:
				return "%s has a non-CSG child %s" % [path, child.name]
			continue
		if not (csg is CSGCombiner3D):
			return "%s has a CSG child" % path
	var b: Basis = csg.transform.basis
	if absf(b.x.length() - 1.0) > 0.001 or absf(b.y.length() - 1.0) > 0.001 or absf(b.z.length() - 1.0) > 0.001:
		return "%s is scaled; a baked shape cannot carry scale" % path
	return ""


## The scope (path relative to the root, "" = main) this node bakes into: the longest scope path that is the node
## itself or one of its ancestors.
static func _scope_of(root: Node, csg: Node, scopes: Array[String]) -> String:
	var rel: String = str(root.get_path_to(csg))
	var best: String = ""
	for s: String in scopes:
		if rel == s or rel.begins_with(s + "/"):
			if s.length() > best.length():
				best = s
	return best


static func _bake_group(root: Node3D, scope: String, members: Array[CSGShape3D], meshes_by_id: Dictionary, stats: Dictionary,
		keeps: Array[String], trimeshes: Array[String]) -> String:
	var ref: Node3D = root if scope.is_empty() else root.get_node(NodePath(scope)) as Node3D
	if ref == null:
		return "scope %s is not a Node3D" % scope
	var ref_inverse: Transform3D = _relative(ref, root).affine_inverse()

	# Group meshes by (material, cast_shadow), in the order they first appear.
	var keys: Array = []
	var tools: Dictionary = {}  # key -> SurfaceTool
	var key_material: Dictionary = {}
	var key_shadow: Dictionary = {}
	var shapes: Array = []  # [name, xform, Shape3D, source CSG path]
	var layer: int = -1
	var mask: int = -1
	var used_names: Dictionary = {}
	var combiner_meshes: Array = []  # [combiner, mesh, xform]
	var kept: Array = []  # [parent, index, MeshInstance3D]

	for csg: CSGShape3D in members:
		var xf: Transform3D = ref_inverse * _relative(csg, root)
		if not meshes_by_id.has(csg.get_instance_id()):
			# A CSG with no faces draws and collides with nothing.
			continue
		var mesh: Mesh = meshes_by_id[csg.get_instance_id()] as Mesh
		var material: Material = csg.get("material") as Material
		if csg is CSGCombiner3D:
			# A combiner (subtractions inside) keeps its own mesh and surface materials, and collides as one trimesh.
			if csg.visible or csg == ref:
				combiner_meshes.append([String(csg.name), mesh, xf, csg.cast_shadow])
		elif str(root.get_path_to(csg)) in keeps:
			var own := MeshInstance3D.new()
			own.name = csg.name
			var own_mesh: Mesh = mesh.duplicate() as Mesh
			for s: int in own_mesh.get_surface_count():
				(own_mesh as ArrayMesh).surface_set_material(s, material)
			own.mesh = own_mesh
			own.transform = csg.transform
			own.visible = csg.visible
			own.cast_shadow = csg.cast_shadow
			kept.append([csg.get_parent(), csg.get_index(), own])
		elif (csg.visible or csg == ref) and csg.layers != 0:  # a scope node's own visibility moves to its holder, below
			var key: String = "%d|%d" % [material.get_instance_id() if material != null else 0, csg.cast_shadow]
			if not tools.has(key):
				tools[key] = SurfaceTool.new()
				keys.append(key)
				key_material[key] = material
				key_shadow[key] = csg.cast_shadow
			var st: SurfaceTool = tools[key]
			for s: int in mesh.get_surface_count():
				st.append_from(mesh, s, xf)
		if csg.use_collision:
			if layer == -1:
				layer = csg.collision_layer
				mask = csg.collision_mask
			elif layer != csg.collision_layer or mask != csg.collision_mask:
				return "%s has a different collision layer/mask than the rest of %s" % [csg.name, scope if not scope.is_empty() else "the piece"]
			var shape: Shape3D = (mesh as ArrayMesh).create_trimesh_shape() if str(root.get_path_to(csg)) in trimeshes \
					else _shape_for(csg, mesh)
			var shape_name: String = _unique_name(csg, ref, used_names)
			shapes.append([shape_name, xf, shape, str(root.get_path_to(csg))])

	# Build the new nodes.
	var is_csg_scope: bool = ref is CSGShape3D
	var mesh_parent: Node3D
	var body: StaticBody3D = null
	if is_csg_scope:
		# The scope node is a CSG: swap it for a StaticBody3D with the same name, transform and place.
		var old: CSGShape3D = ref as CSGShape3D
		var parent: Node = old.get_parent()
		var index: int = old.get_index()
		var holder: Node3D
		if shapes.is_empty():
			holder = Node3D.new()
		else:
			body = StaticBody3D.new()
			holder = body
		holder.name = old.name
		holder.visible = old.visible
		holder.transform = old.transform
		parent.remove_child(old)
		parent.add_child(holder)
		parent.move_child(holder, index)
		_move_children(old, holder)
		old.free()
		mesh_parent = holder
	else:
		for m: CSGShape3D in members:
			if is_instance_valid(m):
				_retire(m)
		if not shapes.is_empty():
			body = StaticBody3D.new()
			body.name = BODY_NAME
			ref.add_child(body)
		var holder_meshes: Node3D = Node3D.new()
		holder_meshes.name = MESHES_NAME
		ref.add_child(holder_meshes)
		mesh_parent = holder_meshes
	if body != null:
		body.collision_layer = maxi(layer, 0)
		body.collision_mask = maxi(mask, 0)
		# CSG collision stays solid when section streaming disables the piece; the default (REMOVE) would not.
		body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE

	# The CSG nodes are gone by now, so each kept mesh takes its old name and place among its siblings.
	for entry: Array in kept:
		var parent: Node = entry[0] as Node
		parent.add_child(entry[2] as Node)
		parent.move_child(entry[2] as Node, mini(int(entry[1]), parent.get_child_count() - 1))
		stats["meshes"] = int(stats["meshes"]) + 1

	var number: int = 0
	for key: String in keys:
		var st: SurfaceTool = tools[key]
		var mat: Material = key_material[key] as Material
		if mat != null:
			st.set_material(mat)
		var merged: ArrayMesh = st.commit()
		if merged == null or merged.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "BakedMesh_%d_%s" % [number, _material_label(mat)]
		mi.mesh = merged
		mi.cast_shadow = key_shadow[key] as int
		mesh_parent.add_child(mi)
		number += 1
		stats["meshes"] = int(stats["meshes"]) + 1

	for entry: Array in combiner_meshes:
		var cm := MeshInstance3D.new()
		cm.name = "Baked_%s" % String(entry[0])
		cm.mesh = entry[1] as Mesh
		cm.transform = entry[2] as Transform3D
		cm.cast_shadow = entry[3] as int
		mesh_parent.add_child(cm)
		stats["meshes"] = int(stats["meshes"]) + 1

	for entry: Array in shapes:
		var cs := CollisionShape3D.new()
		cs.name = "Shape" if is_csg_scope else String(entry[0])
		cs.transform = entry[1] as Transform3D
		cs.shape = entry[2] as Shape3D
		cs.set_meta(SOURCE_META, String(entry[3]))
		body.add_child(cs)
		stats["shapes"] = int(stats["shapes"]) + 1
	return ""


## Removes a baked CSG node. One that holds art (non-CSG children) leaves a plain `Node3D` with its name, place,
## transform and visibility, so the art and every node path through it stay.
static func _retire(csg: CSGShape3D) -> void:
	var parent: Node = csg.get_parent()
	var index: int = csg.get_index()
	parent.remove_child(csg)
	if csg.get_child_count() > 0:
		var holder := Node3D.new()
		holder.name = csg.name
		holder.transform = csg.transform
		holder.visible = csg.visible
		parent.add_child(holder)
		parent.move_child(holder, index)
		_move_children(csg, holder)
	csg.free()


static func _move_children(from: Node, to: Node) -> void:
	for child: Node in from.get_children():
		# The owner is set again by _own_all; keeping it across the move only makes Godot warn.
		_disown(child, child.owner)
		from.remove_child(child)
		to.add_child(child)


static func _disown(node: Node, root: Node) -> void:
	if root != null and node.owner == root:
		node.owner = null
	for child: Node in node.get_children():
		_disown(child, root)


static func _shape_for(csg: CSGShape3D, mesh: Mesh) -> Shape3D:
	if csg is CSGBox3D:
		var box := BoxShape3D.new()
		box.size = (csg as CSGBox3D).size
		return box
	if csg is CSGCombiner3D:
		return (mesh as ArrayMesh).create_trimesh_shape()
	# A primitive that is not a box (the 8-sided cylinders): a convex hull of the mesh points, never a trimesh.
	var points: PackedVector3Array = PackedVector3Array()
	for s: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		for v: Vector3 in verts:
			var known: bool = false
			for p: Vector3 in points:
				if p.distance_to(v) < POINT_EPS:
					known = true
					break
			if not known:
				points.append(v)
	var convex := ConvexPolygonShape3D.new()
	convex.points = points
	return convex


static func _unique_name(csg: Node, ref: Node, used: Dictionary) -> String:
	var base: String = String(csg.name)
	var candidate: String = base
	var up: Node = csg.get_parent()
	while used.has(candidate) and up != null and up != ref:
		candidate = "%s_%s" % [up.name, candidate]
		up = up.get_parent()
	var n: int = 2
	while used.has(candidate):
		candidate = "%s_%d" % [base, n]
		n += 1
	used[candidate] = true
	return candidate


static func _material_label(mat: Material) -> String:
	if mat == null:
		return "none"
	var id: String = mat.resource_path.get_slice("::", 1) if "::" in mat.resource_path else ""
	if id.is_empty():
		id = mat.resource_name
	if id.is_empty():
		id = "mat"
	return id.validate_node_name()


static func _own_all(node: Node, root: Node) -> void:
	for child: Node in node.get_children():
		# A node the piece added inside an instanced scene (editable children) is only saved when that instance is
		# marked editable, and the flag is not restored on load.
		if child.owner == root and node != root:
			var inst: Node = node
			while inst != null and inst != root and inst.scene_file_path.is_empty():
				inst = inst.get_parent()
			if inst != null and inst != root:
				root.set_editable_instance(inst, true)
		# Children of an instanced scene keep their instance as owner; only new nodes (no owner) join this scene.
		if child.owner == null:
			child.owner = root
		_own_all(child, root)
