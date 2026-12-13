extends Node3D
## The Herald's entrance (#2024), 5 s, seen from the ground: it lies folded on its stilts, stamps them
## into place and keeps rising, the cloth settles, the horns open one by one and the first sermon
## blast shakes the frame. Root of `hero_shot.tscn`; the enemy ends at the origin facing -Z. The
## `hero` animation is baked by `proof/hero_shot_build.gd`; this script builds the props and dust,
## cuts the crown into its separate horns and draws the blast ring. Visuals only: no AI, no collision.

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const CONCRETE := Color("#8c6a5c")
const CONCRETE_DARK := Color("#665048")
const RUST := Color("#7c3b2e")
const DUST := Color(0.66, 0.53, 0.42, 0.55)
## Islands of the crown mesh with fewer vertices are rivets: they ride with the nearest horn.
const HORN_MIN_VERTS := 60
## A shut horn: turned this far toward lying back over the head, and drawn in to this size.
const SHUT_TURN := 0.9
const SHUT_SCALE := 0.32

## Horns opened so far (fraction = the next one part way). Keyed by the animation.
@export var horns_open: float = 0.0:
	set(value):
		horns_open = value
		_apply_horns()
## 0 = no ring, else how far the blast ring has run out (1 = gone).
@export var ring: float = 0.0:
	set(value):
		ring = value
		_apply_ring()

var _horns: Array[Node3D] = []
var _ring_mesh: MeshInstance3D
var _ring_mat: StandardMaterial3D


func _ready() -> void:
	if get_tree().current_scene == self:
		_build_standalone_stage()
	var visual := $Herald as HeraldVisual
	for tree: Node in visual.find_children("*", "AnimationTree", true, false):
		(tree as AnimationTree).active = false
	_split_crown(visual)
	_build_set()
	_build_ring()
	_setup_dust($DustL as CPUParticles3D, 24, 2.2, 0.6)
	_setup_dust($DustR as CPUParticles3D, 24, 2.2, 0.6)
	_setup_dust($DustBlast as CPUParticles3D, 60, 6.0, 0.95)
	_apply_horns()
	_apply_ring()


## The horn pieces, left to right, in the order they open.
func get_horns() -> Array[Node3D]:
	return _horns


## Cuts the one crown mesh into its separate horns, each on its own pivot under the `crown` bone.
func _split_crown(visual: HeraldVisual) -> void:
	var crown := visual.horn_crown as MeshInstance3D
	if crown == null:
		return
	var skeletons: Array[Node] = visual.find_children("*", "Skeleton3D", true, false)
	var skeleton := skeletons[0] as Skeleton3D
	var rest: Transform3D = skeleton.get_bone_global_rest(skeleton.find_bone("crown"))
	var arrays: Array = crown.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var islands: Array[PackedInt32Array] = _islands(verts, indices)
	var at := BoneAttachment3D.new()
	at.name = "HornsAttach"
	skeleton.add_child(at)
	at.bone_name = "crown"
	for tris: PackedInt32Array in islands:
		var base := Vector3.ZERO
		var middle := Vector3.ZERO
		var nearest: float = INF
		for i: int in tris:
			middle += verts[i] / float(tris.size())
			var d: float = verts[i].distance_squared_to(rest.origin)
			if d < nearest:
				nearest = d
				base = verts[i]
		var horn := Node3D.new()
		horn.name = "Horn%d" % _horns.size()
		horn.set_meta(&"open", rest.affine_inverse() * Transform3D(Basis.IDENTITY, base))
		var turn := Quaternion((middle - base).normalized(), Vector3(0.0, 0.45, 1.0).normalized())
		horn.set_meta(&"shut", rest.affine_inverse() * Transform3D(
				Basis(Quaternion.IDENTITY.slerp(turn, SHUT_TURN)).scaled(Vector3.ONE * SHUT_SCALE), base))
		var mesh := MeshInstance3D.new()
		mesh.mesh = _sub_mesh(arrays, tris)
		mesh.material_override = crown.get_surface_override_material(0)
		mesh.position = -base
		horn.add_child(mesh)
		at.add_child(horn)
		_horns.append(horn)
	crown.visible = false


