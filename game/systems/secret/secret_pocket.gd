class_name SecretPocket
extends Node3D
## A walk-in alcove with a door (D-006 proposal C, Secrets). Origin on the floor at the door, the
## alcove runs toward -Z. `tool` says what opens it: `&""` a `SecretPadlock` (set its `pocket`
## path to this node), `&"grapple"` a dead hook out front, `&"satchel"` a sealed vent plate in the
## door, `&"any"` both. Tool devices are inert until the player owns the tool, so a first run shows
## a shut pocket that tells you what it wants. Walking into the inside once it is open reports
## `Ledger.report_secret(level_id, secret_id, tool != &"")` a single time.
## Falling out of the pocket is covered by the player's fall death (#610): no second mechanism here.
## Numbers: `Tune.data.secret_kit_*`.

signal opened()

const GrapplePointScene := preload("res://levels/props/grapple_point.tscn")
## Low-poly copies of the SAM 3D lifts (tools/proof/sam3d_lowpoly.gd): half their triangles, same look.
const HatchScene := preload("res://systems/secret/secret_hatch_model.tscn")
const SealedVentScene := preload("res://systems/secret/secret_vent_model.tscn")
## Model extents (m) the scenes are fitted from: the hatch is 1 x 1 x 0.7, the vent 0.9 x 0.75 x 0.86.
## The hatch's hinges are on its -X side (its left as you face it): `open()` swings the door out on
## the `Hinge` marker and leaves it standing open at `OPEN_ANGLE_DEG`, still fixed to its hinge.
const HATCH_SIZE := Vector3(1.0, 1.0, 0.7)
const VENT_SIZE := Vector3(0.9, 0.75, 0.86)
const L1Detail := preload("res://art/env/level1/l1_detail.gd")
const PAINT_SHADER: Shader = preload("res://art/env/level1/cistern_surface.gdshader")
## The shell's rusty sheet metal, under the painted corrugated band.
const IRON := Color(0.36, 0.33, 0.33)
## Muted rust brown, kept well away from the reserved weakpoint amber.
const OCHRE := Color(0.4, 0.31, 0.25)
const BONE := Color(0.92, 0.89, 0.81)
const WALL_T := 0.2
## How far the door stands open, in degrees, swung out toward the arena (+Z). Level 1's padlocked
## pocket stands against the west wall: past about 90 the door goes into it.
const OPEN_ANGLE_DEG := 90.0
## Dark inner lining: nothing in the pocket reads as the bare arena wall behind it.
const LINING := Color(0.045, 0.04, 0.045)
const LINING_T := 0.02
const FRAME_T := 0.12
const FRAME_W := 0.25
const HealthScene := preload("res://pickups/health_small.tscn")
const AmmoScene := preload("res://pickups/ammo_rifle_pickup.tscn")

@export var level_id: StringName = &""
@export var secret_id: StringName = &""
## `&""` (padlock), `&"grapple"`, `&"satchel"` or `&"any"`.
@export var tool: StringName = &""

## Injected by tests; the `Ledger` autoload when null.
var ledger: Node = null
var is_open: bool = false
var reported: bool = false

static var _shell_mat: ShaderMaterial

var _door: StaticBody3D
var _door_shape: CollisionShape3D
var _inside: Area3D
var _hook: Node3D
var _vent: Node3D


func _ready() -> void:
	_build()
	_inside.body_entered.connect(_on_body_entered)
	if tool == &"grapple" or tool == &"any":
		_hook = GrapplePointScene.instantiate()
		_hook.name = "DeadHook"
		_hook.position = Vector3(0.0, 2.1, 2.2)
		add_child(_hook)
		Events.grapple_started.connect(_on_grapple_started)
	if tool == &"satchel" or tool == &"any":
		_vent = _build_vent()
		_door.add_child(_vent)
		Events.explosion.connect(_on_explosion)
	set_physics_process(_hook != null)
	_refresh_hook()


func _exit_tree() -> void:
	if Events.grapple_started.is_connected(_on_grapple_started):
		Events.grapple_started.disconnect(_on_grapple_started)
	if Events.explosion.is_connected(_on_explosion):
		Events.explosion.disconnect(_on_explosion)


func _physics_process(_delta: float) -> void:
	_refresh_hook()


## Swings the door out on its left hinge and lets the player in. Safe to call twice.
func open() -> void:
	if is_open:
		return
	is_open = true
	_door_shape.set_deferred(&"disabled", true)
	if _hook != null:
		_hook.set(&"enabled", false)
	var tween: Tween = create_tween()
	tween.tween_method(_set_door_angle, 0.0, -deg_to_rad(OPEN_ANGLE_DEG), Tune.data.secret_kit_door_open_s) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	opened.emit()
	for body: Node3D in _inside.get_overlapping_bodies():
		_on_body_entered(body)


