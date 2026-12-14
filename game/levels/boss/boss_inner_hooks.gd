class_name BossInnerHooks
extends Node3D
## Climb (boss Phase 2, D-009 proposal C): four hooks lower on chains from the crane jibs, each with a
## grate perch below it, over the three Core Valves and the entry side. They stay through Phase 3, each
## under a cable anchor. A perch heats after `heat_after_s` of standing and burns like slag. Child of the
## boss stage at its origin; the hooks and perches exist only from Phase 2 on.

const HookScene := preload("res://levels/props/grapple_point.tscn")
const GrateScene := preload("res://art/env/level1/light_grate.glb")
## The hall's own open grating: the model's flat pale look would read as a hot plate.
const WreckMats := preload("res://art/env/level5/l5_wreck_mats.gd")
const HissSound := preload("res://audio/sfx/world/sfx_world_vent_hiss_rise_01.ogg")

const STATION_COUNT := 4
## Footprint of `light_grate.glb`, to scale it to a perch panel.
const GRATE_SIZE := Vector2(1.64, 1.02)
const CRANE_HEIGHT_M := 16.85
const CRANE_RADIUS_M := 25.5
const LINK_STEP_M := 0.24
## A grapple that ends this close to an inner hook arrived (an early release is further out).
const ARRIVE_M := 1.0
## Horizontal speed allowed while dropping from a hook to its perch, and for how long at most.
const CATCH_SPEED_MPS := 3.0
const CATCH_S := 0.8

@export var hook_radius_m: float = 10.5
@export var hook_height_m: float = 13.0
@export var perch_drop_m: float = 1.5
@export var perch_width_m: float = 2.0
## Two 1.5 m grate panels from the hook toward the Core: the inner edge is within 7 m of the valves.
@export var perch_inner_r: float = 8.1
@export var perch_outer_r: float = 11.1
@export_range(0.5, 10.0, 0.5) var heat_after_s: float = 3.0
@export_range(0.1, 5.0, 0.1) var lower_s: float = 1.5

var _hooks: Array[GrapplePoint] = []
var _carriages: Array[Node3D] = []
var _glows: Array[MeshInstance3D] = []
var _hisses: Array[AudioStreamPlayer3D] = []
var _down: bool = false
var _lowered: float = 0.0
var _stood_s: float = 0.0
var _stood_on: int = -1
var _bite_s: float = 0.0
var _pulling_to: GrapplePoint = null
var _catch_left: float = 0.0
var _girder_mat: Material


func _ready() -> void:
	var girder := get_node_or_null(^"../Geometry/CraneRail/Girder") as MeshInstance3D
	if girder != null:
		_girder_mat = girder.material_override
	_build_jibs()
	Events.grapple_started.connect(_on_grapple_started)
	Events.grapple_ended.connect(_on_grapple_ended)


func _exit_tree() -> void:
	if Events.grapple_started.is_connected(_on_grapple_started):
		Events.grapple_started.disconnect(_on_grapple_started)
	if Events.grapple_ended.is_connected(_on_grapple_ended):
		Events.grapple_ended.disconnect(_on_grapple_ended)


func _physics_process(delta: float) -> void:
	step(delta)


## Lowers or removes the set from the stage's phase, then runs the perch heat and the arrival catch.
func step(delta: float) -> void:
	var stage: Node = get_parent()
	var want: bool = stage != null and stage.has_method(&"get_phase") and int(stage.call(&"get_phase")) >= 2
	if want != _down:
		set_lowered(want)
	if not _down:
		return
	if _lowered < 1.0:
		_lowered = minf(_lowered + delta / lower_s, 1.0)
		_place_carriages()
	var player := _find_player()
	if player == null:
		return
	_step_catch(delta, player)
	_step_heat(delta, player)


## Drops the four hooks from the jibs (`true`) or takes them away (`false`).
func set_lowered(on: bool) -> void:
	if on == _down:
		return
	_down = on
	_reset_heat()
	_catch_left = 0.0
	_lowered = 0.0
	if on:
		for i: int in STATION_COUNT:
			_build_station(i)
		_place_carriages()
		return
	for c: Node3D in _carriages:
		var station: Node = c.get_parent()
		remove_child(station)
		station.queue_free()
	_carriages.clear()
	_hooks.clear()
	_glows.clear()
	_hisses.clear()


