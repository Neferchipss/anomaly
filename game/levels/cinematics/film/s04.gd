extends Node3D
## Opening film s04 (#2201), 5 s: the lab. One hard lamp, the row of beds running into the dark, a strapped hand
## gripping a rail, and the scientist only as a shadow on the far wall. The camera slides slowly.

const Kit := preload("res://levels/cinematics/film/s04_kit.gd")
const LENGTH_S := 5.0
const SHADOW_LAYER := 2

@export var t: float = 0.0:
	set(value):
		t = value
		_apply()

var _man: Node3D
var _arm: Node3D

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	Kit.dark(self)
	Kit.prop(self, "room", Vector3.ZERO)
	for i: int in 3:
		Kit.prop(self, "bed", Vector3(1.0 - 1.25 * i, 0.0, -0.25), -90.0)
	var steel := Kit.comic(Kit.STEEL, 0.7)
	# The guard rail of the near bed, on posts down to its frame.
	Kit.rod(self, Vector3(1.40, 0.86, -0.85), Vector3(1.40, 0.86, 0.68), 0.017, steel)
	for z: float in [-0.8, -0.1, 0.62]:
		Kit.rod(self, Vector3(1.40, 0.86, z), Vector3(1.36, 0.60, z), 0.012, steel)
	# The arm, elbow down on the mattress, fist round the rail.
	_arm = Node3D.new()
	_arm.position = Vector3(1.40, 0.86, 0.30)
	add_child(_arm)
	var hand := Node3D.new()
	hand.rotation_degrees.z = 21.0
	_arm.add_child(hand)
	var grip := Kit.prop(hand, "arm_grip", Vector3(-0.097, -0.021, 0.0))
	Kit.strap(grip, Vector3(-0.11, 0.04, 0.0), 0.047, 0.036)
	Kit.hide_tag(grip)
	# The gown sleeve runs on into the mattress.
	Kit.rod(grip, Vector3(-0.31, 0.047, 0.0), Vector3(-0.56, 0.02, 0.0), 0.056, Kit.comic(Color("8f8a7e"), 0.0))
	# The wall the shadow falls on.
	var plate := Kit.comic(Color("77715f"), 0.0)
	for i: int in 6:
		for j: int in 3:
			Kit.box(self, Vector3(0.06, 0.985, 0.985), plate, Vector3(-2.70, 0.5 + j, -2.0 + i))
			for k: float in [-0.43, 0.43]:
				Kit.box(self, Vector3(0.02, 0.035, 0.035), steel, Vector3(-2.66, 0.93 + j, -2.0 + i + k))
	_man = Kit.prop(self, "man_stand", Vector3(-2.10, 0.0, -0.75), 25.0)
	for node: Node in Kit.meshes(_man):
		var mi := node as MeshInstance3D
		mi.layers = SHADOW_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var throw := Kit.spot(self, Vector3(-0.55, 1.20, -0.55), Vector3(-2.7, 1.25, -0.9), Color("e8dcc0"), 1.0, 46.0)
	throw.shadow_caster_mask = SHADOW_LAYER
	# The one hard lamp, over the hand.
	var lamp := Vector3(0.62, 1.46, -0.59)
	Kit.lamp_head(self, lamp, Vector3(1.30, 0.75, 0.22))
	Kit.glare(self, lamp + Vector3(0.07, -0.06, 0.07), 0.55, Color(1.0, 0.94, 0.8))
	var key := Kit.spot(self, Vector3(1.62, 1.95, 0.25), Vector3(1.30, 0.75, 0.22), Color("fff0d8"), 1.7, 30.0)
	key.light_cull_mask = 1
	Kit.spot(self, Vector3(1.3, 2.4, -1.6), Vector3(-0.6, 0.7, -0.2), Color("8fb4bc"), 0.75, 34.0)
	Kit.fill(self, Vector3(-38.0, 60.0, 0.0), Color("6f97a6"), 0.3)
	# What he works with: a trolley by the beds, a tank of the stuff, his notes.
	Kit.prop(self, "drum_table", Vector3(-0.25, 0.0, -1.75))
	Kit.prop(self, "tank", Vector3(0.75, 0.0, -2.1))
	Kit.shot_animation($AnimationPlayer, LENGTH_S)
	_apply()


func _apply() -> void:
	if _man == null:
		return
	var f: float = clampf(t / LENGTH_S, 0.0, 1.0)
	_camera.look_at_from_position(Vector3(2.08, 1.26, 0.90).lerp(Vector3(2.04, 1.23, 0.66), f),
			Vector3(0.2, 0.91, -0.24).lerp(Vector3(0.2, 0.91, -0.42), f))
	_man.position.z = lerpf(-1.0, -0.6, f)
	# The fingers tighten once.
	_arm.rotation.x = sin(clampf((t - 2.6) / 0.5, 0.0, 1.0) * PI) * 0.07
