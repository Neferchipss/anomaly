extends Node3D
## One of the opening film's three "the machine crushes the town" shots (s09a, s09b, s09c; #2196).
## The street is the real Slanted Bazaar with its gameplay nodes taken out; the leg is the boss piston arm.
## The `shot` animation only moves `t` (seconds): everything is worked out from `t`, so a seek shows the
## same picture as playing to that time.

const STREET := "res://levels/level3/l3_a1_slanted_bazaar.tscn"
const LEG := "res://art/enemies/boss/piston_arm.glb"
const BODY := "res://art/props/wreck_backdrop/wreck_backdrop.glb"
const FIREBALL := preload("res://shaders/vfx/spatial_vfx_comic_fireball.gdshader")
const FIREBALL_INK := preload("res://shaders/vfx/spatial_vfx_comic_fireball_outline.gdshader")
## Gameplay the film does not want: the fight, the player, the HUD, the music, pickups and helpers.
const STRIP: Array[String] = ["Arena", "Player", "HUD", "CombatMusic", "PickupSpots", "NavRegion", "NavLinks",
		"BreadcrumbLamps", "GrapplePoints", "InkMerge", "PlayerSpawn", "KiteOrbit1", "WreckBackdrop",
		# The near walkway would hide the sky from the film's low camera.
		"Geometry/Bridges/BridgeNorth", "Geometry/Bridges/BridgeNorth_Beam0", "Geometry/Bridges/BridgeNorth_Beam1",
		"Geometry/Bridges/BridgeNorth_Beam2"]