## Turns the door `angle` radians about the hinge's vertical axis (negative swings it toward +Z).
func _set_door_angle(angle: float) -> void:
	var pivot: Vector3 = _hinge_point()
	var basis := Basis(Vector3.UP, angle)
	_door.transform = Transform3D(basis, pivot - basis * pivot)


func _hinge_point() -> Vector3:
	return Vector3(-_size().x / 2.0, 0.0, WALL_T)


func _hook_owned() -> bool:
	return Skills.is_tool_available(&"grapple")


func _vent_owned() -> bool:
	return Skills.is_tool_available(&"satchel")


func _refresh_hook() -> void:
	if _hook != null and not is_open:
		_hook.set(&"enabled", _hook_owned())


func _on_grapple_started(point: Node3D) -> void:
	if point != null and point == _hook and _hook_owned():
		open()


func _on_explosion(origin: Vector3, radius: float, _force: float, source: Node) -> void:
	if source is EnemyBase:
		return # #1833: an enemy's blast (the Pouncer's bottle) damages enemies only
	if _vent == null or is_open or not _vent_owned():
		return
	if _vent.global_position.distance_to(origin) <= radius + Tune.data.secret_kit_vent_reach_m:
		if BlastSight.has_clear_line(origin, self, _vent.global_position):
			open()


func _on_body_entered(body: Node3D) -> void:
	if not is_open or reported or not (body is CharacterBody3D and body.has_method(&"launch")):
		return
	reported = true
	var book: Node = ledger if ledger != null else Ledger
	book.report_secret(level_id, secret_id, tool != &"")


func _size() -> Vector3:
	return Tune.data.secret_kit_pocket_size


func _box(parent: Node3D, size: Vector3, at: Vector3, collide := true) -> void:
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = _shell_material()
	mesh.position = at
	parent.add_child(mesh)
	if collide:
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		shape.position = at
		parent.add_child(shape)


## Painted corrugated sheet, shared by every pocket.
static func _shell_material() -> ShaderMaterial:
	if _shell_mat == null:
		_shell_mat = ShaderMaterial.new()
		_shell_mat.shader = PAINT_SHADER
		_shell_mat.set_shader_parameter("albedo_color", IRON)
		_shell_mat.set_shader_parameter("tide_strength", 0.0)
		_shell_mat.set_shader_parameter("mortar_strength", 0.0)
		L1Detail.apply_greybox(_shell_mat, "m_corrug", false)
	return _shell_mat


func _build() -> void:
	var s: Vector3 = _size()
	var shell := StaticBody3D.new()
	shell.name = "Shell"
	add_child(shell)
	# a hair above the level's own floor, which runs under it: at the same height the two flicker (#2259)
	_box(shell, Vector3(s.x, WALL_T, s.z), Vector3(0, 0.006 - WALL_T / 2.0, -s.z / 2.0))
	_box(shell, Vector3(s.x, WALL_T, s.z), Vector3(0, s.y + WALL_T / 2.0, -s.z / 2.0))
	for side: float in [-1.0, 1.0]:
		_box(shell, Vector3(WALL_T, s.y, s.z), Vector3(side * (s.x + WALL_T) / 2.0, s.y / 2.0, -s.z / 2.0))
	_box(shell, Vector3(s.x, s.y, WALL_T), Vector3(0, s.y / 2.0, -s.z - WALL_T / 2.0))
	_door = StaticBody3D.new()
	_door.name = "Door"
	add_child(_door)
	var door_size := Vector3(s.x, s.y, WALL_T)
	_door.add_child(_fit_model(HatchScene, HATCH_SIZE, door_size, Vector3(0, s.y / 2.0, WALL_T / 2.0), "Hatch"))
	var hinge := Marker3D.new()
	hinge.name = "Hinge"
	hinge.position = Vector3(-s.x / 2.0, s.y / 2.0, WALL_T)
	_door.add_child(hinge)
	_door_shape = CollisionShape3D.new()
	var ds := BoxShape3D.new()
	ds.size = door_size
	_door_shape.shape = ds
	_door_shape.position = Vector3(0, s.y / 2.0, WALL_T / 2.0)
	_door.add_child(_door_shape)
	_build_lining(s)
	_build_frame(s)
	# deferred: a level that stocks its own pocket does so in its `_ready`, after ours
	_build_supplies.call_deferred(s)
	_inside = Area3D.new()
	_inside.name = "Inside"
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(s.x - 0.2, s.y - 0.2, s.z - 0.4)
	shape.shape = bs
	_inside.position = Vector3(0, s.y / 2.0, -s.z / 2.0)
	_inside.add_child(shape)
	add_child(_inside)
	var light := OmniLight3D.new()
	light.position = Vector3(0, s.y - 0.4, -s.z / 2.0)
	light.omni_range = s.z + 1.5
	light.light_energy = 0.6
	add_child(light)


