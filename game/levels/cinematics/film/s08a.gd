extends Node3D
## Opening film s08a (#2201), 4 s: the turn. Amber climbs the veins, stops dead for half a second, and turns red;
## the hand clenches. The first red in the film; everything else in the frame stays nearly black.

const Kit := preload("res://levels/cinematics/film/s04_kit.gd")
const VEINS := preload("res://levels/cinematics/film/s08a_vein.gdshader")
const LENGTH_S := 4.0
const CLIMB_FROM_S := 0.35
const STOP_S := 2.1
const RED_S := 2.6
const CLENCH_S := 2.85
## How far the amber gets from the needle, in metres along the arm.
const REACH_M := 0.30
## The needle, along the arm (the elbow is at -0.30, the knuckles at 0.09).
const NEEDLE_X := -0.11

@export var t: float = 0.0:
	set(value):
		t = value
		_apply()

var _open: Node3D
var _fist: Node3D
var _veins: ShaderMaterial
var _dose: Node3D
var _bleed: OmniLight3D

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	Kit.dark(self)
	Kit.box(self, Vector3(5.0, 0.06, 4.0), Kit.comic(Color("17191a"), 0.0), Vector3(-0.1, -0.032, 0.0))
	_veins = ShaderMaterial.new()
	_veins.shader = VEINS
	_veins.set_shader_parameter("needle_x", NEEDLE_X)
	_open = _arm("arm_limp")
	_fist = _arm("arm_grip")
	_build_syringe()
	# One hard edge of light along the arm.
	Kit.spot(self, Vector3(-0.35, 0.45, -0.55), Vector3(-0.05, 0.02, 0.0), Color("9db7bd"), 0.8, 17.0)
	Kit.spot(self, Vector3(0.55, 0.50, 0.15), Vector3(0.0, 0.02, 0.0), Color("e8d2b0"), 0.4, 15.0)
	# The tray the arm lies beside, only just out of the dark.
	Kit.fill(self, Vector3(-50.0, 150.0, 0.0), Color("6f97a6"), 0.28)
	Kit.prop(self, "tray", Vector3(0.12, 0.0, -0.30), 12.0)
	Kit.prop(self, "dropper", Vector3(0.10, 0.012, -0.29), 30.0)
	Kit.prop(self, "clipboard", Vector3(0.30, 0.0, 0.20), 24.0)
	_bleed = OmniLight3D.new()
	_bleed.position = Vector3(-0.08, 0.14, 0.02)
	_bleed.omni_range = 0.32
	_bleed.omni_attenuation = 0.2
	add_child(_bleed)
	Kit.shot_animation($AnimationPlayer, LENGTH_S)
	_apply()


func _build_syringe() -> void:
	var syringe := Node3D.new()
	add_child(syringe)
	var aim := Vector3(0.45, -0.70, 0.55).normalized()
	syringe.position = Vector3(NEEDLE_X, 0.066, -0.004) - aim * 0.104
	syringe.quaternion = Quaternion(Vector3.RIGHT, aim)
	var piece := Kit.prop(syringe, "syringe", Vector3(0.0, -0.011, 0.0))
	_dose = Node3D.new()
	_dose.position = Vector3(0.040, 0.011, 0.0)
	piece.add_child(_dose)
	Kit.rod(_dose, Vector3(-0.078, 0.0, 0.0), Vector3.ZERO, 0.0088, Kit.glow(Color("ffb21f"), 0.9))


func _arm(piece: String) -> Node3D:
	var arm := Kit.prop(self, piece, Vector3.ZERO)
	Kit.repaint(arm, {"lab_vein": _veins})
	# The sleeve runs on out of frame: no cut end.
	Kit.rod(arm, Vector3(-0.32, 0.047, 0.0), Vector3(-1.1, 0.047, 0.0), 0.055, Kit.comic(Color("2a2b2c"), 0.0))
	Kit.strap(arm, Vector3(-0.23, 0.04, 0.0), 0.050, 0.047, 0.040)
	return arm


func _apply() -> void:
	if _bleed == null:
		return
	var climb: float = clampf((t - CLIMB_FROM_S) / (STOP_S - CLIMB_FROM_S), 0.0, 1.0)
	var red: float = clampf((t - RED_S) / 0.4, 0.0, 1.0)
	var beat: float = 0.0
	for at: float in [RED_S + 0.25, RED_S + 0.95]:
		beat = maxf(beat, exp(-pow((t - at) * 9.0, 2.0)))
	_veins.set_shader_parameter("front", climb * REACH_M)
	_veins.set_shader_parameter("red_front", red * (REACH_M + 0.04))
	_veins.set_shader_parameter("beat", beat)
	_dose.scale.x = lerpf(1.0, 0.04, climb)
	_bleed.light_color = Color("ff9a1a").lerp(Color("ff1a26"), red)
	_bleed.light_energy = climb * 0.14 + red * (0.02 + beat * 0.22)
	_open.visible = t < CLENCH_S
	_fist.visible = t >= CLENCH_S
	# Creeps in; dead still while the amber stops; a jolt on the clench.
	var near: float = smoothstep(0.0, STOP_S, t) * 0.7 + smoothstep(RED_S, LENGTH_S, t) * 0.3
	var jolt: float = exp(-(t - CLENCH_S) * 9.0) if t >= CLENCH_S else 0.0
	var look := Vector3(-0.055, 0.035, 0.0)
	var from: Vector3 = look + Vector3(0.07, 0.36, 0.30) * lerpf(1.22, 0.92, near)
	_camera.look_at_from_position(from + Vector3(0.0, sin(t * 70.0) * 0.006 * jolt, 0.0), look)
