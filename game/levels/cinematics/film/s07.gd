extends Node3D
## Opening film s07 (#2201), 3.5 s: Nine's eyes. The lamp glares, the head drops to the strapped arm, and the
## scientist's gloved hand brings the needle in.

const Kit := preload("res://levels/cinematics/film/s04_kit.gd")
const LENGTH_S := 3.5
## Where the needle goes in: the top of the forearm.
const MARK := Vector3(-0.265, 0.810, 0.238)
const LAMP := Vector3(0.22, 1.30, 0.08)

@export var t: float = 0.0:
	set(value):
		t = value
		_apply()

var _holder: Node3D
var _glare: MeshInstance3D

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	Kit.dark(self)
	Kit.prop(self, "room", Vector3(-0.3, 0.0, 0.0))
	var bed := Kit.prop(self, "bed_covered", Vector3.ZERO)
	Kit.repaint(bed, {"lab_sheet": Kit.comic(Color("77746c"), 0.0), "lab_strap": Kit.comic(Color("3f3022"), 0.0)})
	var arm := Kit.prop(self, "arm_limp", Vector3(-0.17, 0.735, 0.23), 8.0)
	Kit.strap(arm, Vector3(-0.17, 0.03, 0.0), 0.052, 0.050, 0.045)
	Kit.strap(arm, Vector3(-0.015, 0.02, 0.0), 0.036, 0.046, 0.034)
	Kit.hide_tag(arm)
	Kit.lamp_head(self, LAMP, MARK)
	_glare = Kit.glare(self, LAMP + Vector3(-0.09, -0.05, 0.0), 0.8, Color(1.0, 0.94, 0.8))
	Kit.spot(self, LAMP + Vector3(-0.10, -0.06, 0.05), MARK, Color("fff0d8"), 1.35, 40.0)
	Kit.spot(self, Vector3(0.9, 1.5, -0.9), Vector3(0.1, 0.75, 0.0), Color("8fb4bc"), 0.7, 34.0)
	Kit.fill(self, Vector3(-42.0, -70.0, 0.0), Color("6f97a6"), 0.3)
	# The next beds along, and the trolley at the foot of this one.
	for i: int in 2:
		Kit.prop(self, "bed_covered", Vector3(0.1, 0.0, 1.5 + 1.35 * i))
		Kit.prop(self, "bed_covered", Vector3(0.1, 0.0, -1.4 - 1.35 * i))
	Kit.prop(self, "tank", Vector3(1.75, 0.0, 0.75), -90.0)
	_build_hand()
	Kit.shot_animation($AnimationPlayer, LENGTH_S)
	_apply()


## The scientist's hand, gloved, holding the syringe. The holder's -Z is the way the needle points.
func _build_hand() -> void:
	_holder = Node3D.new()
	add_child(_holder)
	var syringe := Kit.prop(_holder, "syringe", Vector3(0.0, -0.011, -0.03), 90.0)
	Kit.rod(syringe, Vector3(-0.038, 0.011, 0.0), Vector3(0.030, 0.011, 0.0), 0.0085, Kit.glow(Color("ffb21f"), 1.0))
	var hand := Kit.prop(_holder, "arm_grip", Vector3(-0.097, -0.022, 0.0))
	var coat := Kit.comic(Color("2b2830"), 0.1)
	Kit.repaint(hand, {"lab_skin": Kit.comic(Color("4c5a55"), 0.55), "lab_vein": coat, "lab_sheet": coat})
	Kit.rod(hand, Vector3(-0.30, 0.047, 0.0), Vector3(-2.2, 0.20, 0.0), 0.058, coat)


func _apply() -> void:
	if _holder == null:
		return
	# Head on the pillow: breathing, then the eyes drop from the lamp to the arm.
	var down: float = smoothstep(0.55, 1.55, t)
	var breath := Vector3(sin(t * 2.3) * 0.004, sin(t * 4.1) * 0.006, 0.0)
	var eye: Vector3 = Vector3(-0.66, 1.12, 0.02).lerp(Vector3(-0.62, 1.09, 0.08), down)
	_camera.look_at_from_position(eye + breath, Vector3(0.22, 1.24, 0.10).lerp(Vector3(-0.17, 0.80, 0.22), down))
	_camera.fov = lerpf(58.0, 46.0, smoothstep(1.0, LENGTH_S, t))
	_camera.rotate_object_local(Vector3.BACK, lerpf(-0.11, 0.03, down) + sin(t * 1.7) * 0.012)
	(_glare.material_override as StandardMaterial3D).albedo_color.a = lerpf(1.0, 0.45, down) + sin(t * 9.0) * 0.04
	# The needle comes in from the right and stops on the skin, then goes in.
	var come: float = smoothstep(1.1, 2.75, t)
	var push: float = smoothstep(3.0, 3.35, t)
	var aim := Vector3(-0.20, -0.62, -0.76).normalized()
	var tip: Vector3 = MARK + Vector3(0.25, 0.50, 1.50) * (1.0 - come) - aim * 0.012 * (1.0 - push) + aim * 0.008 * push
	_holder.position = tip - aim * 0.142
	_holder.basis = Basis.looking_at(aim, Vector3.UP).rotated(aim, deg_to_rad(-200.0))