## Triangle corner indices of each connected piece, left to right.
static func _islands(verts: PackedVector3Array, indices: PackedInt32Array) -> Array[PackedInt32Array]:
	var keys: Dictionary = {}
	var parent: Array[int] = []
	var weld: PackedInt32Array = PackedInt32Array()
	for v: Vector3 in verts:
		var key := Vector3i((v * 1000.0).round())
		if not keys.has(key):
			keys[key] = parent.size()
			parent.append(parent.size())
		weld.append(keys[key])
	for t: int in range(0, indices.size(), 3):
		for k: int in [1, 2]:
			parent[_find(parent, weld[indices[t + k]])] = _find(parent, weld[indices[t]])
	var groups: Dictionary = {}
	for t: int in range(0, indices.size(), 3):
		var root: int = _find(parent, weld[indices[t]])
		var tris: PackedInt32Array = groups.get(root, PackedInt32Array())
		for k: int in 3:
			tris.append(indices[t + k])
		groups[root] = tris
	var big: Array[PackedInt32Array] = []
	var small: Array[PackedInt32Array] = []
	for tris: PackedInt32Array in groups.values():
		var used: Dictionary = {}
		for i: int in tris:
			used[i] = true
		if used.size() >= HORN_MIN_VERTS:
			big.append(tris)
		else:
			small.append(tris)
	for tris: PackedInt32Array in small:
		var best: int = 0
		var best_d: float = INF
		for b: int in big.size():
			var d: float = _centre(verts, big[b]).distance_squared_to(_centre(verts, tris))
			if d < best_d:
				best_d = d
				best = b
		big[best] = big[best] + tris
	big.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool:
		return _centre(verts, a).x < _centre(verts, b).x)
	return big


static func _centre(verts: PackedVector3Array, tris: PackedInt32Array) -> Vector3:
	var sum := Vector3.ZERO
	for i: int in tris:
		sum += verts[i]
	return sum / float(tris.size())


static func _find(parent: Array[int], x: int) -> int:
	while parent[x] != x:
		parent[x] = parent[parent[x]]
		x = parent[x]
	return x


static func _sub_mesh(arrays: Array, tris: PackedInt32Array) -> ArrayMesh:
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV]:
		if arrays[slot] == null:
			continue
		var from: Variant = arrays[slot]
		var to: Variant = from.duplicate()
		to.resize(tris.size())
		for i: int in tris.size():
			to[i] = from[tris[i]]
		out[slot] = to
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh


func _apply_horns() -> void:
	for i: int in _horns.size():
		var t: float = clampf(horns_open - float(i), 0.0, 1.0)
		var u: float = t - 1.0
		var eased: float = 1.0 + u * u * (2.7 * u + 1.7) if t > 0.0 else 0.0 # snaps past, settles back
		var shut: Transform3D = _horns[i].get_meta(&"shut")
		var open: Transform3D = _horns[i].get_meta(&"open")
		var a: Quaternion = shut.basis.get_rotation_quaternion()
		var b: Quaternion = open.basis.get_rotation_quaternion()
		var turn: Quaternion = a.slerpni(b, eased) if t < 1.0 else b
		var size: Vector3 = shut.basis.get_scale().lerp(open.basis.get_scale(), eased)
		_horns[i].transform = Transform3D(Basis(turn) * Basis.from_scale(size), open.origin)


## Run on its own there is no level: a light, a sky colour and a floor.
func _build_standalone_stage() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45.0, 150.0, 0.0)
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(16.0, 16.0)
	floor_mesh.mesh = plane
	floor_mesh.material_override = _material(CONCRETE_DARK)
	add_child(floor_mesh)


