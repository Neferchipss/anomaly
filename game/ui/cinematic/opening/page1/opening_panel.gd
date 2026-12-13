extends Node3D
## Base of the opening comic's panels (#2035). Root `OpeningPanel`, camera `Shot`, AnimationPlayer
## with one animation `panel` that drives `t` (seconds). Every pose is a pure function of `t`, so a
## panel can be seeked to any moment. Subclasses fill `_build()` and `_pose(time)`.

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const COMPOSITOR := preload("res://shaders/comic/comic_compositor.tres")
const AMBER := Color("ffb21f")
const INK := Color("141012")

## Script length in seconds; the `panel` animation is exactly this long.
@export var length_s: float = 5.0
var t: float = 0.0:
	set(value):
		t = value
		if _built:
			_apply()

var shot: Camera3D
var _built: bool = false
var _cam_base := Transform3D.IDENTITY


func _ready() -> void:
	shot = $Shot as Camera3D
	var effects := COMPOSITOR.duplicate(true) as Compositor
	for effect: CompositorEffect in effects.compositor_effects:
		# The level fog tint would wash black backgrounds grey.
		if &"fog_color" in effect:
			effect.set(&"fog_color", Color.BLACK)
	shot.compositor = effects
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_build()
	_built = true
	_apply()


func _build() -> void:
	pass


func _pose(_time: float) -> void:
	pass


## Where the camera is at `time`, before breathing is added.
func _camera_at(_time: float) -> Transform3D:
	return _cam_base


func _apply() -> void:
	_pose(t)
	var breath := Transform3D(
		Basis.from_euler(Vector3(sin(t * 1.9) * 0.0035, sin(t * 1.15 + 1.0) * 0.0045, sin(t * 0.8) * 0.003)),
		Vector3(sin(t * 1.3) * 0.006, sin(t * 2.1) * 0.008, 0.0))
	shot.transform = _camera_at(t) * breath


static func ease_io(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


static func look(from: Vector3, to: Vector3, roll: float = 0.0) -> Transform3D:
	var basis := Basis.looking_at(to - from, Vector3.UP)
	return Transform3D(basis * Basis(Vector3.BACK, roll), from)


## Comic-shaded material. Unlit areas are black: the panels light with local lights only.
func comic(color: Color, halftone: bool = true, spec: float = 0.25) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = COMIC_SHADER
	mat.set_shader_parameter(&"albedo_color", color)
	mat.set_shader_parameter(&"halftone_enabled", halftone)
	mat.set_shader_parameter(&"specular_strength", spec)
	mat.set_shader_parameter(&"band_mid_brightness", 0.42)
	mat.set_shader_parameter(&"halftone_fade_start_m", 80.0)
	mat.set_shader_parameter(&"halftone_fade_end_m", 100.0)
	return mat


func flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


func mesh(parent: Node, m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


func box(parent: Node, size: Vector3, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return mesh(parent, m, mat, pos, rot)


func cylinder(parent: Node, radius: float, height: float, mat: Material, pos := Vector3.ZERO,
		rot := Vector3.ZERO, top: float = -1.0) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if top < 0.0 else top
	m.height = height
	m.radial_segments = 24
	return mesh(parent, m, mat, pos, rot)


func ball(parent: Node, radius: float, mat: Material, pos := Vector3.ZERO, squash := Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	var mi := mesh(parent, m, mat, pos)
	mi.scale = squash
	return mi


func torus(parent: Node, inner: float, outer: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 64
	return mesh(parent, m, mat, pos, rot)


## A capsule whose ends are at `a` and `b`.
func limb(parent: Node, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = a.distance_to(b) + radius * 2.0
	m.radial_segments = 16
	var mi := mesh(parent, m, mat)
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)
	return mi


## Rounds a hand-drawn outline (Catmull-Rom), so silhouettes do not look like cut card.
func smooth(points: PackedVector2Array, closed: bool = true, steps: int = 6) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	for i: int in (n if closed else n - 1):
		var p0 := points[(i - 1 + n) % n] if closed or i > 0 else points[0]
		var p1 := points[i]
		var p2 := points[(i + 1) % n]
		var p3 := points[(i + 2) % n] if closed or i + 2 < n else points[n - 1]
		for k: int in steps:
			out.append(p1.cubic_interpolate(p2, p0, p3, float(k) / steps))
	if not closed:
		out.append(points[n - 1])
	return out


## A flat shape facing +Z, `points` in the XY plane: the silhouettes and frames of the comic.
func slab(parent: Node, points: PackedVector2Array, depth: float, mat: Material, pos := Vector3.ZERO) -> CSGPolygon3D:
	var shape := CSGPolygon3D.new()
	shape.polygon = points
	shape.depth = depth
	shape.material = mat
	shape.position = pos
	parent.add_child(shape)
	return shape


func node(parent: Node, pos := Vector3.ZERO, node_name := "") -> Node3D:
	var n := Node3D.new()
	if node_name != "":
		n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


## The one hard key light of a panel (and, with low energy, its rim).
func spot(parent: Node, from: Vector3, to: Vector3, color: Color, energy: float, angle: float,
		reach: float, shadows: bool = true) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.spot_angle = angle
	light.spot_range = reach
	light.spot_attenuation = 0.05
	light.spot_angle_attenuation = 0.25
	light.shadow_enabled = shadows
	light.shadow_bias = 0.02
	light.light_specular = 1.0
	parent.add_child(light)
	light.transform = look(from, to) if absf((to - from).normalized().y) < 0.99 \
		else Transform3D(Basis.looking_at(to - from, Vector3.FORWARD), from)
	return light


func omni(parent: Node, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 0.4
	light.position = pos
	parent.add_child(light)
	return light
