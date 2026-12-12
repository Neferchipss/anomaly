class_name LevelStreaming
extends RefCounted
## #779: a level only draws and runs what is near the player. Two levers, both reusable by Levels 2 and 3:
## 1. `apply_visibility_range` gives every dressing mesh a `visibility_range_end` by size class.
## 2. An instance turns the pieces more than `reach` pieces from the player's piece off
##    (`visible = false`, `PROCESS_MODE_DISABLED`) and back on again with their state untouched.

const SMALL_MAX_M := 1.0
const MEDIUM_MAX_M := 4.0
const SMALL_RANGE_M := 60.0
const MEDIUM_RANGE_M := 120.0
const LARGE_RANGE_M := 250.0
const RANGE_MARGIN_M := 5.0

var _pieces: Array[Node3D] = []
var _reach: int = 1
var _current: int = -1


func _init(pieces: Array[Node3D], reach: int = 1) -> void:
	_pieces = pieces
	_reach = reach


## Size class range for a mesh whose longest edge (world metres) is `longest_m`.
static func range_for_size(longest_m: float) -> float:
	if longest_m < SMALL_MAX_M:
		return SMALL_RANGE_M
	if longest_m < MEDIUM_MAX_M:
		return MEDIUM_RANGE_M
	return LARGE_RANGE_M


## Sets the visibility range on every MeshInstance3D and MultiMeshInstance3D under `root`, by the longest mesh
## edge of one instance. InkHull nodes keep their own, shorter cull. `only_unset` leaves ranged meshes alone.
static func apply_visibility_range(root: Node3D, only_unset: bool = false) -> void:
	var inv: Transform3D = root.global_transform.affine_inverse()
	var scl: Vector3 = root.global_transform.basis.get_scale().abs()
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or String(mi.name).begins_with(InkHull.HULL_NAME):
			continue
		if only_unset and mi.visibility_range_end > 0.0:
			continue
		var box: AABB = (inv * mi.global_transform) * mi.mesh.get_aabb()
		var dims: Vector3 = box.size * scl
		_set_range(mi, _longest(dims))
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null or String(mmi.name).begins_with(InkHull.HULL_NAME):
			continue
		var instance_scale: float = 0.0
		for i: int in mmi.multimesh.instance_count:
			instance_scale = maxf(instance_scale, _longest(mmi.multimesh.get_instance_transform(i).basis.get_scale()))
		var node_scale: float = _longest(mmi.global_transform.basis.get_scale())
		_set_range(mmi, _longest(mmi.multimesh.mesh.get_aabb().size) * instance_scale * node_scale)


static func _longest(v: Vector3) -> float:
	var a: Vector3 = v.abs()
	return maxf(a.x, maxf(a.y, a.z))


static func _set_range(gi: GeometryInstance3D, longest_m: float) -> void:
	gi.visibility_range_end = range_for_size(longest_m)
	gi.visibility_range_end_margin = RANGE_MARGIN_M
	gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


## Index of the piece a point at `z` is in, for pieces starting at `starts` (world z, going down the route).
static func index_for_z(starts: PackedFloat32Array, z: float) -> int:
	var idx: int = 0
	for i: int in starts.size():
		if z <= starts[i] + 0.001:
			idx = i
	return idx


func current_index() -> int:
	return _current


## Switches the pieces for a player standing in piece `index`. Cheap; call it from the boundary triggers.
## A piece with an `Arena` mid-fight stays on whatever its distance.
func update(index: int) -> void:
	_current = index
	for i: int in _pieces.size():
		var piece: Node3D = _pieces[i]
		if piece == null or not is_instance_valid(piece):
			continue
		_set_on(piece, absi(i - index) <= _reach or _fighting_in(piece))


func _fighting_in(piece: Node3D) -> bool:
	for n: Node in piece.find_children("*", "Node3D", true, false):
		if n is Arena and (n as Arena).is_active():
			return true
	return false


static func _set_on(piece: Node3D, on: bool) -> void:
	if piece.visible != on:
		piece.visible = on
	var mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if piece.process_mode != mode:
		piece.process_mode = mode
