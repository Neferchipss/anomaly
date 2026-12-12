class_name L3Dump
extends Node3D
## The Dump (#1126, D-006 proposal C section 3): a junk shed off the Shanty Overpass where everything
## breaks and a 60 s clock runs. Smash all of it in time and the Contraband `l3_dump` appears.
## Self-contained (D-006 cuts it first): delete the `Dump` node from `level_3.tscn` and it is gone.
##
## The street only ever holds the shed's shell. The room (props, lamps, clocks) is built the first time the
## player comes to the door and is hidden again when they leave. Local space: the door is in the -X face,
## the shed runs from z 0 to z -`LENGTH`.

enum State { IDLE, RUNNING, WON, FAILED }

const BREAKABLE := preload("res://systems/breakable/breakable.tscn")
const CONTRABAND := preload("res://levels/level3/l3_contraband.gd")

const TIME_LIMIT_S := 60.0
const WIDTH := 7.0
const LENGTH := 16.0
const HEIGHT := 4.2
const WALL := 0.3
const DOOR_Z := -3.0
const DOOR_WIDTH := 2.4
const DOOR_HEIGHT := 2.8
const DOOR_SPEED_MPS := 9.0
## How far in front of the door it opens and the room is built.
const DOORSTEP_M := 4.0
const CONTRABAND_SPOT := Vector3(3.2, 0.0, -4.6)

const RUST := Color(0.30, 0.21, 0.16)
const RIB := Color(0.20, 0.15, 0.13)
const DOOR_METAL := Color(0.40, 0.33, 0.26)
const BONE := Color(0.92, 0.89, 0.81)
const INK := Color(0.08, 0.07, 0.08)
const LAMP_WARM := Color(1.0, 0.956, 0.878)

## Everything that breaks: [kind, local position]. Only kinds that drop no supply, so no ammo farm.
const PROPS: Array = [
	["junk", Vector3(0.95, 0.0, -6.0)], ["junk", Vector3(0.95, 0.0, -7.4)], ["junk", Vector3(0.95, 0.0, -10.0)],
	["junk", Vector3(0.95, 0.0, -14.6)], ["junk", Vector3(6.0, 0.0, -1.2)], ["junk", Vector3(6.0, 0.0, -5.2)],
	["junk", Vector3(6.0, 0.0, -7.2)], ["junk", Vector3(6.0, 0.0, -10.0)], ["junk", Vector3(6.0, 0.0, -13.8)],
	["junk", Vector3(4.6, 0.0, -9.5)], ["junk", Vector3(1.6, 0.0, -12.9)], ["junk", Vector3(3.0, 0.0, -15.0)],
	["junk", Vector3(6.0, 0.0, -15.1)], ["junk", Vector3(4.4, 0.0, -13.4)],
	["drum", Vector3(0.65, 0.0, -1.0)], ["drum", Vector3(6.35, 0.0, -2.8)], ["drum", Vector3(0.65, 0.0, -8.8)],
	["drum", Vector3(6.35, 0.0, -9.1)], ["drum", Vector3(6.3, 1.38, -11.2)], ["drum", Vector3(6.3, 1.38, -12.6)],
	["drum", Vector3(0.65, 0.0, -11.4)], ["drum", Vector3(0.65, 0.0, -13.4)], ["drum", Vector3(4.4, 0.0, -15.3)],
	["drum", Vector3(2.0, 0.0, -15.3)], ["drum", Vector3(3.9, 0.0, -8.95)],
	["lamp", Vector3(2.0, 4.0, -2.2)], ["lamp", Vector3(4.8, 4.0, -6.0)], ["lamp", Vector3(1.8, 4.0, -9.8)],
	["lamp", Vector3(4.8, 4.0, -11.0)], ["lamp", Vector3(3.4, 4.0, -14.2)],
]

var state: State = State.IDLE
var time_left: float = TIME_LIMIT_S
## The pickup, once a clean sweep has made it appear.
var contraband: L3Contraband = null

var _room: Node3D = null
var _props: Node3D = null
var _standing: int = 0
var _clocks: Array[Label3D] = []
var _door: Node3D = null
var _door_open: bool = false


func _ready() -> void:
	_build_shell()
	_add_zone("Doorstep", Vector3(-DOORSTEP_M, 0.0, -LENGTH), Vector3(WIDTH, HEIGHT, 0.0),
			_on_doorstep.bind(true), _on_doorstep.bind(false))
	_add_zone("Inside", Vector3(WALL + 0.5, 0.0, -LENGTH + WALL + 0.5), Vector3(WIDTH - WALL - 0.5, HEIGHT, -WALL - 0.5),
			_on_entered, Callable())


func _physics_process(delta: float) -> void:
	step(delta)
	var target_y: float = DOOR_HEIGHT if _door_open else 0.0
	_door.position.y = move_toward(_door.position.y, target_y, DOOR_SPEED_MPS * delta)


## Runs the clock; tests call it to skip time.
func step(delta: float) -> void:
	if state != State.RUNNING:
		return
	time_left = maxf(0.0, time_left - delta)
	if time_left <= 0.0:
		state = State.FAILED
	_show_time()


func is_room_visible() -> bool:
	return _room != null and _room.visible


func is_door_open() -> bool:
	return _door_open


func clock_text() -> String:
	return str(ceili(time_left))


func _on_doorstep(near: bool) -> void:
	_door_open = near
	if near and _room == null:
		_build_room()
	if _room != null:
		_room.visible = near


func _on_entered() -> void:
	_on_doorstep(true)
	if state == State.FAILED:
		_fill_props()
		time_left = TIME_LIMIT_S
		state = State.IDLE
	_start()


func _start() -> void:
	if state == State.IDLE:
		state = State.RUNNING
		_show_time()


func _on_prop_broken(_prop: Breakable) -> void:
	_standing -= 1
	_start()
	if _standing == 0 and state == State.RUNNING:
		state = State.WON
		_reveal_contraband.call_deferred()


func _reveal_contraband() -> void:
	contraband = CONTRABAND.new()
	contraband.name = "Contraband"
	contraband.contraband_id = &"l3_dump"
	contraband.position = CONTRABAND_SPOT
	_room.add_child(contraband)


func _show_time() -> void:
	for clock: Label3D in _clocks:
		clock.text = clock_text()


## A box volume between two local corners that calls back when the player walks in or out. Deferred: the
## callbacks add and remove physics bodies, which is not allowed inside the physics flush.
func _add_zone(zone_name: String, from: Vector3, to: Vector3, entered: Callable, exited: Callable) -> void:
	var zone := Area3D.new()
	zone.name = zone_name
	zone.collision_layer = 0
	zone.collision_mask = 0xFFFFFFFF
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (to - from).abs()
	shape.shape = box
	zone.add_child(shape)
	zone.position = (from + to) * 0.5
	zone.body_entered.connect(func(body: Node3D) -> void:
		if _is_player(body):
			entered.call_deferred())
	if exited.is_valid():
		zone.body_exited.connect(func(body: Node3D) -> void:
			if _is_player(body) and is_inside_tree():
				exited.call_deferred())
	add_child(zone)


## The player scene is in no group: tell them apart the way the Contraband pickup does.
func _is_player(body: Node3D) -> bool:
	return body is CharacterBody3D and body.has_method(&"launch")


# --- the room (only once the player is at the door) -------------------------

func _build_room() -> void:
	_room = Node3D.new()
	_room.name = "Room"
	add_child(_room)
	# two screens make a zigzag, so part of the junk is only reachable by moving; a shelf holds two drums
	_box(_room, Vector3(5.1, 1.1, -8.5), Vector3(3.2, 2.2, 0.2), RIB)
	_box(_room, Vector3(1.75, 1.1, -12.0), Vector3(2.9, 2.2, 0.2), RIB)
	_box(_room, Vector3(6.3, 1.3, -11.9), Vector3(0.8, 0.16, 2.4), DOOR_METAL)
	for z: float in [-4.0, -12.5]:
		var light := OmniLight3D.new()
		light.position = Vector3(WIDTH * 0.5, HEIGHT - 0.9, z)
		light.light_color = LAMP_WARM
		light.light_energy = 1.4
		light.omni_range = 9.0
		_room.add_child(light)
	# one counter facing the door, one at the far end for when your back is to it
	_add_clock(Vector3(WIDTH - WALL - 0.03, 3.0, DOOR_Z), -90.0)
	_add_clock(Vector3(WIDTH * 0.5, 3.0, -LENGTH + WALL + 0.03), 0.0)
	_fill_props()
	_show_time()


func _fill_props() -> void:
	if _props != null:
		_room.remove_child(_props)
		_props.queue_free()
	_props = Node3D.new()
	_props.name = "Props"
	_room.add_child(_props)
	for i: int in PROPS.size():
		var prop := BREAKABLE.instantiate() as Breakable
		prop.name = "Dump%02d_%s" % [i + 1, PROPS[i][0]]
		prop.kind = PROPS[i][0]
		prop.marked = false
		prop.position = PROPS[i][1]
		prop.broken.connect(_on_prop_broken)
		_props.add_child(prop)
	_standing = PROPS.size()


func _add_clock(at: Vector3, yaw_deg: float) -> void:
	var clock := Label3D.new()
	clock.name = "Clock%d" % _clocks.size()
	clock.position = at
	clock.rotation_degrees.y = yaw_deg
	clock.font_size = 220
	clock.pixel_size = 0.005
	clock.modulate = BONE
	clock.outline_size = 40
	clock.outline_modulate = INK
	_room.add_child(clock)
	_clocks.append(clock)


# --- the shell (all the street ever sees) -----------------------------------

func _build_shell() -> void:
	var shell := Node3D.new()
	shell.name = "Shell"
	add_child(shell)
	var mid_z: float = -LENGTH * 0.5
	var door_near: float = DOOR_Z + DOOR_WIDTH * 0.5
	var door_far: float = DOOR_Z - DOOR_WIDTH * 0.5
	_box(shell, Vector3(WIDTH - WALL * 0.5, HEIGHT * 0.5, mid_z), Vector3(WALL, HEIGHT, LENGTH), RUST)
	_box(shell, Vector3(WIDTH * 0.5, HEIGHT * 0.5, -WALL * 0.5), Vector3(WIDTH, HEIGHT, WALL), RUST)
	_box(shell, Vector3(WIDTH * 0.5, HEIGHT * 0.5, -LENGTH + WALL * 0.5), Vector3(WIDTH, HEIGHT, WALL), RUST)
	_box(shell, Vector3(WALL * 0.5, HEIGHT * 0.5, door_near * 0.5), Vector3(WALL, HEIGHT, -door_near), RUST)
	_box(shell, Vector3(WALL * 0.5, HEIGHT * 0.5, (door_far - LENGTH) * 0.5), Vector3(WALL, HEIGHT, door_far + LENGTH), RUST)
	_box(shell, Vector3(WALL * 0.5, (DOOR_HEIGHT + HEIGHT) * 0.5, DOOR_Z), Vector3(WALL, HEIGHT - DOOR_HEIGHT, DOOR_WIDTH), RUST)
	_box(shell, Vector3(WIDTH * 0.5, HEIGHT + 0.1, mid_z), Vector3(WIDTH + 0.4, 0.2, LENGTH + 0.4), RIB)
	# bone frame and a bare bulb: the one thing on the street side that says "there is a way in"
	for z: float in [door_near + 0.1, door_far - 0.1]:
		_box(shell, Vector3(-0.05, DOOR_HEIGHT * 0.5, z), Vector3(0.12, DOOR_HEIGHT, 0.2), BONE, false)
	_box(shell, Vector3(-0.05, DOOR_HEIGHT + 0.1, DOOR_Z), Vector3(0.12, 0.2, DOOR_WIDTH + 0.4), BONE, false)
	var bulb := _box(shell, Vector3(-0.2, DOOR_HEIGHT + 0.5, DOOR_Z), Vector3(0.18, 0.24, 0.18), LAMP_WARM, false)
	var glow := bulb.get_child(0) as MeshInstance3D
	(glow.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add_ribs(shell)
	_door = _box(shell, Vector3(WALL * 0.5, 0.0, DOOR_Z), Vector3(0.16, DOOR_HEIGHT, DOOR_WIDTH), DOOR_METAL)
	# the slab hangs from its body's origin so the open/closed height is just the body's y
	for child: Node3D in _door.get_children():
		child.position.y = DOOR_HEIGHT * 0.5


## Corrugated sheet: thin upright ribs down the street face, one draw for all of them.
func _add_ribs(parent: Node3D) -> void:
	var spots: Array[float] = []
	var z: float = -0.4
	while z > -LENGTH + 0.2:
		if absf(z - DOOR_Z) > DOOR_WIDTH * 0.5 + 0.35:
			spots.append(z)
		z -= 0.8
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.1, HEIGHT, 0.24)
	mesh.material = _material(RIB)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = spots.size()
	for i: int in spots.size():
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(-0.04, HEIGHT * 0.5, spots[i])))
	var ribs := MultiMeshInstance3D.new()
	ribs.name = "Ribs"
	ribs.multimesh = multi
	ribs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ribs)


## A flat-coloured box, solid unless told otherwise. Returns its body (mesh is child 0).
func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color, solid: bool = true) -> Node3D:
	var body: Node3D = StaticBody3D.new() if solid else Node3D.new()
	body.position = at
	var mesh := BoxMesh.new()
	mesh.size = size
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = _material(color)
	if not solid:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(view)
	if solid:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
	parent.add_child(body)
	return body


func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	return mat
