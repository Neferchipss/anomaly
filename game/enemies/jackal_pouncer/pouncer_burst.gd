extends Node3D
## Placeholder comic blast for the Pouncer's bottles (lane `feel` replaces it): a flat inked
## starburst that snaps to full radius, a ground ring showing the damage area, and shards.

const INK := Color("#141012")
const CORE := Color("#fff6dc")
const FIRE := Color("#f0532b")
const POINTS := 11

## Blast radius the ring and star are sized to.
var radius_m: float = 3.0
## Set 0..1 to hold one moment (proof shots); negative plays and frees itself.
var frozen_progress: float = -1.0

var _age: float = 0.0
var _star: Node3D
var _shards: Array[Node3D] = []
var _ring: MeshInstance3D


func _ready() -> void:
	_star = Node3D.new()
	add_child(_star)
	_add_star(radius_m * 0.78, INK, 0)
	_add_star(radius_m * 0.68, FIRE, 1)
	_add_star(radius_m * 0.36, CORE, 2)

	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius_m - 0.12
	torus.outer_radius = radius_m
	_ring.mesh = torus
	_ring.material_override = _flat(FIRE)
	add_child(_ring)

	var shard_mesh := PrismMesh.new()
	shard_mesh.size = Vector3(0.22, 0.42, 0.14)
	for i: int in 9:
		var shard := MeshInstance3D.new()
		shard.mesh = shard_mesh
		shard.material_override = _flat(INK if i % 2 == 0 else FIRE)
		var angle: float = TAU * float(i) / 9.0
		var dir := Vector3(cos(angle), 0.25 + 0.35 * float(i % 3), sin(angle)).normalized()
		shard.set_meta(&"dir", dir)
		shard.basis = Basis(Quaternion(Vector3.UP, dir))
		add_child(shard)
		_shards.append(shard)
	_apply(maxf(frozen_progress, 0.0))


func _process(delta: float) -> void:
	if frozen_progress >= 0.0:
		_apply(frozen_progress)
		return
	_age += delta
	var t: float = _age / maxf(0.01, Tune.data.pouncer_burst_vfx_s)
	if t >= 1.0:
		queue_free()
		return
	_apply(t)


func _apply(t: float) -> void:
	# Snap out in the first quarter, hold, then collapse.
	var grow: float = clampf(t / 0.25, 0.35, 1.0)
	var fade: float = 1.0 - clampf((t - 0.55) / 0.45, 0.0, 1.0)
	_star.scale = Vector3.ONE * maxf(0.05, grow * fade)
	_ring.scale = Vector3.ONE * maxf(0.05, grow)
	_ring.visible = fade > 0.4
	for shard: Node3D in _shards:
		var dir: Vector3 = shard.get_meta(&"dir")
		shard.position = dir * radius_m * (0.45 + 0.65 * t)


## A camera-facing jagged star; later layers draw on top.
func _add_star(size: float, colour: Color, layer: int) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = POINTS * 2
	for i: int in count:
		tool.add_vertex(Vector3.ZERO)
		for j: int in [i, i + 1]:
			var angle: float = TAU * float(j % count) / float(count)
			var reach: float = size * (1.0 if j % 2 == 0 else 0.55)
			tool.add_vertex(Vector3(cos(angle) * reach, sin(angle) * reach, 0.0))
	var mat := _flat(colour)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = layer > 0
	mat.render_priority = layer
	var inst := MeshInstance3D.new()
	inst.mesh = tool.commit()
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_star.add_child(inst)


func _flat(colour: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = colour
	return mat
