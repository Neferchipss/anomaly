extends Node3D
## Proof-only overlay (#663): a flat marker over every Ledger item in Level 3. Not part of the game.
## Marked props = yellow "M", Remnants = white "R", Secrets = magenta, signs = cyan, cover crates = grey.

var _built := false
var _frames := 0


func _process(_delta: float) -> void:
	_frames += 1
	if _built or _frames < 6:
		return
	_built = true
	var layer: Node = get_tree().root.find_child("L3Ledger", true, false)
	if layer == null:
		return
	for pocket: Node in layer.get_node("Secrets").get_children():
		_disc((pocket as Node3D).global_position + Vector3(0, 3.0, 0), Color(1, 0.1, 0.9), 4.5, str(pocket.get("secret_id")))
	for remnant: Node in layer.find_children("*", "RemnantPickup", true, false):
		_disc((remnant as Node3D).global_position + Vector3(0, 3.0, 0), Color(1, 1, 1), 2.4, "R")
	for brk: Node in layer.find_children("*", "Breakable", true, false):
		if brk.get(&"marked"):
			_disc((brk as Node3D).global_position + Vector3(0, 3.0, 0), Color(1, 0.9, 0.1), 2.0, "M")
		else:
			_disc((brk as Node3D).global_position + Vector3(0, 3.0, 0), Color(0.6, 0.6, 0.6), 1.4, "")
	for sign_node: Node in layer.get_node("Signs").get_children():
		_disc((sign_node as Node3D).global_position + Vector3(0, 3.0, 0), Color(0.2, 0.9, 1.0), 1.8, "")


func _disc(at: Vector3, color: Color, radius: float, text: String) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mat.albedo_color = color
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.2
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.top_level = true
	add_child(node)
	node.global_position = at
	if text != "":
		var label := Label3D.new()
		label.text = text
		label.top_level = true
		label.pixel_size = 0.08
		label.font_size = 48
		label.outline_size = 16
		label.modulate = Color(0, 0, 0)
		label.outline_modulate = Color(1, 1, 1)
		label.no_depth_test = true
		label.shaded = false
		add_child(label)
		label.global_position = at + Vector3(radius + 0.5, 0.3, 0)
		label.rotation_degrees = Vector3(-90, 0, 0)