func get_hooks() -> Array[GrapplePoint]:
	return _hooks


## Bearing of station `i` from +Z (the entry side) toward +X.
func bearing(i: int) -> float:
	return float(i) * TAU / float(STATION_COUNT)


## World point on top of perch `i` at radius `r` around the hall axis.
func perch_point(i: int, r: float) -> Vector3:
	var b: float = bearing(i)
	return global_position + Vector3(sin(b) * r, hook_height_m - perch_drop_m, cos(b) * r)


func get_heat_s() -> float:
	return _stood_s


## Index of the perch `feet` (world) stands on, or -1.
func perch_at(feet: Vector3) -> int:
	var p: Vector3 = feet - global_position
	if absf(p.y - (hook_height_m - perch_drop_m)) > 0.3:
		return -1
	for i: int in STATION_COUNT:
		var local: Vector3 = p.rotated(Vector3.UP, -bearing(i))
		if absf(local.x) <= perch_width_m * 0.5 + 0.3 and local.z >= perch_inner_r - 0.3 \
				and local.z <= perch_outer_r + 0.3:
			return i
	return -1


## The hall's own player, else whoever is in the group.
func _find_player() -> CharacterBody3D:
	var own := get_node_or_null(^"../Player") as CharacterBody3D
	return own if own != null else get_tree().get_first_node_in_group(&"player") as CharacterBody3D


func _step_heat(delta: float, player: CharacterBody3D) -> void:
	var on: int = perch_at(player.global_position) if player.is_on_floor() else -1
	if on != _stood_on:
		_reset_heat()
		_stood_on = on
	if on < 0:
		return
	var was_hot: bool = _stood_s >= heat_after_s
	_stood_s += delta
	var mat := _glows[on].material_override as StandardMaterial3D
	mat.albedo_color.a = 0.85 * minf(_stood_s / heat_after_s, 1.0)
	_glows[on].visible = true
	if _stood_s < heat_after_s:
		return
	if not was_hot:
		_hisses[on].play()
	_bite_s += delta
	var stage: Node = get_parent()
	if _bite_s >= float(stage.get(&"slag_tick_s")):
		player.call(&"apply_damage", float(stage.get(&"slag_dps")) * _bite_s, stage)
		_bite_s = 0.0


func _reset_heat() -> void:
	_stood_s = 0.0
	_stood_on = -1
	_bite_s = 0.0
	for g: MeshInstance3D in _glows:
		g.visible = false


func _on_grapple_started(point: Node3D) -> void:
	_pulling_to = point as GrapplePoint if point in _hooks else null
	_catch_left = 0.0


## A grapple arrival keeps 13 m/s or more, which carries the player clean over a perch: an arrival at
## an inner hook drops them onto its grate instead. An early release keeps its speed.
func _on_grapple_ended() -> void:
	var hook: GrapplePoint = _pulling_to
	_pulling_to = null
	if hook == null or not is_instance_valid(hook):
		return
	var player := _find_player()
	if player == null or player.global_position.distance_to(hook.global_position) > ARRIVE_M:
		return
	player.velocity = Vector3.ZERO
	_catch_left = CATCH_S


func _step_catch(delta: float, player: CharacterBody3D) -> void:
	if _catch_left <= 0.0:
		return
	_catch_left -= delta
	if player.is_on_floor():
		_catch_left = 0.0
		return
	var flat := Vector2(player.velocity.x, player.velocity.z).limit_length(CATCH_SPEED_MPS)
	player.velocity = Vector3(flat.x, player.velocity.y, flat.y)


func _place_carriages() -> void:
	var lift: float = (CRANE_HEIGHT_M - hook_height_m) * (1.0 - smoothstep(0.0, 1.0, _lowered))
	for c: Node3D in _carriages:
		c.position.y = lift


## The fixed crane arms from the ring girder in to each station; the cable anchors hang under them.
func _build_jibs() -> void:
	for i: int in STATION_COUNT:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.45, 0.35, CRANE_RADIUS_M - perch_inner_r)
		var jib := MeshInstance3D.new()
		jib.name = "Jib_%d" % i
		jib.mesh = mesh
		jib.material_override = _girder_mat
		var mid: float = (CRANE_RADIUS_M + perch_inner_r) * 0.5
		jib.position = Vector3(sin(bearing(i)) * mid, CRANE_HEIGHT_M, cos(bearing(i)) * mid)
		jib.rotation.y = bearing(i)
		add_child(jib)


