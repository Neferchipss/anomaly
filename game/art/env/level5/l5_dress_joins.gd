extends "res://art/env/level5/l5_dress_base.gd"
## Dresses the joins of the assembled Level 5 (#2158): the patch walls that close the pieces were flat grey,
## and the wall that holds the boss-hall door was an 89 m blank with a 2.4 m hole in it. Visual only.
## A child of `level_5.tscn`: its `_ready` runs before the level bakes its CSG, so the materials carry over.

## Front face of the catwalk's end wall (world), the floor there, and the door's size.
const END_Z := -530.8
const DECK_Y := -8.0
const DOOR_X := -15.0
const DOOR_W := 2.4
const DOOR_H := 2.8
const DOOR_WHITE := Color(1.0, 0.93, 0.82)


## Unlike the walk dressers this one must not retexture its whole scene root (the level).
func _ready() -> void:
	scene_root = get_parent() as Node3D
	_dress()


func _dress() -> void:
	for path: String in ["IntakeWalls", "CatwalkPatch"]:
		var holder: Node = scene_root.get_node_or_null(path)
		if holder == null:
			continue
		for n: Node in holder.find_children("*", "CSGBox3D", true, false):
			var box := n as CSGBox3D
			if box.operation == CSGShape3D.OPERATION_SUBTRACTION:
				continue
			box.material = Mats.floor_plate() if n.name == &"IntakeStep" else Mats.wall_dark()
	_dress_end_wall()
	_dress_door()


## Ribs, pipes and a sill band across the end wall, leaving the door's surround clear.
func _dress_end_wall() -> void:
	var z: float = END_Z + 0.3
	for i: int in range(-4, 7):
		var x: float = -16.0 * 0.0 + float(i) * 8.0 + 1.0
		if x < -43.0 or x > 43.0 or absf(x - DOOR_X) < 5.0:
			continue
		_box(self, Vector3(x, 6.0, z), Vector3(1.4, 52.0, 0.6), Mats.rib())
		for k: int in range(5):
			_box(self, Vector3(x, -10.0 + k * 9.0, z + 0.15), Vector3(2.4, 0.5, 0.6), Mats.rib_dark())
	for y: float in [-2.6, 3.4, 12.0]:
		_cyl(self, Vector3(0.0, y, z + 0.5), 0.45, 88.0, Mats.rusty_pipe(), Vector3(0.0, 0.0, PI * 0.5))
	# heavy jambs and a lintel, so the doorway reads as a gate from far down the deck
	for sx: float in [-1.0, 1.0]:
		_box(self, Vector3(DOOR_X + sx * 2.6, DECK_Y + 3.4, z + 0.3), Vector3(1.6, 6.8, 1.2), Mats.rib())
	_box(self, Vector3(DOOR_X, DECK_Y + 6.2, z + 0.3), Vector3(7.4, 1.4, 1.4), Mats.rib_dark())


## A warm-white frame and lamp: the way on, seen from the whole top deck.
func _dress_door() -> void:
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = DOOR_WHITE
	for sx: float in [-1.0, 1.0]:
		_box(self, Vector3(DOOR_X + sx * (DOOR_W * 0.5 + 0.18), DECK_Y + DOOR_H * 0.5, END_Z + 0.95), Vector3(0.2, DOOR_H, 0.1), lit)
	_box(self, Vector3(DOOR_X, DECK_Y + DOOR_H + 0.35, END_Z + 0.95), Vector3(DOOR_W + 0.56, 0.3, 0.1), lit)
	var lamp := OmniLight3D.new()
	lamp.name = "DoorLamp"
	lamp.light_color = DOOR_WHITE
	lamp.light_energy = 2.0
	lamp.omni_range = 9.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 40.0
	lamp.distance_fade_length = 10.0
	lamp.position = Vector3(DOOR_X, DECK_Y + 4.6, END_Z + 2.6)
	add_child(lamp)
