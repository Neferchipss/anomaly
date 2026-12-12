extends Node3D
## Comic blast for the Pouncer's bottles: the bottle spins off on a short corkscrew path, then
## blows in an inked starburst with a ground ring showing the damage area, shards, a dust puff
## and a few ink flecks. Every node it makes is a child of this one and it frees itself.

const INK := Color("#141012")
const CORE := Color("#fff6dc")
const FIRE := Color("#f0532b")
const POINTS := 11
const DUST := Color("#a8957a")
const GLASS := Color("#fff6dc")
const FLECKS := 7
const PUFFS := 5
## Dust and flecks outlast the flash by this factor.
const TAIL := 1.5

## Blast radius the ring and star are sized to.
var radius_m: float = 3.0
## Set 0..1 to hold one moment (proof shots); negative plays and frees itself.
var frozen_progress: float = -1.0
## Seconds the bottle corkscrews away before it blows. 0 skips the flight (the Kite's crash).
var bottle_flight_s: float = 0.0

var _age: float = 0.0
var _star: Node3D
var _shards: Array[Node3D] = []
var _ring: MeshInstance3D
var _bottle: Node3D
var _puffs: Array[MeshInstance3D] = []
var _flecks: Array[MeshInstance3D] = []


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
	_build_bottle()
	_build_dust()
	_apply(maxf(frozen_progress, 0.0))


func _process(delta: float) -> void:
	if frozen_progress >= 0.0:
		_apply(frozen_progress)
		return
	_age += delta
	var total: float = _total_s()
	if _age >= total:
		queue_free()
		return
	_apply(_age / total)


func _blast_s() -> float:
	return maxf(0.01, Tune.data.pouncer_burst_vfx_s)


func _total_s() -> float:
	return bottle_flight_s + _blast_s() * TAIL


## `progress` runs 0..1 over the flight and then the blast.
func _apply(progress: float) -> void:
	var total: float = _total_s()
	var age: float = progress * total
	var flying: bool = age < bottle_flight_s
	_bottle.visible = flying
	if flying:
		_apply_flight(age / bottle_flight_s)
	var t: float = 0.0 if flying else (age - bottle_flight_s) / _blast_s()
	_star.visible = not flying
	_ring.visible = not flying
	for shard: Node3D in _shards:
		shard.visible = not flying
	if flying:
		for node: Node3D in _puffs + _flecks:
			node.visible = false
		return
	# Snap out in the first quarter, hold, then collapse.
	var grow: float = clampf(t / 0.25, 0.35, 1.0)
	var fade: float = 1.0 - clampf((t - 0.55) / 0.45, 0.0, 1.0)
	_star.scale = Vector3.ONE * maxf(0.05, grow * fade)
	_ring.scale = Vector3.ONE * maxf(0.05, grow)
	_ring.visible = fade > 0.4
	for shard: Node3D in _shards:
		var dir: Vector3 = shard.get_meta(&"dir")
		shard.position = dir * radius_m * (0.45 + 0.65 * minf(t, 1.0))
		shard.visible = fade > 0.05
	_apply_tail(clampf(t / TAIL, 0.0, 1.0))


## The bottle climbs and drifts out on a widening spiral while it spins about its own axis.
func _apply_flight(f: float) -> void:
	var angle: float = f * TAU * 1.5
	var reach: float = 0.15 + 0.55 * f
	_bottle.position = Vector3(cos(angle) * reach, 0.2 + 0.9 * f, sin(angle) * reach)
	_bottle.rotation = Vector3(f * TAU * 2.0, angle, f * TAU * 3.0)


## Dust billows out and settles; flecks fly out on ballistic arcs and shrink away.
func _apply_tail(u: float) -> void:
	for i: int in _puffs.size():
		var puff: MeshInstance3D = _puffs[i]
		var dir: Vector3 = puff.get_meta(&"dir")
		puff.visible = u < 1.0
		puff.position = dir * radius_m * 0.95 * (1.0 - pow(1.0 - u, 2.0))
		var swell: float = sin(clampf(u, 0.0, 1.0) * PI) * 0.6 + 0.4 * (1.0 - u)
		puff.scale = Vector3.ONE * maxf(0.02, radius_m * 0.24 * swell * (0.8 + 0.1 * float(i % 3)))
	for fleck: MeshInstance3D in _flecks:
		var dir: Vector3 = fleck.get_meta(&"dir")
		fleck.visible = u < 1.0
		fleck.position = dir * radius_m * 0.8 * u + Vector3(0.0, -2.2 * u * u, 0.0)
		fleck.rotation = Vector3(u * 9.0, u * 6.0, 0.0)
		fleck.scale = Vector3.ONE * maxf(0.01, 1.0 - u)


func _build_bottle() -> void:
	_bottle = Node3D.new()
	add_child(_bottle)
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.1
	cyl.bottom_radius = 0.1
	cyl.height = 0.32
	body.mesh = cyl
	body.material_override = _flat(GLASS)
	_bottle.add_child(body)
	var neck := MeshInstance3D.new()
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.04
	neck_mesh.bottom_radius = 0.06
	neck_mesh.height = 0.18
	neck.mesh = neck_mesh
	neck.position.y = 0.24
	neck.material_override = _flat(INK)
	_bottle.add_child(neck)
	_bottle.scale = Vector3.ONE * 2.2
	_bottle.visible = bottle_flight_s > 0.0


func _build_dust() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	for i: int in PUFFS:
		var puff := MeshInstance3D.new()
		puff.mesh = sphere
		puff.material_override = _flat(DUST if i % 2 == 0 else CORE)
		var a: float = TAU * float(i) / float(PUFFS) + 0.4
		puff.set_meta(&"dir", Vector3(cos(a), -0.2 + 0.1 * float(i % 2), sin(a)))
		add_child(puff)
		_puffs.append(puff)
	var flake := PrismMesh.new()
	flake.size = Vector3(0.12, 0.2, 0.06)
	for i: int in FLECKS:
		var fleck := MeshInstance3D.new()
		fleck.mesh = flake
		fleck.material_override = _flat(INK)
		var a: float = TAU * float(i) / float(FLECKS) + 1.1
		fleck.set_meta(&"dir", Vector3(cos(a), 0.6 + 0.25 * float(i % 3), sin(a)).normalized())
		add_child(fleck)
		_flecks.append(fleck)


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