## One station, built along local +Z (outward): the carriage holds the hook, its chain, the grate
## panels, their hanger rods and the heat glow, and slides down as one.
func _build_station(i: int) -> void:
	var station := Node3D.new()
	station.name = "Station_%d" % i
	station.rotation.y = bearing(i)
	add_child(station)
	var carriage := Node3D.new()
	carriage.name = "Carriage"
	station.add_child(carriage)
	_carriages.append(carriage)

	var hook := HookScene.instantiate() as GrapplePoint
	hook.name = "InnerHook_%d" % i
	hook.position = Vector3(0.0, hook_height_m, hook_radius_m)
	carriage.add_child(hook)
	_hooks.append(hook)

	var top: float = hook_height_m - perch_drop_m
	var length: float = perch_outer_r - perch_inner_r
	var panel_len: float = length * 0.5
	for n: int in 2:
		var panel := GrateScene.instantiate() as Node3D
		panel.name = "Grate_%d" % n
		panel.position = Vector3(0.0, top, perch_inner_r + panel_len * (float(n) + 0.5))
		panel.scale = Vector3(perch_width_m / GRATE_SIZE.x, 1.0, panel_len / GRATE_SIZE.y)
		for mesh_node: Node in panel.find_children("*", "MeshInstance3D", true, false):
			(mesh_node as MeshInstance3D).material_override = WreckMats.grate()
		carriage.add_child(panel)

	var body := StaticBody3D.new()
	body.name = "Perch"
	body.position = Vector3(0.0, top - 0.06, perch_inner_r + length * 0.5)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(perch_width_m, 0.12, length)
	shape.shape = box
	body.add_child(shape)
	carriage.add_child(body)

	var glow := MeshInstance3D.new()
	glow.name = "HeatGlow"
	var plate := BoxMesh.new()
	plate.size = Vector3(perch_width_m - 0.1, 0.02, length - 0.1)
	glow.mesh = plate
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hot.albedo_color = Color(0.85, 0.36, 0.2, 0.0) # the geysers' orange
	glow.material_override = hot
	glow.position = Vector3(0.0, top - 0.13, perch_inner_r + length * 0.5)
	glow.visible = false
	carriage.add_child(glow)
	_glows.append(glow)

	var hiss := AudioStreamPlayer3D.new()
	hiss.name = "Hiss"
	hiss.stream = HissSound
	hiss.bus = &"SFX"
	hiss.position = Vector3(0.0, top, perch_inner_r + length * 0.5)
	carriage.add_child(hiss)
	_hisses.append(hiss)

	# four rods from the perch corners to the chain above the hook
	var apex := Vector3(0.0, hook_height_m + 1.2, hook_radius_m)
	for x: float in [-0.5, 0.5]:
		for z: float in [perch_inner_r, perch_outer_r]:
			var corner := Vector3(x * perch_width_m, top, z)
			var rod := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.025
			cyl.bottom_radius = 0.025
			cyl.height = corner.distance_to(apex)
			cyl.radial_segments = 5
			cyl.rings = 1
			rod.mesh = cyl
			rod.material_override = _girder_mat
			rod.position = (corner + apex) * 0.5
			rod.basis = Basis(Quaternion(Vector3.UP, corner.direction_to(apex)))
			carriage.add_child(rod)

	# the chain up to the jib: one MultiMesh of links, every other one turned a quarter
	var link := TorusMesh.new()
	link.inner_radius = 0.08
	link.outer_radius = 0.15
	link.rings = 8
	link.ring_segments = 4
	var links := MultiMesh.new()
	links.transform_format = MultiMesh.TRANSFORM_3D
	links.mesh = link
	var foot := Vector3(0.0, hook_height_m + 0.45, hook_radius_m)
	links.instance_count = int((CRANE_HEIGHT_M - foot.y) / LINK_STEP_M) + 1
	for n: int in links.instance_count:
		var turn := Basis(Vector3.UP, float(n % 2) * PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5)
		links.set_instance_transform(n, Transform3D(turn, foot + Vector3.UP * LINK_STEP_M * float(n)))
	var chain := MultiMeshInstance3D.new()
	chain.name = "Chain"
	chain.multimesh = links
	chain.material_override = _girder_mat
	carriage.add_child(chain)
