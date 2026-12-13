extends Node3D
## Proof for #1956: the gatling barrel mesh at four points of one turn. Top row = before (spun about the part's Z
## through its origin), bottom row = after (about the cluster's own axis). Red cross = where the muzzle centre is
## at rest. One grid is seen from the front, a second (30 m away) from the side.

const BruteVisualScript := preload("res://enemies/brute/brute_visual.gd")
const ANGLES_DEG: Array[float] = [0.0, 80.0, 170.0, 260.0]
const SIDE_ORIGIN := Vector3(30.0, 0.0, 0.0)


func _ready() -> void:
	var visual: BruteVisual = BruteVisualScript.new()
	add_child(visual)
	var barrel := visual.find_child("gatling_barrel", true, false) as MeshInstance3D
	var mesh: Mesh = barrel.mesh
	var mat: Material = barrel.get_surface_override_material(0)
	visual.visible = false
	var axis: Vector3 = BruteVisualScript.BARREL_AXIS.normalized()
	var on_axis: Vector3 = BruteVisualScript.BARREL_AXIS_POINT
	var muzzle: Vector3 = on_axis + axis * ((mesh.get_aabb().position.z - on_axis.z) / axis.z)
	var middle: Vector3 = muzzle + axis * 0.42
	for row: int in 2:
		for k: int in ANGLES_DEG.size():
			var a: float = deg_to_rad(ANGLES_DEG[k])
			var spin := Transform3D(Basis(Vector3.BACK, a), Vector3.ZERO)
			if row == 1:
				var turn := Basis(axis, a)
				spin = Transform3D(turn, on_axis - turn * on_axis)
			var y: float = 0.36 - 0.72 * row
			var name_row: String = "before" if row == 0 else "after"
			var text: String = "%s %d deg" % [name_row, int(ANGLES_DEG[k])]
			# The front camera looks toward +Z, so screen right is -X.
			var front_at := Vector3(1.05 - 0.7 * k, y, 0.0)
			_add_barrel(mesh, mat, Transform3D(Basis(), front_at - muzzle) * spin)
			_add_cross(front_at + Vector3(0.0, 0.0, -0.05), Vector3.RIGHT)
			_add_label(text, front_at + Vector3(0.0, 0.29, -0.1), PI)
			# Seen from -X: screen right is +Z.
			var side_at := SIDE_ORIGIN + Vector3(0.0, y * 1.3, -1.575 + 1.05 * k)
			_add_barrel(mesh, mat, Transform3D(Basis(), side_at - middle) * spin)
			_add_cross(side_at + Vector3(-0.3, muzzle.y - middle.y, -0.42), Vector3.BACK)
			_add_label(text, side_at + Vector3(-0.3, 0.38, 0.0), -PI / 2.0)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35.0, 215.0, 0.0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#d9d2c3")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	add_child(env)


func _add_barrel(mesh: Mesh, mat: Material, xform: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.set_surface_override_material(0, mat)
	mi.transform = xform
	add_child(mi)


## A fixed cross: a vertical bar and a horizontal one along `across`.
func _add_cross(at: Vector3, across: Vector3) -> void:
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color("#e0241c")
	red.no_depth_test = true
	red.render_priority = 2
	var thin := Vector3(0.006, 0.006, 0.006)
	for size: Vector3 in [thin.max(across * 0.14), thin.max(Vector3(0.0, 0.14, 0.0))]:
		var box := BoxMesh.new()
		box.size = size
		box.material = red
		var mi := MeshInstance3D.new()
		mi.mesh = box
		mi.position = at
		add_child(mi)


func _add_label(text: String, at: Vector3, yaw: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.0013
	label.modulate = Color("#141012")
	label.outline_size = 0
	label.position = at
	label.rotation.y = yaw
	add_child(label)
