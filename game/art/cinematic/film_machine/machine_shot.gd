extends Node3D
## One of the opening film's three "the machine crushes the town" shots (s09a, s09b, s09c; #2196).
## The street is the real Slanted Bazaar with its gameplay nodes taken out; the leg is the boss piston arm.
## The `shot` animation only moves `t` (seconds): everything is worked out from `t`, so a seek shows the
## same picture as playing to that time.

const STREET := "res://levels/level3/l3_a1_slanted_bazaar.tscn"
const LEG := "res://art/enemies/boss/piston_arm.glb"
const BODY := "res://art/props/wreck_backdrop/wreck_backdrop.glb"
## The painted storm sky of the other film shots (s02, s10, s11).
const FILM := preload("res://levels/cinematics/film/s02_film_shot.gd")
## Gameplay the film does not want: the fight, the player, the HUD, the music, pickups and helpers.
const STRIP: Array[String] = ["Arena", "Player", "HUD", "CombatMusic", "PickupSpots", "NavRegion", "NavLinks",
		"BreadcrumbLamps", "GrapplePoints", "InkMerge", "PlayerSpawn", "KiteOrbit1", "WreckBackdrop",
		# The near walkway would hide the sky from the film's low camera.
		"Geometry/Bridges/BridgeNorth", "Geometry/Bridges/BridgeNorth_Beam0", "Geometry/Bridges/BridgeNorth_Beam1",
		"Geometry/Bridges/BridgeNorth_Beam2"]
