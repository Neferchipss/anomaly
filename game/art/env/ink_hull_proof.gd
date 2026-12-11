extends Node3D
## Proof scene for #793: one large prop at 5, 15 and 30 m from the camera. `legacy` rebuilds the old
## look (ink as `next_pass` on every surface) to compare against the hull child.

const CISTERN := preload("res://art/env/level1/dry_cistern_prop.gd")
const BAZAAR := preload("res://art/env/level3/bazaar_prop.gd")
const DISTANCES := [5.0, 15.0, 30.0]

@export var legacy: bool = false


func _ready() -> void:
	for i: int in DISTANCES.size():
		var d: float = DISTANCES[i]
		var a: Node3D = CISTERN.new()
		a.glb_path = "res://art/env/level1/cover_trough.glb"
		a.position = Vector3(-1.6, 0.0, -d)
		add_child(a)
		var b: Node3D = BAZAAR.new()
		b.glb_path = "res://art/env/level3/l3_op_barrier.glb"
		b.position = Vector3(1.6, 0.0, -d)
		add_child(b)
	if legacy:
		await get_tree().process_frame
		_make_legacy(self)


func _make_legacy(root: Node) -> void:
	var ink := InkHull.ink_material(0.02)
	for n: Node in root.find_children("InkHull", "MultiMeshInstance3D", true, false):
		n.get_parent().remove_child(n)
		n.free()
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s: int in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(s)
			if m != null:
				m = m.duplicate()
				m.next_pass = ink
				mi.set_surface_override_material(s, m)
