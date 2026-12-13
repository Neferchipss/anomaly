extends Node3D
## #781 proof: Level 2 seen from the Slanted Bazaar's entrance. The first shot has the new prop ranges cleared
## (the "before"), the second has them back. Prints the draw items in range for both, and how many of the
## Bazaar's own meshes are out of range from viewpoints inside its arena.

const EYE := Vector3(0.0, 1.8, -28.5)
const BazaarProp := preload("res://art/env/level3/bazaar_prop.gd")

var _level: Node = null
var _ranges: Dictionary = {}  # MeshInstance3D -> the range the prop set
var _frame: int = 0


func _ready() -> void:
	_level = (load("res://levels/level2/level_2.tscn") as PackedScene).instantiate()
	add_child(_level)


func _process(_d: float) -> void:
	_frame += 1
	if _frame == 4:
		_clear_ranges()
	if _frame == 30:
		_report("BEFORE")
	if _frame == 80:
		for mi: MeshInstance3D in _ranges:
			mi.visibility_range_end = _ranges[mi]
		_report("AFTER")
		_report_inside()
		_report_far()


## How many prop meshes the whole level has past their range from the entrance, and how many of those belong to
## a piece that Level 2 has not already hidden.
func _report_far() -> void:
	var far := 0
	var far_shown := 0
	for mi: MeshInstance3D in _ranges:
		if not _in_range(mi, EYE):
			far += 1
			if mi.is_visible_in_tree():
				far_shown += 1
	print("RANGE_PROOF from entrance: %d prop meshes, %d past their range, %d of those in a shown piece" % [_ranges.size(), far, far_shown])
	var start := (_level.find_child("PlayerSpawn", true, false) as Node3D).global_position
	var from_start := 0
	for mi: MeshInstance3D in _ranges:
		if not _in_range(mi, start):
			from_start += 1
	print("RANGE_PROOF from Level 2 start %s: %d of %d prop meshes past their range" % [start, from_start, _ranges.size()])


func _clear_ranges() -> void:
	for n: Node in _level.find_children("*", "Node3D", true, false):
		if n.get_script() != BazaarProp:
			continue
		for m: Node in n.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			_ranges[mi] = mi.visibility_range_end
			mi.visibility_range_end = 0.0


func _in_range(g: GeometryInstance3D, from: Vector3) -> bool:
	if g.visibility_range_end <= 0.0:
		return true
	var centre: Vector3 = (g.global_transform * g.get_aabb()).get_center()
	return from.distance_to(centre) <= g.visibility_range_end


func _report(label: String) -> void:
	var items := 0
	for n: Node in _level.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree() or not _in_range(g, EYE):
			continue
		var mesh: Mesh = null
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
			mesh = (g as MultiMeshInstance3D).multimesh.mesh
		if mesh != null:
			items += mesh.get_surface_count()
	print("RANGE_PROOF %s: draw_items_in_range=%d draw_calls_in_frame=%d" % [
		label, items, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])


func _report_inside() -> void:
	var bazaar := _level.get_node("A1SlantedBazaar") as Node3D
	# Entrance, middle and exit door of the arena, at eye height (Bazaar-local).
	for spot: Vector3 in [Vector3(0, 6.3, 24.0), Vector3(0, 1.6, 0.0), Vector3(0, 0.6, -22.0)]:
		var total := 0
		var hidden := 0
		for mi: MeshInstance3D in _ranges:
			if bazaar.is_ancestor_of(mi):
				total += 1
				if not _in_range(mi, bazaar.to_global(spot)):
					hidden += 1
		print("RANGE_PROOF inside arena at %s: %d of %d Bazaar prop meshes out of range" % [spot, hidden, total])
