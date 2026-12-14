extends "res://levels/cinematics/film/pack_set.gd"
## s01 (4.5 s): the lens lies on the sand behind your own black arm; far off, five Jackals cross the dusk sky,
## tanks glowing. The camera is still.

const ARM := preload("res://art/cinematic/lab/lab_arm_limp.tscn")
## [x at the start, z, stride offset in seconds].
const PACK: Array = [[0.4, -17.0, 0.0], [-1.5, -18.2, 0.23], [-3.2, -16.4, 0.41], [-5.3, -17.6, 0.11],
		[-6.9, -16.8, 0.33]]
const WALK: float = 0.3

var _pack: Array[Node3D] = []


func _stage() -> void:
	camera.fov = 30.0
	camera.position = Vector3(0.0, 0.3, 0.0)
	camera.rotation = Vector3(deg_to_rad(3.6), 0.0, 0.0)
	for spot: Array in PACK:
		var jackal: Node3D = add_jackal(Vector3(spot[0], 0.0, spot[1]), -PI * 0.5)
		pose_jackal(jackal, spot[2], WALK)
		veil(jackal, 0.86)
		_pack.append(jackal)
	# Your own arm on the sand in front of the lens: a black shape, fingers toward the pack.
	var arm := ARM.instantiate() as Node3D
	add_child(arm)
	var black: StandardMaterial3D = flat(Color("0d090b"))
	for mesh: Node in arm.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = black
		(mesh as MeshInstance3D).material_overlay = null
	(arm.get_node(^"WristTag") as Node3D).visible = false
	arm.position = Vector3(-0.12, 0.16, -0.95)
	arm.rotation = Vector3(0.0, 0.15, 0.0)
	# Longer than life, so the elbow stays off the left edge of the widescreen picture.
	arm.scale = Vector3(1.4, 1.0, 1.0)


func _pose(delta: float) -> void:
	var speed: float = WALK * Tune.data.jackal_claw_run_speed
	for i: int in _pack.size():
		var jackal: Node3D = _pack[i]
		jackal.position.x = PACK[i][0] + speed * t * 0.55
		pose_jackal(jackal, delta, WALK)
