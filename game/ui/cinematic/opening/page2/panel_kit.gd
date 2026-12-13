extends Node3D
## Shared base of opening page 2 (panels 5-7, #2036): the OpeningPanel contract plus small mesh helpers.
## The `panel` animation drives one property, `t` (seconds), and `_pose(t)` sets every moving thing from it,
## so playing, seeking and freezing a finished panel all give the same picture.
## The lab props are stand-ins built here until the lab set (#2026) lands.

const ComicShader := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const ComicCompositor := preload("res://shaders/comic/comic_compositor.tres")
const HandArm := preload("res://ui/cinematic/opening/page2/hand_arm.glb")

const AMBER := Color("ffb21f")
const RED := Color("ff1f14")
const INK := Color(0.015, 0.012, 0.018)

var length := 1.0
## Seconds into the panel.
var t := 0.0:
	set(value):
		t = value
		if _built:
			_pose(t)

var _built := false

@onready var shot: Camera3D = $Shot
@onready var player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	length = _length()
	shot.compositor = ComicCompositor
	_add_environment()
	_build()
	_add_animation()
	_built = true
	_pose(t)
	if get_tree().current_scene == self:
		shot.make_current()
		player.play(&"panel")


func _length() -> float:
	return 1.0


func _build() -> void:
	pass


func _pose(_time: float) -> void:
	pass


func _add_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = INK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.0
	var node := WorldEnvironment.new()
	node.environment = env
	add_child(node)


func _add_animation() -> void:
	var anim := Animation.new()
	anim.length = length
	var track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, ^".:t")
	anim.track_insert_key(track, 0.0, 0.0)
	anim.track_insert_key(track, length, length)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"panel", anim)
	player.add_animation_library(&"", lib)


## Smooth 0..1 as `t` goes from `a` to `b`.
func ramp(a: float, b: float) -> float:
	return smoothstep(a, b, t)


## The camera always breathes a little.
func breathe(amount: float) -> Vector3:
	return Vector3(sin(t * 1.3) * 0.6, sin(t * 2.2), sin(t * 0.9) * 0.4) * amount


func aim(eye: Vector3, at: Vector3, roll: float = 0.0) -> void:
	shot.position = eye
	shot.basis = Basis.looking_at(at - eye, Vector3.UP).rotated((at - eye).normalized(), roll)


func comic(color: Color, shadow: Color = Color(0.05, 0.04, 0.08), halftone: bool = true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ComicShader
	m.set_shader_parameter(&"albedo_color", color)
	m.set_shader_parameter(&"shadow_tint", shadow)
	m.set_shader_parameter(&"halftone_enabled", halftone)
	m.set_shader_parameter(&"halftone_cell_px_1080p", 7.0)
	return m


func glow(color: Color, energy: float) -> ShaderMaterial:
	var m := comic(color, INK, false)
	m.set_shader_parameter(&"emissive_enabled", true)
	m.set_shader_parameter(&"emissive_color", color)
	m.set_shader_parameter(&"emissive_energy", energy)
	return m


func flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	return m


## The one hard key light, shining from `from` towards the origin.
func key_light(from: Vector3, color: Color, energy: float, shadow_distance: float) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = true
	light.shadow_bias = 0.02
	light.shadow_normal_bias = 0.6
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = shadow_distance
	light.basis = Basis.looking_at(-from, Vector3.UP)
	add_child(light)
	return light


func omni(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)
	return light


func part(mesh: Mesh, at: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.material_override = material
	(parent if parent != null else self).add_child(mi)
	return mi


func box(size: Vector3, at: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(mesh, at, material, parent)


func cylinder(radius: float, height: float, at: Vector3, material: Material, parent: Node3D = null,
		caps: bool = true) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	mesh.rings = 1
	mesh.cap_top = caps
	mesh.cap_bottom = caps
	return part(mesh, at, material, parent)


func ball(radius: float, at: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 32
	mesh.rings = 16
	return part(mesh, at, material, parent)


## A round tube through `points` (hoses, cables, straps when `flatten` < 1).
func tube_mesh(points: PackedVector3Array, radius: float, sides: int = 10, flatten: float = 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Vector3.ZERO
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT)
		side = (side - along * side.dot(along)).normalized()
		var up := along.cross(side)
		for s in sides:
			var a := TAU * s / sides
			var normal := side * cos(a) + up * sin(a)
			st.set_normal(normal)
			st.add_vertex(points[i] + (side * cos(a) + up * sin(a) * flatten) * radius)
	for i in points.size() - 1:
		for s in sides:
			var a := i * sides + s
			var b := i * sides + (s + 1) % sides
			for v: int in [a, a + sides, b, b, a + sides, b + sides]:
				st.add_index(v)
	return st.commit()


## Points of a cable hanging from `a` to `b` with `sag` metres of slack.
func hang(a: Vector3, b: Vector3, sag: float, count: int = 24) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in count + 1:
		var h := float(i) / count
		out.append(a.lerp(b, h) + Vector3.DOWN * sag * 4.0 * h * (1.0 - h))
	return out


## The baked arm and hand (stand-in for #2026's forearm), lying along +X with the palm up.
func hand_arm(material: Material) -> MeshInstance3D:
	var scene := HandArm.instantiate()
	var mi := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	mi.get_parent().remove_child(mi)
	mi.owner = null
	scene.free()
	mi.material_override = material
	add_child(mi)
	return mi


func pose_hand(mi: MeshInstance3D, spread: float, grip: float) -> void:
	mi.set_blend_shape_value(mi.find_blend_shape_by_name(&"spread"), spread)
	mi.set_blend_shape_value(mi.find_blend_shape_by_name(&"grip"), grip)


## A full-frame colour over the picture (black for eyes shut, white for the page turn).
func wash(color: Color) -> ColorRect:
	var layer := CanvasLayer.new()
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect
