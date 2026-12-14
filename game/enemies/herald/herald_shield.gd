class_name HeraldShield
extends Node3D
## The shell a cabled ally wears (#2254): a pale violet fresnel skin with hexagon plating lines, a
## ring of armour plates and a shield emblem over the head, all in `Herald.CABLE_COLOR`. Never cyan,
## amber, red or acid green. A child of the ally, so it follows it. `charge` flashes it as a cable
## pulse arrives. Drawn only: no collision, no hurtbox change.

const CABLE_COLOR := Color(0.851, 0.8, 1.0, 1.0) # same as Herald.CABLE_COLOR
const DEEP := Color(0.52, 0.38, 0.92, 1.0) # darker violet so the shell reads against a bright sky
const INK := Color(0.078, 0.063, 0.071, 1.0)
const PLATES := 6
const EMBLEM_PX := 64

const SHADER_CODE := "
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform vec4 rim_color : source_color;
uniform vec4 deep_color : source_color;
uniform vec4 ink_color : source_color;
uniform float charge = 0.0;
uniform float radius = 0.5;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

// distance to the nearest hexagon edge, 0 on the edge
float hex_edge(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec2 a = mod(p, s) - s * 0.5;
	vec2 b = mod(p - s * 0.5, s) - s * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	g = abs(g);
	return 0.5 - max(g.x, dot(g, normalize(s)));
}

void fragment() {
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec2 uv = vec2(atan(local_pos.x, local_pos.z) * radius, local_pos.y) / 0.34;
	float line = 1.0 - smoothstep(0.02, 0.09, hex_edge(uv));
	float rim = smoothstep(0.45, 0.78, f);
	float ink = smoothstep(0.86, 0.94, f);
	vec3 col = mix(deep_color.rgb, rim_color.rgb, clamp(line + rim + charge, 0.0, 1.0));
	ALBEDO = mix(col, ink_color.rgb, ink);
	ALPHA = clamp(0.14 + 0.62 * rim + 0.5 * line + 0.3 * charge + ink, 0.0, 0.92);
}
"

static var _shader: Shader
static var _emblem: ImageTexture

var _shell_mat: ShaderMaterial
var _plate_ring: Node3D
var _emblem_sprite: Sprite3D
var _charge: float = 0.0
var _radius: float = 0.6
var _height: float = 1.8
var _centre_y: float = 0.9


## Sizes the shell to `ally`'s body collision shape.
func fit(ally: Node3D) -> void:
	for child: Node in ally.get_children():
		var col := child as CollisionShape3D
		if col == null or col.shape == null:
			continue
		_centre_y = col.position.y
		var shape: Shape3D = col.shape
		if shape is CapsuleShape3D:
			_radius = (shape as CapsuleShape3D).radius
			_height = (shape as CapsuleShape3D).height
		elif shape is BoxShape3D:
			var size: Vector3 = (shape as BoxShape3D).size
			_radius = maxf(size.x, size.z) * 0.5
			_height = size.y
		elif shape is SphereShape3D:
			_radius = (shape as SphereShape3D).radius
			_height = _radius * 2.0
		return


func _ready() -> void:
	name = "HeraldShield"
	var r: float = _radius * 1.35 + 0.12
	var h: float = maxf(_height * 1.1 + 0.1, r * 2.0)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	_shell_mat = ShaderMaterial.new()
	_shell_mat.shader = _shader
	_shell_mat.set_shader_parameter(&"rim_color", CABLE_COLOR)
	_shell_mat.set_shader_parameter(&"deep_color", DEEP)
	_shell_mat.set_shader_parameter(&"ink_color", INK)
	_shell_mat.set_shader_parameter(&"radius", r)
	var shell := MeshInstance3D.new()
	shell.name = "Shell"
	var capsule := CapsuleMesh.new()
	capsule.radius = r
	capsule.height = h
	shell.mesh = capsule
	shell.material_override = _shell_mat
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.position.y = _centre_y
	add_child(shell)

	_plate_ring = Node3D.new()
	_plate_ring.name = "Plates"
	_plate_ring.position.y = _centre_y
	add_child(_plate_ring)
	var plate_mesh := CylinderMesh.new()
	plate_mesh.top_radius = r * 0.23
	plate_mesh.bottom_radius = r * 0.23
	plate_mesh.height = 0.04
	plate_mesh.radial_segments = 6
	var ink_mesh := CylinderMesh.new()
	ink_mesh.top_radius = r * 0.29
	ink_mesh.bottom_radius = r * 0.29
	ink_mesh.height = 0.025
	ink_mesh.radial_segments = 6
	var plate_mat := _flat(Color(DEEP.lerp(CABLE_COLOR, 0.65), 1.0))
	var ink_mat := _flat(INK)
	for i: int in PLATES:
		var angle: float = TAU * float(i) / float(PLATES)
		var pivot := Node3D.new()
		pivot.position = Vector3(sin(angle), (0.16 if i % 2 == 0 else -0.16) * h, cos(angle))
		pivot.position.x *= r * 1.06
		pivot.position.z *= r * 1.06
		pivot.rotation = Vector3(PI * 0.5, angle, 0.0)
		for part: Array in [[plate_mesh, plate_mat], [ink_mesh, ink_mat]]:
			var mi := MeshInstance3D.new()
			mi.mesh = part[0]
			mi.material_override = part[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(mi)
		_plate_ring.add_child(pivot)

	_emblem_sprite = Sprite3D.new()
	_emblem_sprite.name = "Emblem"
	_emblem_sprite.texture = emblem_texture()
	_emblem_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_emblem_sprite.shaded = false
	_emblem_sprite.pixel_size = 0.0085
	_emblem_sprite.position.y = _centre_y + h * 0.5 + 0.35
	add_child(_emblem_sprite)


func _process(delta: float) -> void:
	_charge = move_toward(_charge, 0.0, delta * 2.5)
	if _plate_ring != null:
		_plate_ring.rotation.y += delta * 0.9
	if _shell_mat != null:
		_shell_mat.set_shader_parameter(&"charge", _charge)


## 0..1 flash: a cable pulse arriving, or a body shot bouncing off.
func flash(amount: float = 1.0) -> void:
	_charge = maxf(_charge, amount)


## Height of the shell's middle above the ally's feet (shatter effects start there).
func centre_height() -> float:
	return _centre_y


func shell_radius() -> float:
	return _radius * 1.35 + 0.12


static func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat


## Points of the shield outline in a 0..1 square.
static func shield_points() -> PackedVector2Array:
	return PackedVector2Array([Vector2(0.5, 0.04), Vector2(0.92, 0.18), Vector2(0.86, 0.6),
			Vector2(0.5, 0.96), Vector2(0.14, 0.6), Vector2(0.08, 0.18)])


static func emblem_texture() -> ImageTexture:
	if _emblem != null:
		return _emblem
	var outer: PackedVector2Array = shield_points()
	var inner := PackedVector2Array()
	for p: Vector2 in outer:
		inner.append(p.lerp(Vector2(0.5, 0.45), 0.2))
	var img := Image.create(EMBLEM_PX, EMBLEM_PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y: int in EMBLEM_PX:
		for x: int in EMBLEM_PX:
			var p := Vector2(x + 0.5, y + 0.5) / float(EMBLEM_PX)
			if not Geometry2D.is_point_in_polygon(p, outer):
				continue
			var c: Color = INK
			if Geometry2D.is_point_in_polygon(p, inner):
				c = CABLE_COLOR if p.x < 0.5 else CABLE_COLOR.lerp(DEEP, 0.55)
			img.set_pixel(x, y, c)
	_emblem = ImageTexture.create_from_image(img)
	return _emblem