const LEG_WIDTH_M := 19.0
const IMPACT_S := 1.0
const DUST_TONES := {"core_color": "b98e62", "mid_color": "a07750", "deep_color": "86603f",
		"smoke_lit_color": "94704f", "smoke_dark_color": "6c4c37", "ink_color": "3a261c"}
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
uniform float rim_width = 0.34;
uniform vec3 edge : source_color = vec3(1.0, 0.56, 0.24);
void fragment() {
	vec3 base = texture(paint, UV).rgb;
	float side = dot(NORMAL, normalize(vec3(0.85, 0.35, 0.2)));
	float facing = abs(dot(NORMAL, VIEW));
	float rim = step(facing, rim_width) * step(0.1, side);
	float plane = step(0.45, side);
	ALBEDO = mix(base * dim * (1.0 + plane * 0.8), edge, rim);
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
	_skin(arm, 0.065)
	# The leg carries on out of the frame: a second length of the same arm above the first.
	var upper := arm.duplicate() as Node3D
	upper.basis = Basis(Vector3.UP, PI * 0.6) * arm.basis.scaled(Vector3.ONE * 1.35)
	upper.position = Vector3(1.5, _leg_tip * 0.82, -2.0) + Basis(Vector3.UP, PI * 0.6) * (arm.position * 1.35)
	_leg.add_child(upper)


func _build_dust() -> void:
	var ink := ShaderMaterial.new()
	ink.shader = FIREBALL_INK
	ink.set_shader_parameter("outline_width", 0.012)
	ink.set_shader_parameter("distance_scale", 0.0004)
	ink.set_shader_parameter("ink_color", Color("2a1a14"))
	var mat := ShaderMaterial.new()
	mat.shader = FIREBALL
	mat.next_pass = ink
	# Both passes write ALPHA, so neither writes depth: the ink goes down first and the fill over it,
	# leaving a drawn line round each cloud instead of a flat black disc.
	ink.render_priority = -1
	for key: String in {"core_boost": 1.0, "mid_boost": 1.0}:
		mat.set_shader_parameter(key, 1.0)
	mat.set_shader_parameter("halftone_cell_px", 7.0)
	_dust_mat = mat
	_tint_dust(1.0)
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 24
	sphere.rings = 14
	sphere.material = mat
	_fill_puffs()
	_dust = MultiMesh.new()
	_dust.transform_format = MultiMesh.TRANSFORM_3D
	_dust.use_custom_data = true
	_dust.mesh = sphere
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


## One group of puffs: born between `from` and `to`, placed within `spread` of `at`, flying at `vel`.
func _burst(count: int, from: float, to: float, at: Vector3, spread: Vector3, vel: Vector3, size: float,
		life: float) -> void:
	for i: int in int(count * 1.7):
		var jitter := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		_puffs.append({"born": _rng.randf_range(from, to), "at": at + jitter * spread,
				"vel": vel * _rng.randf_range(0.6, 1.3) + jitter * vel.length() * 0.25,
				"size": size * _rng.randf_range(0.45, 1.05), "life": life * _rng.randf_range(0.8, 1.2),
				"seed": _rng.randf() * TAU})


func _fill_puffs() -> void:
	match kind:
		"lift":
			# Sand and roof dust dragged up and shed by the rising foot.
			_burst(30, -0.6, 1.6, Vector3(-3, 6, -13), Vector3(3.5, 1.0, 3.0), Vector3(0, -2.5, 0.6), 2.2, 2.2)
			_burst(16, -0.8, 0.6, Vector3(-3, 3, -13), Vector3(7, 0.5, 4), Vector3(0, 1.6, 1.0), 3.6, 3.0)
			_burst(24, 0.7, 2.2, Vector3(-1, 15, -2), Vector3(3, 1.0, 3), Vector3(0, -6.0, 0.0), 0.9, 1.4)
		"stamp":
			var hit := Vector3(FOOT.x, 2.0, FOOT.z + 5.0)
			# The ring that shoots out, the column that climbs, the wave that runs down the street into the lens.
			_burst(46, IMPACT_S - 0.03, IMPACT_S + 0.08, hit, Vector3(5, 1, 3), Vector3(0, 1.0, 9.0), 3.4, 2.4)
			_burst(22, IMPACT_S, IMPACT_S + 0.15, hit, Vector3(7, 1.5, 4), Vector3(0, 6.5, 1.5), 4.2, 2.6)
			_burst(30, IMPACT_S + 0.1, IMPACT_S + 0.5, hit + Vector3(3, -1, 2), Vector3(3, 0.6, 2), Vector3(0, 0.8, 15.0), 2.6, 1.9)
			_burst(40, IMPACT_S + 0.75, IMPACT_S + 1.3, Vector3(1.8, 1.5, 9.0), Vector3(3.5, 1.8, 1.0), Vector3(0, 0.4, 7.5), 2.4, 1.4)
			_burst(34, IMPACT_S + 0.05, IMPACT_S + 0.5, Vector3(-0.5, 0.15, -3.0), Vector3(5, 0.25, 3), Vector3(0, 0.2, 5.0), 1.2, 2.0)
		"fall":
			_burst(46, -0.8, 0.3, Vector3(0, 0.5, -6), Vector3(8, 0.8, 9), Vector3(0, 0.5, 1.6), 3.4, 3.4)
			_burst(30, -0.8, 0.3, Vector3(0, 0.15, 2), Vector3(6, 0.25, 8), Vector3(0, 0.1, 1.4), 1.2, 3.4)
			_burst(20, 0.5, 1.3, Vector3(0, 1.0, -18), Vector3(10, 1, 4), Vector3(0, 2.0, 7.0), 5.0, 2.4)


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
		_env.background_energy_multiplier = lerpf(0.3, 0.85, amount)


## Heaves itself off the roofs, slowly then faster, and swings over our heads.
func _apply_lift() -> void:
	var k: float = clampf(t / length, 0.0, 1.0)
	var up: float = k * k * (3.0 - 2.0 * k)
	_leg.position = Vector3(-3.0, 2.0, -15.0).lerp(Vector3(-0.5, 17.0, -1.0), up)
	_leg.rotation = Vector3(lerpf(-0.04, -0.38, up), 0.0, lerpf(0.06, -0.05, up))
	_light(1.0 - 0.7 * smoothstep(0.45, 0.95, k))
	_aim(Vector3(2.2, 1.0, 15.0), Vector3(-0.6, lerpf(8.0, 13.5, up), -8.0), _shake(t, 0.12 + 0.3 * up), 62.0)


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
		# Fast out of the blast, then braking.
		var at: Vector3 = puff["at"] + (puff["vel"] as Vector3) * (1.0 - exp(-age * 1.6)) / 1.6
		var size: float = float(puff["size"]) * (0.35 + 0.65 * (1.0 - pow(1.0 - minf(k * 3.0, 1.0), 2.0))) * (1.0 + 0.5 * k)
		# Kept clear of the tilted street, so no cloud is cut off in a straight line.
		at.y = maxf(at.y, 0.0454 * at.z + size * 0.45)
		var turn := Basis(Vector3(0.3, 1.0, 0.2).normalized(), float(puff["seed"]) + age * 0.25)
		_dust.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * size), at))
		# The fire shader's life runs hot to dead; dust only uses the cooled, banded part of it.
		_dust.set_instance_custom_data(i, Color(lerpf(0.12, 0.98, k * k), 0.55, puff["seed"], 1.0))
