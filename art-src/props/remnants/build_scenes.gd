extends Node
## Turns art-src/props/remnants/glb/<id>.glb into game/art/props/remnants/<id>.tscn (#654).
## Each scene is one MeshInstance3D named Model with remnant_trim.tres on its surface.
## Runs as a scene script (the swarm's agent-tools cannot run bare Godot scripts): copy it to
## game/_build_tmp.gd, add a Node scene game/_build_tmp.tscn that uses it, point a capture spec at that scene,
## run it once, then delete the temporary files. Needs `godot --import` to have run so remnant_trim.tres loads.

const IDS := ["ration_tag", "boot", "wedding_wire", "work_card", "radio_battery", "tin_cup", "spectacles", "key_ring", "spoon", "dog_tag"]
const SRC := "art-src/props/remnants/glb/%s.glb"
const OUT := "res://art/props/remnants/%s.tscn"


func _ready() -> void:
	var mat := load("res://art/props/remnants/remnant_trim.tres") as Material
	var fail := 0
	for id in IDS:
		var path: String = SRC % id
		var bytes := FileAccess.get_file_as_bytes(ProjectSettings.globalize_path("res://") + "../" + path)
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if bytes.is_empty() or doc.append_from_buffer(bytes, "", state) != OK:
			printerr("cannot read ", path)
			fail += 1
			continue
		var scene := doc.generate_scene(state)
		var mi := _find_mesh(scene)
		if mi == null:
			printerr("no mesh in ", id)
			fail += 1
			continue
		var mesh: ArrayMesh = mi.mesh.duplicate()
		mesh.resource_name = id
		mesh.surface_set_material(0, mat)
		var root := MeshInstance3D.new()
		root.name = "Model"
		root.mesh = mesh
		var packed := PackedScene.new()
		packed.pack(root)
		var err := ResourceSaver.save(packed, OUT % id)
		var tris := 0
		for s in mesh.get_surface_count():
			tris += mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3
		print("%s: save=%d tris=%d aabb=%s" % [id, err, tris, mesh.get_aabb()])
		scene.free()
		root.free()
	print("BUILD_DONE failures=", fail)


func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := _find_mesh(c)
		if r != null:
			return r
	return null
