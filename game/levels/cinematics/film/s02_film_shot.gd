extends Node3D
## Shared base of the opening film's s02, s10 and s11 (D-014). Nothing moves by itself: the `shot`
## animation drives `t` (seconds into the shot) and every subclass poses the whole picture from it in `_pose`,
## so any moment can be seeked to and is the same every time.

const COMIC := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const COMPOSITOR := preload("res://shaders/comic/comic_compositor.tres")
const WRECK_SCENE := preload("res://levels/props/wreck_backdrop.tscn")

const SKY_CODE := "
shader_type sky;
uniform vec3 top : source_color;
uniform vec3 mid : source_color;
uniform vec3 horizon : source_color;
uniform vec3 cloud : source_color;
uniform vec3 sun_dir = vec3(0.0, 0.1, -1.0);
uniform vec3 sun_color : source_color;
uniform float sun_size = 0.0;
uniform float cloud_amount = 0.0;
uniform float drift = 0.0;
uniform float flash = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 col = mix(horizon, mid, smoothstep(0.02, 0.22, h));
	col = mix(col, top, smoothstep(0.2, 0.6, h));
	// Comic clouds: long flat shapes with hard edges, two tones.
	vec2 p = vec2(atan(EYEDIR.x, -EYEDIR.z) * 3.0 + drift, h * 16.0);
	float n = noise(p) * 0.6 + noise(p * 2.3 + 7.0) * 0.28 + noise(p * 5.1) * 0.12;
	float low = smoothstep(0.02, 0.08, h);
	float c = step(1.0 - cloud_amount, n) * low;
	col = mix(col, cloud, c * 0.85);
	col = mix(col, cloud * 0.55, step(1.14 - cloud_amount, n) * low);
	float d = distance(EYEDIR, normalize(sun_dir));
	col += sun_color * (step(d, sun_size) + exp(-d * 5.0) * 0.55 * step(0.0001, sun_size)) * (1.0 - c * 0.6);
	col += vec3(0.55, 0.6, 0.75) * flash * (0.25 + c);
	COLOR = col;
}
"

## A soft band of dust: clear at the top, thickest low down.
const HAZE_CODE := "
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
uniform vec3 color : source_color;
uniform float strength = 0.5;
void fragment() {
	ALBEDO = color;
	ALPHA = strength * smoothstep(0.0, 0.75, UV.y) * smoothstep(0.0, 0.2, UV.x) * smoothstep(0.0, 0.2, 1.0 - UV.x);
}
"

@export var t: float = 0.0:
	set(value):
		t = value
		if _built:
			_pose()

var _built: bool = false
var _environment: Environment
var _sky: ShaderMaterial
@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	_build()
	_built = true
	_pose()


func _build() -> void:
	pass


func _pose() -> void:
	pass


## Environment, sky and the comic ink and grain on the camera. `ink_fade` is how far the ink reaches.
func build_stage(ink_fog: Color, ink_fade: Vector2) -> void:
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	_sky = shader_material(SKY_CODE)
	var sky := Sky.new()
	sky.sky_material = _sky
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.glow_enabled = true
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
	var compositor := COMPOSITOR.duplicate(true) as Compositor
	for effect: CompositorEffect in compositor.compositor_effects:
		if effect is CompositorComicOutline:
			var ink := effect as CompositorComicOutline
			ink.fog_color = ink_fog
			ink.fog_fade_start_m = ink_fade.x
			ink.fog_fade_end_m = ink_fade.y
	camera.compositor = compositor


func add_sun(direction_to_sun: Vector3, color: Color, energy: float, shadow_m: float = 200.0) -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.basis = Basis.looking_at(-direction_to_sun.normalized())
	sun.light_color = color
	sun.light_energy = energy
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = shadow_m
	return sun


static func shader_material(code: String, params: Dictionary = {}) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var material := ShaderMaterial.new()
	material.shader = shader
	for key: StringName in params:
		material.set_shader_parameter(key, params[key])
	return material


static func comic(color: Color, shadow: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = COMIC
	material.set_shader_parameter(&"albedo_color", color)
	material.set_shader_parameter(&"shadow_tint", shadow)
	material.set_shader_parameter(&"specular_strength", 0.0)
	return material


static func flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.disable_fog = true
	return material


func add_mesh(mesh: Mesh, material: Material, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	add_child(node)
	return node


## A smooth sheet of ground over `area` (x, z) with `height(x, z)`.
func add_ground(area: Rect2, step_m: float, height: Callable, material: Material) -> MeshInstance3D:
	var cols: int = ceili(area.size.x / step_m)
	var rows: int = ceili(area.size.y / step_m)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for j: int in rows + 1:
		for i: int in cols + 1:
			var x: float = area.position.x + i * step_m
			var z: float = area.position.y + j * step_m
			tool.add_vertex(Vector3(x, height.call(x, z), z))
	for j: int in rows:
		for i: int in cols:
			var a: int = j * (cols + 1) + i
			var b: int = a + cols + 1
			for index: int in [a, a + 1, b, a + 1, b + 1, b]:
				tool.add_index(index)
	tool.generate_normals()
	return add_mesh(tool.commit(), material)


## A far dune crest across the view at depth `z`: one flat tone, lighter the further it is.
func add_ridge(z: float, base_y: float, high: float, color: Color, phase: float, half_width: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns: int = 160
	for i: int in columns:
		var quad: Array[Vector3] = []
		for k: int in [i, i + 1]:
			var x: float = lerpf(-half_width, half_width, float(k) / columns)
			var u: float = x / half_width
			var crest: float = base_y + high * (0.45 + 0.35 * sin(u * 13.0 + phase) + 0.2 * sin(u * 31.0 + phase * 2.7))
			quad.append(Vector3(x, crest, z))
			quad.append(Vector3(x, base_y - 80.0, z))
		for index: int in [0, 2, 1, 2, 3, 1]:
			tool.add_vertex(quad[index])
	var material := flat(color)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_mesh(tool.commit(), material)


func add_haze(at: Vector3, size: Vector2, color: Color, strength: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var node := add_mesh(quad, shader_material(HAZE_CODE, {&"color": color, &"strength": strength}), at)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func add_prop(path: String, at: Vector3, yaw: float, size: float = 1.0, tilt: float = 0.0) -> Node3D:
	var prop := (load(path) as PackedScene).instantiate() as Node3D
	add_child(prop)
	prop.position = at
	prop.rotation = Vector3(0.0, yaw, tilt)
	prop.scale = Vector3.ONE * size
	return prop


## The fallen machine, `height_m` tall, with its own clock stopped: the shot sets the glow.
func add_wreck(at: Vector3, height_m: float, lit: Color, shade: Color, edge: Color) -> Node3D:
	var wreck := WRECK_SCENE.instantiate() as Node3D
	wreck.position = at
	add_child(wreck)
	wreck.set_process(false)
	wreck.scale = Vector3.ONE * (height_m / 100.0)
	for node: Node in wreck.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		for i: int in mesh.mesh.get_surface_count():
			var material := mesh.get_surface_override_material(i) as ShaderMaterial
			if material == null:
				continue
			var was: Color = material.get_shader_parameter(&"lit_color")
			if was.r > 0.6:
				continue
			material.set_shader_parameter(&"lit_color", lit)
			material.set_shader_parameter(&"shadow_color", shade)
			material.set_shader_parameter(&"edge_color", edge)
	return wreck
