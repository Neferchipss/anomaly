extends RefCounted
## The opening film's desert: sand drawn like the levels' ground instead of one flat colour, and the things left
## standing in it. Everything is placed from a fixed seed, so a shot looks the same every time.

const COMIC := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const DRAWN := preload("res://art/env/level1/textures/ground_sand.png")
const PROPS := "res://art/props/sam3d/%s.tscn"

## Goes in where the comic surface reads its texture: the painted sand near the lens, then dune shadows, wind
## lines and wide patches that still read far away. World metres, so it lies still under any camera.
const SAND_CODE := "
	vec2 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	float off = v_view_dist;
	vec3 paint = texture(albedo_texture, at / 5.0).rgb / vec3(0.53, 0.37, 0.218);
	vec4 tex = vec4(mix(vec3(1.0), paint, 0.85 * (1.0 - smoothstep(25.0, 90.0, off))), 1.0);
	float far_paint = dot(texture(albedo_texture, at.yx / 31.0 + 0.37).rgb, vec3(0.9));
	tex.rgb *= mix(1.0, smoothstep(0.55, 1.15, far_paint) * 0.5 + 0.72, 0.8);
	float bend = sand_noise(at * 0.05) * 5.0 + sand_noise(at * 0.17) * 1.4;
	float wave = (at.y * 0.9 + at.x * 0.22) * wave_per_m + bend;
	float width = fwidth(wave);
	float crest = abs(fract(wave) - 0.5);
	float gap = step(0.36, sand_noise(vec2(at.x * 0.16, floor(wave) * 2.7)));
	float line = (1.0 - smoothstep(0.06, 0.06 + width * 1.4, crest)) * gap * (1.0 - smoothstep(0.22, 0.6, width));
	tex.rgb *= 1.0 - 0.45 * line;
	tex.rgb *= mix(0.80, 1.10, step(0.5, sand_noise(at * vec2(0.021, 0.05) + bend * 0.08)));
"
const NOISE_CODE := "
uniform float wave_per_m = 0.8;
float sand_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float sand_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sand_hash(i), sand_hash(i + vec2(1.0, 0.0)), f.x), mix(sand_hash(i + vec2(0.0, 1.0)), sand_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
"

static var _shader: Shader


## Turns a comic-surface material into drawn sand. Its colours stay as they are.
static func draw_sand(material: ShaderMaterial, waves_per_m: float = 0.8) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = COMIC.code.replace("	vec4 tex = texture(albedo_texture, UV);", SAND_CODE) \
				.replace("void fragment() {", NOISE_CODE + "void fragment() {")
	material.shader = _shader
	material.set_shader_parameter(&"albedo_texture", DRAWN)
	material.set_shader_parameter(&"wave_per_m", waves_per_m)
	return material


## `spots`: [prop name, x, z, yaw, size, tilt]. They stand on `height(x, z)`, sunk a little.
static func place(parent: Node3D, spots: Array, height: Callable) -> void:
	for spot: Array in spots:
		var prop := (load(PROPS % spot[0]) as PackedScene).instantiate() as Node3D
		parent.add_child(prop)
		var tilt: float = spot[5] if spot.size() > 5 else 0.0
		prop.position = Vector3(spot[1], float(height.call(spot[1], spot[2])) - 0.08 * spot[4], spot[2])
		prop.rotation = Vector3(0.0, spot[3], tilt)
		prop.scale = Vector3.ONE * spot[4]


## A telegraph line through `feet`, leaning and sagging, in one colour. `high` is a pole's height.
static func telegraph(parent: Node3D, feet: PackedVector3Array, high: float, material: Material, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var last: Array[Vector3] = []
	var into := SurfaceTool.new()
	into.begin(Mesh.PRIMITIVE_TRIANGLES)
	for foot: Vector3 in feet:
		var pole := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.07, 0.07), rng.randf_range(-0.3, 0.3),
				rng.randf_range(-0.12, 0.12))), foot)
		_bar(into, pole * Vector3(0.0, -0.4, 0.0), pole * Vector3(0.0, high, 0.0), high * 0.021)
		_bar(into, pole * Vector3(-high * 0.16, high * 0.92, 0.0), pole * Vector3(high * 0.16, high * 0.92, 0.0), high * 0.014)
		var ends: Array[Vector3] = []
		for side: float in [-1.0, 1.0]:
			ends.append(pole * Vector3(side * high * 0.15, high * 0.93, 0.0))
		for i: int in last.size():
			if rng.randf() < 0.2:
				continue
			var from: Vector3 = last[i]
			for k: int in range(1, 9):
				var f: float = k / 8.0
				var to: Vector3 = last[i].lerp(ends[i], f) + Vector3.DOWN * high * 0.62 * f * (1.0 - f)
				_bar(into, from, to, high * 0.0035)
				from = to
		last = ends
	var node := MeshInstance3D.new()
	node.mesh = into.commit()
	node.material_override = material
	parent.add_child(node)


static func _bar(into: SurfaceTool, a: Vector3, b: Vector3, radius: float) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = a.distance_to(b)
	shape.radial_segments = 5
	shape.rings = 1
	into.append_from(shape, 0, Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5))
