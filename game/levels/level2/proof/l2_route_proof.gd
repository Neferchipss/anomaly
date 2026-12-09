extends Node3D
## Proof scene for #432: the assembled Level 2 with the route drawn as a bright line (HUD hidden).


func _ready() -> void:
	var lvl: Node3D = load("res://levels/level2/level_2.tscn").instantiate()
	add_child(lvl)
	await get_tree().process_frame
	var hud: Node = lvl.get_node_or_null(^"HUD")
	if hud != null:
		hud.set("visible", false)
	var pts: Array[Vector3] = [Vector3(0, 8, 0)]
	for piece: String in ["RiggersGap", "A1CrusherPit", "CableCatwalk", "A2HangingDerrick"]:
		var p: Node3D = lvl.get_node_or_null(NodePath(piece)) as Node3D
		if p == null:
			continue
		var wps: Node = p.get_node_or_null(^"PathWaypoints")
		if wps != null:
			for w: Node in wps.get_children():
				if w is Node3D:
					pts.append((w as Node3D).global_position + Vector3(0, 8, 0))
	pts.append((lvl.get_node("ExitRun/LevelExit") as Node3D).global_position + Vector3(0, 8, 0))
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for v: Vector3 in pts:
		im.surface_add_vertex(v)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 1, 0.2)
	m.no_depth_test = true
	mi.material_override = m
	add_child(mi)
	for v: Vector3 in pts:
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 3.0
		sm.height = 6.0
		s.mesh = sm
		s.material_override = m
		s.position = v
		add_child(s)