const LEG_WIDTH_M := 19.0
const IMPACT_S := 1.0
const DUST_TONES := {"lit_color": "a98460", "mid_color": "7a5a44", "dark_color": "4a332a", "ink_color": "1e120e"}
## A wide, flat-bottomed drawn cloud on a card that always faces the lens. It thins into halftone dots.
const CLOUD_CODE := "
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 lit_color : source_color;
uniform vec3 mid_color : source_color;
uniform vec3 dark_color : source_color;
uniform vec3 ink_color : source_color;
varying float gone;
varying float seed;
void vertex() {
	gone = INSTANCE_CUSTOM.x;
	seed = INSTANCE_CUSTOM.y;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
			INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
float shape(vec2 q) {
	float d = 10.0;
	for (int i = 0; i < 7; i++) {
		float f = float(i);
		float r = 0.13 + 0.2 * sin(3.14159 * (f + 0.5) / 7.0) + 0.07 * fract(sin(seed * 9.0 + f * 7.3) * 43.7);
		d = min(d, length(q - vec2(-0.75 + 0.25 * f, -0.3 + r * 0.55)) - r);
	}
	return max(d, -0.32 - q.y);
}
void fragment() {
	vec2 q = vec2((UV.x - 0.5) * 2.2, 0.5 - UV.y);
	q += 0.012 * vec2(sin(q.y * 31.0 + seed), sin(q.x * 27.0 + seed * 2.0));
	float d = shape(q);
	if (d > 0.0 || length(fract(FRAGCOORD.xy / 9.0) - 0.5) < gone * 0.75) {
		discard;
	}
	float wave = 0.035 * sin(q.x * 9.0 + seed * 3.0);
	vec3 col = shape(q + vec2(0.0, 0.085)) > 0.0 ? lit_color : mid_color;
	if (q.y + wave < -0.11) {
		col = dark_color;
	}
	ALBEDO = d > -0.022 ? ink_color : col;
}
"
## Where the foot lands, on the roofs at the far end of the street.
const FOOT := Vector3(-3.0, 1.0, -9.0)

@export_enum("lift", "stamp", "fall") var kind: String = "lift"
@export var length: float = 2.5
@export var t: float = 0.0:
	set(value):
		t = value
		if _built:
			_apply()

var _built := false
var _cam: Camera3D
var _leg: Node3D
var _leg_tip: float = 0.0
var _body: Node3D
var _sun: DirectionalLight3D
var _env: Environment
var _sun_energy := 1.0
var _ambient := 1.0
var _props: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _stacks: Array[Node3D] = []
var _stack_rest: Array[Transform3D] = []
var _dust: MultiMesh
var _dust_mat: ShaderMaterial
var _puffs: Array[Dictionary] = []
var _wipe: ShaderMaterial
var _fill: ShaderMaterial
var _sky: ShaderMaterial
var _shade: Decal
var _ambers: Array[MeshInstance3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2196 + kind.length()
	_cam = $Camera3D
	_build_street()
	if kind != "lift":
		_find_stacks()
	_build_leg()
	_build_dust()
	_build_sky()
	if kind == "lift":
		_build_leg_shadow()
	if kind == "stamp":
		_build_fill()
	if kind == "fall":
		_build_fall()
	_built = true
	_apply()


# ---------------------------------------------------------------- building
func _build_street() -> void:
	var street: Node = (load(STREET) as PackedScene).instantiate()
	for path: String in STRIP:
		var node: Node = street.get_node_or_null(path)
		if node != null:
			node.get_parent().remove_child(node)
			node.free()
	add_child(street)
	var suns := street.find_children("*", "DirectionalLight3D", true, false)
	if not suns.is_empty():
		_sun = suns[0] as DirectionalLight3D
		_sun_energy = _sun.light_energy
		# A low hard light from behind the leg's side: long shadows, a bright edge.
		_sun.rotation_degrees = Vector3(-27.0, 128.0, 0.0)
		_sun.directional_shadow_max_distance = 120.0
	var worlds := street.find_children("*", "WorldEnvironment", true, false)
	if not worlds.is_empty():
		var world := worlds[0] as WorldEnvironment
		_env = world.environment.duplicate()
		world.environment = _env
		_ambient = _env.ambient_light_energy
	for path: String in ["Props/MarketCarts", "Props/LaundryLines", "Props/BazaarDressing", "Geometry/Cover"]:
		var holder: Node = street.get_node_or_null(path)
		if holder == null:
			continue
		for child: Node in holder.get_children():
			var prop := child as Node3D
			if prop != null:
				_props.append(prop)
				_rest.append(prop.transform)



## The wall stacks within reach of the foot: they come down when it lands.
func _find_stacks() -> void:
	var holder: Node = find_child("Contain_West", true, false)
	if holder == null:
		return
	for child: Node in holder.get_children():
		var stack := child as Node3D
		if stack != null and absf(stack.global_position.z - FOOT.z) < 9.0:
			_stacks.append(stack)
			_stack_rest.append(stack.global_transform)


func _apply_stacks(after: float) -> void:
	for i: int in _stacks.size():
		var rest: Transform3D = _stack_rest[i]
		# The nearest go first; each one leans into the street and drops, faster and faster.
		var late: float = after - absf(rest.origin.z - FOOT.z) * 0.025
		var fell: float = pow(clampf(late / 1.1, 0.0, 1.0), 2.0)
		var moved: Transform3D = rest
		moved.basis = Basis(Vector3.BACK, -0.6 * fell) * rest.basis
		moved.origin += Vector3(2.0 * fell, -7.0 * fell, 0.0)
		_stacks[i].global_transform = moved


## A dark painted skin with a hard warm edge: the arm reads as one black shape against the sky.
func _silhouette(albedo: Texture2D, dim: float) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform float dim = 0.2;
uniform float rim_width = 0.24;
uniform vec3 edge : source_color = vec3(1.0, 0.56, 0.24);
void fragment() {
	vec3 base = vec3(dot(texture(paint, UV).rgb, vec3(0.3, 0.55, 0.15))) * vec3(0.85, 0.8, 1.0);
	float side = dot(NORMAL, normalize(vec3(0.85, 0.35, 0.2)));
	float facing = abs(dot(NORMAL, VIEW));
	float rim = step(facing, rim_width) * step(0.1, side);
	float plane = step(0.45, side);
	ALBEDO = mix(base * dim * (1.0 + plane * 0.6), edge, rim);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("paint", albedo)
	mat.set_shader_parameter("dim", dim)
	return mat


func _skin(model: Node, dim: float) -> void:
	for mesh_node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i: int in mesh_node.mesh.get_surface_count():
			var source := mesh_node.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null or source.albedo_texture == null:
				mesh_node.set_surface_override_material(i, _silhouette(null, dim))
			else:
				mesh_node.set_surface_override_material(i, _silhouette(source.albedo_texture, dim))


func _bounds(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh_node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var walk: Node = mesh_node
		while walk != model:
			xf = (walk as Node3D).transform * xf
			walk = walk.get_parent()
		var part: AABB = xf * mesh_node.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


func _build_leg() -> void:
	_leg = Node3D.new()
	_leg.name = "Leg"
	add_child(_leg)
	var arm := (load(LEG) as PackedScene).instantiate() as Node3D
	var box: AABB = _bounds(arm)
	var size: float = LEG_WIDTH_M / maxf(box.size.x, box.size.y)
	# The arm points along -Z: turn it to hang down, its knuckle the foot.
	arm.basis = Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3.ONE * size)
	var centre: Vector3 = box.get_center()
	arm.position = arm.basis * Vector3(-centre.x, -centre.y, -box.position.z)
	_leg_tip = box.size.z * size
	_leg.add_child(arm)
	_skin(arm, 0.018)
	# The leg carries on out of the frame: a second length of the same arm above the first.
	var upper := arm.duplicate() as Node3D
	upper.basis = Basis(Vector3.UP, PI * 0.6) * arm.basis.scaled(Vector3.ONE * 1.35)
	upper.position = Vector3(1.5, _leg_tip * 0.82, -2.0) + Basis(Vector3.UP, PI * 0.6) * (arm.position * 1.35)
	_leg.add_child(upper)


func _build_dust() -> void:
	_dust_mat = FILM.shader_material(CLOUD_CODE)
	_tint_dust(1.0)
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	card.material = _dust_mat
	_fill_puffs()
	_dust = MultiMesh.new()
	_dust.transform_format = MultiMesh.TRANSFORM_3D
	_dust.use_custom_data = true
	_dust.mesh = card
	_dust.instance_count = _puffs.size()
	var inst := MultiMeshInstance3D.new()
	inst.name = "Dust"
	inst.multimesh = _dust
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = AABB(Vector3(-100, -20, -100), Vector3(200, 100, 200))
	add_child(inst)


## The dust is unshaded, so it is dimmed by hand along with the street.
func _tint_dust(amount: float) -> void:
	var shade: float = lerpf(0.4, 1.0, amount)
	for key: String in DUST_TONES:
		var tone := Color(DUST_TONES[key])
		_dust_mat.set_shader_parameter(key, Color(tone.r * shade, tone.g * shade, tone.b * shade))


func _build_sky() -> void:
	if _env == null:
		return
	_sky = FILM.shader_material(FILM.SKY_CODE, {&"top": Color("3c2c42"), &"mid": Color("94565a"),
			&"horizon": Color("c4744e"), &"cloud": Color("241a30"), &"cloud_amount": 0.6})
	var sky := Sky.new()
	sky.sky_material = _sky
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.fog_sky_affect = 0.0


## The leg's shadow as a hard drawn shape thrown down on street, walls and lens: toes first.
func _build_leg_shadow() -> void:
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y: int in 128:
		for x: int in 128:
			var u: float = x / 127.0
			var v: float = y / 127.0
			var wide: float = 0.46 if v > 0.45 else 0.24 + 0.05 * float(fmod(v * 9.0, 1.0) > 0.5)
			var toe_gap: bool = v > 0.76 and fmod(u * 4.0 + 0.5, 1.0) < 0.2
			var inside: bool = absf(u - 0.5) < wide and v > 0.03 and v < 0.97 and not toe_gap
			image.set_pixel(x, y, Color(0.02, 0.01, 0.03, 1.0 if inside else 0.0))
	_shade = Decal.new()
	_shade.name = "LegShadow"
	_shade.texture_albedo = ImageTexture.create_from_image(image)
	_shade.size = Vector3(13.0, 60.0, 22.0)
	_shade.upper_fade = 0.0001
	_shade.lower_fade = 0.0001
	add_child(_shade)


## s09b's last 0.3 s: the dust front swallows the lens from the street upwards, then it is dark.
func _build_fill() -> void:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, fog_disabled;
uniform float cover = 0.0;
uniform float dark = 0.0;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
// Heights of the rounded tops along one bank of cloud.
float lumps(float x, float k) {
	float big = abs(sin(x * 6.0 + sin(x * 3.1 + k) * 1.7 + k * 2.1));
	return (0.07 + 0.06 * sin(x * 4.3 + k * 2.9)) * big + 0.05 * abs(sin(x * 17.0 + sin(x * 8.0) + k * 4.7));
}
void fragment() {
	if (cover < 0.001) {
		discard;
	}
	// Three banks of dust rise past the lens, each darker than the one behind it.
	vec3 col = vec3(-1.0);
	for (int i = 0; i < 3; i++) {
		float f = float(i);
		float d = 1.12 + 0.2 * f - cover * 1.85 - lumps(SCREEN_UV.x, f) - SCREEN_UV.y;
		if (d < 0.0) {
			col = i == 0 ? vec3(0.3, 0.19, 0.11) : (i == 1 ? vec3(0.19, 0.11, 0.065) : vec3(0.09, 0.052, 0.035));
			if (d > -0.009) {
				col = vec3(0.012, 0.006, 0.004);
			}
		}
	}
	if (col.r < 0.0) {
		discard;
	}
	ALBEDO = mix(col, vec3(0.004, 0.002, 0.002), dark);
	ALPHA = 1.0;
}
"""
	_fill = ShaderMaterial.new()
	_fill.shader = shader
	_fill.render_priority = 100
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.material = _fill
	var screen := MeshInstance3D.new()
	screen.name = "Fill"
	screen.mesh = quad
	screen.extra_cull_margin = 16384.0
	_cam.add_child(screen)


## One group of puffs: born between `from` and `to`, placed within `spread` of `at`, flying at `vel`.
func _burst(count: int, from: float, to: float, at: Vector3, spread: Vector3, vel: Vector3, size: float,
		life: float) -> void:
	for i: int in count:
		var jitter := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		_puffs.append({"born": _rng.randf_range(from, to), "at": at + jitter * spread,
				"vel": vel * _rng.randf_range(0.6, 1.3) + jitter * vel.length() * 0.25,
				"size": size * _rng.randf_range(0.8, 1.2), "life": life * _rng.randf_range(0.8, 1.2),
				"seed": _rng.randf() * TAU})


## Few, wide clouds: `size` is the height in metres, the width 2.2 times that.
func _fill_puffs() -> void:
	match kind:
		"lift":
			# Sand dragged up from under the rising foot.
			_burst(4, -0.6, 0.3, Vector3(-3, 3.0, -10), Vector3(5, 0.3, 2), Vector3(0, 1.0, 1.4), 5.0, 3.6)
			_burst(3, 0.1, 0.9, Vector3(-3, 2.0, -6), Vector3(3, 0.3, 2), Vector3(0, 0.5, 2.5), 3.4, 2.8)
		"stamp":
			var hit := Vector3(FOOT.x, 3.0, FOOT.z + 6.0)
			# The ring that shoots out, the column that climbs, the wave that runs down the street into the lens.
			_burst(9, IMPACT_S - 0.03, IMPACT_S + 0.08, hit, Vector3(6, 0.8, 2), Vector3(0, 1.0, 8.0), 6.0, 2.4)
			_burst(5, IMPACT_S, IMPACT_S + 0.15, hit, Vector3(6, 1.0, 3), Vector3(0, 5.0, 1.0), 6.5, 2.6)
			_burst(7, IMPACT_S + 0.15, IMPACT_S + 0.5, hit + Vector3(3, -0.5, 2), Vector3(3, 0.3, 2), Vector3(0, 0.6, 12.0), 4.0, 2.0)
			_burst(6, IMPACT_S + 0.6, IMPACT_S + 1.0, Vector3(1.0, 1.8, 6.0), Vector3(3.5, 0.5, 1.0), Vector3(0, 0.3, 5.0), 3.0, 1.6)
		"fall":
			_burst(12, -0.8, 0.3, Vector3(0, 2.5, -6), Vector3(7, 0.8, 8), Vector3(0, 0.5, 1.6), 4.6, 3.4)
			_burst(8, 0.5, 1.3, Vector3(0, 3.0, -16), Vector3(8, 0.8, 4), Vector3(0, 1.2, 7.0), 6.0, 2.4)


func _build_fall() -> void:
	# The body itself coming over the town.
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var wreck := (load(BODY) as PackedScene).instantiate() as Node3D
	_body.add_child(wreck)
	_skin(wreck, 0.025)
	for mesh_node: MeshInstance3D in wreck.find_children("*", "MeshInstance3D", true, false):
		for i: int in mesh_node.mesh.get_surface_count():
			(mesh_node.get_surface_override_material(i) as ShaderMaterial).set_shader_parameter("rim_width", 0.13)
	# Darkness closing from the top of the frame downwards.
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, fog_disabled;
uniform float fall = 0.0;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	float edge = fall * 1.5 - 0.35;
	float tooth = 0.025 * sin(SCREEN_UV.x * 23.0) + 0.012 * sin(SCREEN_UV.x * 61.0);
	ALBEDO = vec3(0.004, 0.002, 0.002);
	ALPHA = 1.0 - smoothstep(edge, edge + 0.3, SCREEN_UV.y + tooth);
}
"""
	_wipe = ShaderMaterial.new()
	_wipe.shader = shader
	_wipe.render_priority = 100
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.material = _wipe
	var screen := MeshInstance3D.new()
	screen.name = "Dark"
	screen.mesh = quad
	screen.extra_cull_margin = 16384.0
	_cam.add_child(screen)
	# The last amber points of the street: window lamps that outlast the sky.
	for at: Vector3 in [Vector3(-4.9, 3.2, -2.0), Vector3(4.9, 2.2, 4.0), Vector3(-4.9, 1.9, 8.0), Vector3(4.9, 4.4, -10.0)]:
		var lamp := StandardMaterial3D.new()
		lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lamp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lamp.albedo_color = Color(1.0, 0.62, 0.16)
		
		lamp.disable_fog = true
		lamp.render_priority = 110
		var box := BoxMesh.new()
		box.size = Vector3(0.12, 0.22, 0.12)
		box.material = lamp
		var mesh := MeshInstance3D.new()
		mesh.mesh = box
		mesh.position = at
		add_child(mesh)
		_ambers.append(mesh)


# ---------------------------------------------------------------- the timeline
func _shake(at: float, amp: float) -> Vector3:
	return Vector3(sin(at * 37.0) + 0.6 * sin(at * 71.0), sin(at * 43.0 + 2.0) + 0.6 * sin(at * 67.0),
			0.5 * sin(at * 29.0 + 4.0)) * amp


func _apply() -> void:
	match kind:
		"lift":
			_apply_lift()
		"stamp":
			_apply_stamp()
		"fall":
			_apply_fall()
	_apply_dust()


func _aim(pos: Vector3, look: Vector3, shake: Vector3, fov: float) -> void:
	_cam.fov = fov
	_cam.look_at_from_position(pos + Vector3(shake.x, shake.y, 0.0) * 0.1, look + Vector3(shake.y, shake.x, 0.0) * 0.3)
	_cam.rotate_object_local(Vector3.BACK, shake.z * 0.015)


func _light(amount: float) -> void:
	if _sun != null:
		_sun.light_energy = _sun_energy * amount
	if _dust_mat != null:
		_tint_dust(amount)
	if _env != null:
		_env.ambient_light_energy = _ambient * lerpf(0.35, 1.0, amount)
		_env.background_energy_multiplier = lerpf(0.35, 1.0, amount)
	if _sky != null:
		_sky.set_shader_parameter(&"drift", t * 0.1)


## Heaves itself off the roofs, slowly then faster, and swings over our heads.
func _apply_lift() -> void:
	var k: float = clampf(t / length, 0.0, 1.0)
	var up: float = k * k * (3.0 - 2.0 * k)
	_leg.position = Vector3(-3.0, 2.0, -15.0).lerp(Vector3(-0.5, 17.0, -1.0), up)
	_leg.rotation = Vector3(lerpf(-0.04, -0.38, up), 0.0, lerpf(0.06, -0.05, up))
	# Its shadow comes down the street and over us; only then do we look up.
	var slide: float = clampf(t / 1.15, 0.0, 1.0)
	_shade.position = Vector3(-0.5, 8.0, lerpf(-10.0, 14.0, slide))
	_shade.albedo_mix = 0.9 * (1.0 - smoothstep(1.5, 2.1, t))
	var under: float = 1.0 - clampf(absf(t - 1.15) / 0.35, 0.0, 1.0)
	_light(1.25 - 0.75 * under - 0.85 * smoothstep(0.55, 0.95, k))
	# The dust is unshaded: held down so it does not outshine the shadowed street.
	_tint_dust(0.3)
	var look: float = smoothstep(1.15, 1.85, t)
	_aim(Vector3(2.2, lerpf(2.4, 1.0, look), 15.0), Vector3(-0.6, lerpf(0.2, 13.5, look), -8.0),
			_shake(t, 0.12 + 0.3 * up), 62.0)


func _apply_stamp() -> void:
	# Hangs, then drops all at once.
	var drop: float = pow(clampf((t - 0.25) / (IMPACT_S - 0.25), 0.0, 1.0), 3.0)
	_leg.position = Vector3(FOOT.x, lerpf(19.0, FOOT.y, drop), FOOT.z)
	_leg.rotation = Vector3(lerpf(-0.12, 0.0, drop), 0.0, lerpf(-0.04, 0.02, drop))
	var after: float = maxf(t - IMPACT_S, 0.0)
	var hit: float = 0.0 if t < IMPACT_S else exp(-after * 3.0)
	_light(1.0 - 0.45 * drop)
	_apply_stacks(after)
	for i: int in _props.size():
		var rest: Transform3D = _rest[i]
		if after <= 0.0:
			_props[i].transform = rest
			continue
		# Each stall and line jumps as the ground wave passes it, then lands crooked.
		var away: float = absf(rest.origin.z - FOOT.z)
		var local: float = maxf(after - away * 0.012, 0.0)
		var near: float = clampf(1.0 - away / 34.0, 0.25, 1.0)
		var air: float = maxf(sin(minf(local / 0.55, 1.0) * PI), 0.0)
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var tilt: float = side * near * (0.55 * air + 0.16 * smoothstep(0.3, 0.55, local))
		var moved: Transform3D = rest
		moved.basis = Basis(Vector3(0.4, 0.0, 1.0).normalized(), tilt) * rest.basis
		moved.origin += Vector3(side * 0.3, 2.4, 0.5) * air * near
		_props[i].transform = moved
	var kick: float = 0.0 if t < IMPACT_S else exp(-after * 6.0)
	_aim(Vector3(2.4, 1.3 - 0.5 * kick, 14.0 + 0.7 * kick), Vector3(-1.2, lerpf(10.0, 6.5, drop) + 1.5 * kick, -8.0),
			_shake(t, 0.05 + 1.5 * hit), 62.0)
	_fill.set_shader_parameter("cover", smoothstep(length - 0.28, length - 0.09, t))
	_fill.set_shader_parameter("dark", smoothstep(length - 0.16, length - 0.02, t))


## The sky goes: the body tips over the town and the light leaves from the top down.
func _apply_fall() -> void:
	var k: float = clampf(t / length, 0.0, 1.0)
	var tip: float = k * k
	_body.position = Vector3(0.0, -6.0, -62.0)
	_body.scale = Vector3.ONE * 0.8
	_body.rotation = Vector3(lerpf(0.1, 0.85, tip), 0.0, 0.05)
	_leg.position = Vector3(FOOT.x - 2.0, FOOT.y, FOOT.z - 3.0)
	_leg.rotation = Vector3(0.3 * tip, 0.0, 0.05)
	_light(1.0 - smoothstep(0.0, 0.75, k))
	# Already down: the fall follows the stamp.
	_apply_stacks(10.0)
	_wipe.set_shader_parameter("fall", smoothstep(0.12, 0.9, k))
	for i: int in _ambers.size():
		var out_at: float = length * (0.86 + 0.03 * i)
		_ambers[i].visible = t < out_at
		# Once the dark is down they burn through it; before that the dust can hide them.
		((_ambers[i].mesh as BoxMesh).material as StandardMaterial3D).no_depth_test = k > 0.55
	_aim(Vector3(1.6, 1.4, 16.0), Vector3(-0.4, 10.0, -14.0), _shake(t, 0.15 + 0.5 * tip), 64.0)


func _apply_dust() -> void:
	for i: int in _puffs.size():
		var puff: Dictionary = _puffs[i]
		var age: float = t - float(puff["born"])
		var life: float = puff["life"]
		if age < 0.0 or age >= life:
			_dust.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -500, 0)))
			_dust.set_instance_custom_data(i, Color(0, 0, 0, 0))
			continue
		var k: float = age / life
		# Fast out of the blast, then braking; it keeps growing as it comes.
		var at: Vector3 = puff["at"] + (puff["vel"] as Vector3) * (1.0 - exp(-age * 1.6)) / 1.6
		var size: float = float(puff["size"]) * (0.3 + 0.7 * minf(age * 3.0, 1.0)) * (1.0 + 1.1 * k)
		# The flat bottom sits on the tilted street.
		at.y = maxf(at.y, 0.0454 * at.z + size * 0.32)
		var wide: float = size * 2.2
		_dust.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(wide, size, wide)), at))
		_dust.set_instance_custom_data(i, Color(smoothstep(0.65, 1.0, k), puff["seed"], 0.0, 1.0))
