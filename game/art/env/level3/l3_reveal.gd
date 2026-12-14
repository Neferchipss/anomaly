class_name L3Reveal
extends RefCounted
## #2156 reveal pass for the assembled Level 3: picture only. `apply(level)` repaints what the walk showed as
## unfinished (flat slag, black posts, mud-dark walls, a blank exit square) without touching the piece scenes,
## their collision or any node's place.

const Detail := preload("res://art/env/level5/l5_detail.gd")
const SLAG_SHADER := preload("res://levels/level5/l5_slag.gdshader")

## Checkpoint Rampart and Killing Yard: how much lighter the paint is, and how much of the black grime stays.
const RAMPART_LIFT := 1.45
const YARD_LIFT := 1.2
const RAMPART_GRIME := 0.4
const YARD_GRIME := 0.6
## The Rampart's alcove concrete is seen from arm's length: a finer band keeps its cracks to a believable size.
const ALCOVE_PPM := 340.0
## Foundry rust patches are drawn from the ground plane, so on the pit walls they smear into orange drips.
const FOUNDRY_RUST := 0.04
## Foundry uprights and beams: from near-black to painted steel you can read.
const FOUNDRY_STEEL := {"m_post": Color(0.46, 0.46, 0.5), "m_truss": Color(0.4, 0.4, 0.45), "m_cable": Color(0.4, 0.4, 0.45)}
const EXIT_GLOW := 0.55


static func apply(level: Node) -> void:
	_repaint_concrete(level, "A1CheckpointRampart/Geometry", RAMPART_LIFT, RAMPART_GRIME)
	_repaint_concrete(level, "Seams", RAMPART_LIFT, RAMPART_GRIME, "Rampart")
	_repaint_concrete(level, "A2KillingYard", YARD_LIFT, YARD_GRIME)
	_repaint_foundry(level.get_node_or_null(^"A1Foundry"))
	_dress_exit(level.get_node_or_null(^"ExitRun") as Node3D)


## Every painted-shader surface under `path` gets a lighter, cleaner copy of its material (one per source).
static func _repaint_concrete(level: Node, path: String, lift: float, grime: float, only: String = "") -> void:
	var root: Node = level.get_node_or_null(NodePath(path))
	if root == null:
		return
	var copies: Dictionary = {}
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if not (node is CSGShape3D or String(node.name).begins_with("BakedMesh_")):
			continue
		if not only.is_empty() and not String(node.name).begins_with(only):
			continue
		var source: ShaderMaterial = _material_of(node) as ShaderMaterial
		if source == null or source.get_shader_parameter(&"albedo_color") == null:
			continue
		if not copies.has(source):
			var copy := source.duplicate() as ShaderMaterial
			var albedo: Color = source.get_shader_parameter(&"albedo_color")
			copy.set_shader_parameter(&"albedo_color",
				Color(minf(albedo.r * lift, 0.85), minf(albedo.g * lift, 0.85), minf(albedo.b * lift, 0.85)))
			var amount: Variant = source.get_shader_parameter(&"grime_amount")
			if amount != null:
				copy.set_shader_parameter(&"grime_amount", float(amount) * grime)
			if String(node.name).ends_with("m_alcove"):
				copy.set_shader_parameter(&"detail_ppm", ALCOVE_PPM)
			copies[source] = copy
		_set_material(node, copies[source])


static func _repaint_foundry(foundry: Node) -> void:
	if foundry == null:
		return
	var slag := ShaderMaterial.new()
	slag.shader = SLAG_SHADER
	var copies: Dictionary = {}
	for node: Node in foundry.find_children("*", "MeshInstance3D", true, false):
		var label: String = String(node.name)
		if not label.begins_with("BakedMesh_"):
			continue
		if label.ends_with("m_slag"):
			(node as MeshInstance3D).material_override = slag
			continue
		var source: ShaderMaterial = _material_of(node) as ShaderMaterial
		if source == null:
			continue
		if not copies.has(source):
			var copy := source.duplicate() as ShaderMaterial
			copy.set_shader_parameter(&"rust_amount", FOUNDRY_RUST)
			for steel: String in FOUNDRY_STEEL:
				if label.ends_with(steel):
					copy.set_shader_parameter(&"albedo_color", FOUNDRY_STEEL[steel])
					Detail.apply(copy, "frame")
			copies[source] = copy
		_set_material(node, copies[source])


## The way out was one blank white square: dim the light behind it and stand a steel door frame with a half-raised
## slatted shutter in front, so it reads as a doorway. Meshes only, no collision.
static func _dress_exit(run: Node3D) -> void:
	if run == null:
		return
	var panel := run.get_node_or_null(^"ExitFrame") as CSGBox3D
	if panel != null and panel.material is StandardMaterial3D:
		var glow := (panel.material as StandardMaterial3D).duplicate() as StandardMaterial3D
		glow.albedo_color = Color(0.55, 0.5, 0.43)
		glow.emission_energy_multiplier = EXIT_GLOW
		panel.material = glow
	var side: Material = null
	var wall := run.get_node_or_null(^"WallWest") as CSGBox3D
	if wall != null and wall.material is ShaderMaterial:
		var steel := (wall.material as ShaderMaterial).duplicate() as ShaderMaterial
		steel.set_shader_parameter(&"albedo_color", Color(0.46, 0.43, 0.4))
		Detail.apply(steel, "frame")
		side = steel
	var parts: Array = [
		# size, place in the exit run
		[Vector3(0.5, 3.2, 0.4), Vector3(-1.75, 1.6, -10.2)],
		[Vector3(0.5, 3.2, 0.4), Vector3(1.75, 1.6, -10.2)],
		[Vector3(4.0, 0.5, 0.5), Vector3(0.0, 3.0, -10.15)],
		[Vector3(3.0, 0.22, 0.08), Vector3(0.0, 2.6, -10.14)],
		[Vector3(3.0, 0.22, 0.08), Vector3(0.0, 2.3, -10.14)],
		[Vector3(3.0, 0.22, 0.08), Vector3(0.0, 2.0, -10.14)],
		[Vector3(3.0, 0.1, 0.1), Vector3(0.0, 1.8, -10.14)],
		[Vector3(3.0, 0.06, 0.3), Vector3(0.0, 0.03, -10.05)],
	]
	for part: Array in parts:
		var box := BoxMesh.new()
		box.size = part[0]
		var mesh := MeshInstance3D.new()
		mesh.name = "RevealDoor%d" % run.get_child_count()
		mesh.mesh = box
		mesh.position = part[1]
		mesh.material_override = side
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		run.add_child(mesh)


static func _material_of(node: Node) -> Material:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		return mesh.get_active_material(0) if mesh.mesh != null else null
	if node is CSGBox3D:
		return (node as CSGBox3D).material
	return null


static func _set_material(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = material
	elif node is CSGBox3D:
		(node as CSGBox3D).material = material