## The sealed vent plate: the SAM 3D vent cover, squashed flat into the door.
func _build_vent() -> Node3D:
	var plate := Node3D.new()
	plate.name = "VentPlate"
	plate.position = Vector3(0, 1.3, WALL_T + 0.06)
	plate.add_child(_fit_model(SealedVentScene, VENT_SIZE, Vector3(1.1, 0.8, 0.12), Vector3.ZERO, "Model"))
	return plate


## `scene` stretched so its `model_size` box fills `fit`: the box's centre goes on `centre`, the
## model's base-centre pivot ends at the bottom and its back face at the back. Collision off.
func _fit_model(scene: PackedScene, model_size: Vector3, fit: Vector3, centre: Vector3, node_name: String) -> Node3D:
	var model: Node3D = scene.instantiate()
	model.name = node_name
	var k: Vector3 = fit / model_size
	model.scale = k
	model.position = centre + Vector3(0.0, -fit.y / 2.0, 0.0)
	if model is CollisionObject3D:
		(model as CollisionObject3D).collision_layer = 0
		(model as CollisionObject3D).collision_mask = 0
	return model


## Thin dark panels just inside the shell (no collision): back, both sides, ceiling, floor.
func _build_lining(s: Vector3) -> void:
	var lining := Node3D.new()
	lining.name = "Lining"
	add_child(lining)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = LINING
	mat.roughness = 1.0
	var panels: Array = [
		[Vector3(s.x, s.y, LINING_T), Vector3(0, s.y / 2.0, -s.z + LINING_T / 2.0)],
		[Vector3(LINING_T, s.y, s.z), Vector3(-s.x / 2.0 + LINING_T / 2.0, s.y / 2.0, -s.z / 2.0)],
		[Vector3(LINING_T, s.y, s.z), Vector3(s.x / 2.0 - LINING_T / 2.0, s.y / 2.0, -s.z / 2.0)],
		[Vector3(s.x, LINING_T, s.z), Vector3(0, s.y - LINING_T / 2.0, -s.z / 2.0)],
		[Vector3(s.x, LINING_T, s.z), Vector3(0, 0.006 + LINING_T / 2.0, -s.z / 2.0)],
	]
	for p: Array in panels:
		var mesh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[0]
		mesh.mesh = bm
		mesh.material_override = mat
		mesh.position = p[1]
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lining.add_child(mesh)


## A frame that stands proud of the wall around the opening, so the alcove reads as a recess.
func _build_frame(s: Vector3) -> void:
	var frame := Node3D.new()
	frame.name = "Frame"
	add_child(frame)
	for side: float in [-1.0, 1.0]:
		_box(frame, Vector3(FRAME_W, s.y + FRAME_W, FRAME_T),
				Vector3(side * (s.x + FRAME_W) / 2.0, (s.y + FRAME_W) / 2.0, FRAME_T / 2.0), false)
	_box(frame, Vector3(s.x, FRAME_W, FRAME_T), Vector3(0, s.y + FRAME_W / 2.0, FRAME_T / 2.0), false)


## One health and one rifle-ammo pickup on the floor just inside the opening: every pocket holds
## something. Near the entrance, so they never sit on the loot a level places at the back. A kind the
## level already put in the pocket (Level 1's padlocked one) is not added a second time.
func _build_supplies(s: Vector3) -> void:
	var z: float = -0.7
	var x: float = minf(0.4, s.x / 2.0 - 0.15)
	var has_health: bool = false
	var has_ammo: bool = false
	for node: Node in get_parent().get_children():
		if node is Pickup and _holds((node as Node3D).global_position, s):
			has_health = has_health or node is HealthPickup
			has_ammo = has_ammo or node is AmmoPickup
	if not has_health:
		_add_supply(HealthScene, "SupplyHealth", Vector3(-x, 0.0, z))
	if not has_ammo:
		_add_supply(AmmoScene, "SupplyAmmo", Vector3(x, 0.0, z))


## Whether the world point lies inside the alcove.
func _holds(point: Vector3, s: Vector3) -> bool:
	var local: Vector3 = to_local(point)
	return absf(local.x) <= s.x / 2.0 and local.z <= 0.0 and local.z >= -s.z \
			and local.y >= -0.5 and local.y <= s.y


func _add_supply(scene: PackedScene, node_name: String, at: Vector3) -> void:
	var pick: Node3D = scene.instantiate()
	pick.name = node_name
	pick.position = at
	add_child(pick)