## Broken slabs round its feet and two bent loudspeaker poles behind it.
func _build_set() -> void:
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)
	var wall: ShaderMaterial = _material(CONCRETE)
	var dark: ShaderMaterial = _material(CONCRETE_DARK)
	var rust: ShaderMaterial = _material(RUST)
	# size, position, roll and yaw in degrees, material
	var blocks: Array = [
		[Vector3(0.9, 0.22, 0.6), Vector3(-1.55, 0.09, -0.5), 9.0, 24.0, wall],
		[Vector3(0.5, 0.3, 0.45), Vector3(-1.95, 0.14, 0.45), -7.0, -15.0, dark],
		[Vector3(0.7, 0.16, 0.5), Vector3(1.6, 0.07, -0.3), -10.0, -30.0, dark],
		[Vector3(0.42, 0.34, 0.4), Vector3(1.9, 0.16, 0.7), 6.0, 40.0, wall],
		[Vector3(0.22, 0.13, 0.2), Vector3(-0.95, 0.06, -1.0), 14.0, 10.0, dark],
		[Vector3(0.18, 0.1, 0.22), Vector3(1.05, 0.05, -0.95), -18.0, 55.0, wall],
		[Vector3(1.3, 0.85, 0.4), Vector3(-2.35, 0.42, 1.8), 3.0, 14.0, dark],
		[Vector3(1.0, 1.15, 0.4), Vector3(2.45, 0.57, 1.9), -4.0, -18.0, wall],
		[Vector3(0.11, 3.0, 0.11), Vector3(-1.9, 1.48, 1.5), 6.0, 0.0, rust],
		[Vector3(0.11, 2.5, 0.11), Vector3(1.95, 1.23, 1.6), -8.0, 0.0, rust],
		[Vector3(0.6, 0.07, 0.07), Vector3(-1.98, 2.75, 1.5), 12.0, 0.0, rust],
	]
	for block: Array in blocks:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = block[0]
		mesh.mesh = box
		mesh.position = block[1]
		mesh.rotation_degrees = Vector3(0.0, block[3], block[2])
		mesh.material_override = block[4]
		props.add_child(mesh)
	for speaker: Array in [[Vector3(-2.2, 2.82, 1.4), 28.0], [Vector3(2.1, 2.45, 1.5), -34.0]]:
		var horn := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.06
		cone.bottom_radius = 0.34
		cone.height = 0.5
		cone.radial_segments = 10
		horn.mesh = cone
		horn.position = speaker[0]
		horn.rotation_degrees = Vector3(90.0, speaker[1], 0.0)
		horn.material_override = rust
		props.add_child(horn)
		var mouth := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.26
		disc.bottom_radius = 0.26
		disc.height = 0.02
		mouth.mesh = disc
		mouth.position.y = -0.255
		mouth.material_override = _material(Color("#241a1a"))
		horn.add_child(mouth)


func _build_ring() -> void:
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.name = "BlastRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 4
	_ring_mesh.mesh = torus
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mesh.material_override = _ring_mat
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mesh.position.y = 0.12
	add_child(_ring_mesh)


func _apply_ring() -> void:
	if _ring_mesh == null:
		return
	_ring_mesh.visible = ring > 0.0 and ring < 1.0
	var radius: float = lerpf(0.6, 6.0, ring)
	_ring_mesh.scale = Vector3(radius, 1.0 + 2.0 * (1.0 - ring), radius)
	_ring_mat.albedo_color = Color(1.0, 0.82, 0.55, 0.85 * (1.0 - ring))


func _material(colour: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = COMIC_SHADER
	material.set_shader_parameter(&"albedo_color", colour)
	return material


## A flat ring of soft puffs that runs out along the floor and thins away.
func _setup_dust(dust: CPUParticles3D, amount: int, speed: float, size: float) -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var puff := GradientTexture2D.new()
	puff.gradient = gradient
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = puff
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = material
	dust.mesh = quad
	dust.amount = amount
	dust.lifetime = 0.8
	dust.one_shot = true
	dust.explosiveness = 0.95
	dust.use_fixed_seed = true
	dust.seed = 2024
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = 0.4
	dust.emission_ring_inner_radius = 0.2
	dust.emission_ring_height = 0.05
	dust.direction = Vector3.FORWARD
	dust.spread = 180.0
	dust.flatness = 0.92
	dust.initial_velocity_min = speed * 0.4
	dust.initial_velocity_max = speed
	dust.damping_min = speed * 1.6
	dust.damping_max = speed * 2.2
	dust.gravity = Vector3(0.0, 0.35, 0.0)
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.1
	var fade := Gradient.new()
	fade.set_color(0, DUST)
	fade.set_color(1, Color(DUST, 0.0))
	dust.color_ramp = fade
