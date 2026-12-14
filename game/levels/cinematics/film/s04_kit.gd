extends RefCounted
## Shared pieces of the three lab shots of the opening film (#2201: s04, s07, s08a): the existing lab set, the
## comic materials for the few extra parts, hard lights, and the `shot` animation that drives each scene's `t`.

const SURFACE := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const LAB := "res://art/cinematic/lab/lab_%s.tscn"
const STEEL := Color("8b9092")
const LEATHER := Color("7a5a38")


static func comic(albedo: Color, specular: float = 0.1) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SURFACE
	m.set_shader_parameter("albedo_color", albedo)
	m.set_shader_parameter("roughness_value", 0.9)
	m.set_shader_parameter("specular_strength", specular)
	return m


static func glow(color: Color, energy: float) -> ShaderMaterial:
	var m := comic(color, 0.0)
	m.set_shader_parameter("emissive_enabled", true)
	m.set_shader_parameter("emissive_color", color)
	m.set_shader_parameter("emissive_energy", energy)
	return m


static func prop(parent: Node3D, piece: String, at: Vector3, yaw_deg: float = 0.0) -> Node3D:
	var made := (load(LAB % piece) as PackedScene).instantiate() as Node3D
	made.position = at
	made.rotation_degrees.y = yaw_deg
	parent.add_child(made)
	return made


static func mesh(parent: Node3D, shape: Mesh, material: Material, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = shape
	made.material_override = material
	made.position = at
	parent.add_child(made)
	return made


static func box(parent: Node3D, size: Vector3, material: Material, at: Vector3) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return mesh(parent, shape, material, at)


## A round bar from `a` to `b` (parent coordinates).
static func rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = a.distance_to(b)
	shape.radial_segments = 24
	var made := mesh(parent, shape, material, (a + b) * 0.5)
	made.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return made


## A leather strap over a forearm lying along X: half an ellipse of half width `rz`, height `ry`, over `at`.
static func strap(parent: Node3D, at: Vector3, rz: float, ry: float, width: float = 0.034) -> Node3D:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = 24
	for i: int in rows:
		var quad: Array[Vector3] = []
		for k: int in [i, i + 1]:
			var a: float = PI * k / rows
			var p := Vector3(0.0, sin(a) * ry, cos(a) * rz)
			quad.append(p + Vector3(-width * 0.5, 0.0, 0.0))
			quad.append(p + Vector3(width * 0.5, 0.0, 0.0))
		# Both faces, so the band never drops out from below.
		for v: int in [0, 2, 1, 1, 2, 3, 0, 1, 2, 1, 3, 2]:
			st.set_normal(Vector3(0.0, quad[v].y / ry, quad[v].z / rz).normalized())
			st.add_vertex(quad[v])
	mesh(root, st.commit(), comic(LEATHER, 0.15))
	for side: float in [-1.0, 1.0]:
		box(root, Vector3(width, 0.014, 0.022), comic(LEATHER, 0.15), Vector3(0.0, 0.002, side * (rz + 0.011)))
		box(root, Vector3(width + 0.012, 0.009, 0.012), comic(Color("3a3e41"), 0.05), Vector3(0.0, 0.012, side * (rz + 0.012)))
	return root


static func spot(parent: Node3D, from: Vector3, to: Vector3, color: Color, energy: float, angle: float) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.spot_angle = angle
	lamp.spot_range = 9.0
	lamp.spot_attenuation = 0.15
	lamp.spot_angle_attenuation = 0.3
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.02
	lamp.shadow_normal_bias = 0.6
	parent.add_child(lamp)
	lamp.look_at_from_position(from, to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	return lamp


## A weak cold light from one side over the whole set, so the room behind the lamp reads as a room.
static func fill(parent: Node3D, degrees: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = degrees
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = false
	parent.add_child(light)


static func dark(parent: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("070506")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_hdr_threshold = 1.05
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)


## A soft glare around a light seen head on.
static func glare(parent: Node3D, at: Vector3, size: float, color: Color) -> MeshInstance3D:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.35, 0.65, 1.0])
	ramp.colors = PackedColorArray([Color(color, 1.0), Color(color, 0.42), Color(color, 0.14), Color(color, 0.04),
			Color(color, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = ramp
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = tex
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var made := mesh(parent, quad, m, at)
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made


## A hard lamp head at `at`: an enamel hood open towards `to`, its bulb, and a rod running up out of frame.
static func lamp_head(parent: Node3D, at: Vector3, to: Vector3) -> void:
	var shade := CylinderMesh.new()
	shade.top_radius = 0.035
	shade.bottom_radius = 0.135
	shade.height = 0.11
	shade.cap_bottom = false
	var hood := mesh(parent, shade, glow(Color("55706c"), 0.45), at)
	hood.quaternion = Quaternion(Vector3.DOWN, (to - at).normalized())
	hood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rod(parent, at + Vector3(0.0, 0.05, 0.0), at + Vector3(-0.35, 0.9, -0.2), 0.014, comic(STEEL, 0.7))
	var disc := SphereMesh.new()
	disc.radius = 0.055
	disc.height = 0.11
	var bulb := mesh(parent, disc, glow(Color(1.0, 0.97, 0.9), 1.6), at + (to - at).normalized() * 0.045)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func meshes(root: Node) -> Array[Node]:
	return root.find_children("*", "MeshInstance3D", true, false)


## Swaps the surfaces of a lab piece by material name (`lab_skin`, `lab_vein`, ...).
static func repaint(piece: Node3D, by_name: Dictionary) -> void:
	for node: Node in meshes(piece):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in mi.mesh.get_surface_count():
			var was: Material = mi.get_surface_override_material(s)
			if was != null and by_name.has(was.resource_name):
				mi.set_surface_override_material(s, by_name[was.resource_name])


## Takes the wrist tag (and its digits) off an arm: seen from the elbow the 9 reads as a 6.
static func hide_tag(arm: Node3D) -> void:
	for node: Node in meshes(arm):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var was: Material = mi.get_surface_override_material(0)
		if was != null and was.resource_name in ["lab_tag", "lab_ink"]:
			mi.visible = false


## Gives the scene's `AnimationPlayer` its animation `shot`, `seconds` long, running `t` from 0 to the end.
static func shot_animation(player: AnimationPlayer, seconds: float) -> void:
	var anim := Animation.new()
	anim.length = seconds
	var track: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, NodePath(".:t"))
	anim.track_insert_key(track, 0.0, 0.0)
	anim.track_insert_key(track, seconds, seconds)
	var library := AnimationLibrary.new()
	library.add_animation(&"shot", anim)
	player.add_animation_library(&"", library)
