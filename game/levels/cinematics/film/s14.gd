extends "res://levels/cinematics/film/pack_set.gd"
## s14 (5.5 s), in Nine's eyes: black, the eyes open on the sand, red runs in the veins of one hand, the arm
## pushes off, the view rises, the pack runs in, the gun comes up. The last frame is Level 1's first: the
## player's eyes at the start and the gun where the player holds it.

const GUN := preload("res://weapons/multi_f/multi_f.tscn")
const ARM := preload("res://art/cinematic/lab/lab_arm_limp.tscn")
const EYE := Vector3(0.0, 1.7, 0.0)
const GUN_DROP_M := 0.45
const ARM_SCALE := 1.35
const VEIN_RED := Color("ff2d3a")
const VEIN_DARK := Color("4a2630")
## [x, start z, end z, stride offset].
const PACK: Array = [[-0.7, -17.0, -6.5, 0.05], [1.9, -20.0, -9.0, 0.3], [-3.2, -22.0, -10.5, 0.47],
		[4.3, -24.0, -12.0, 0.18], [-5.6, -26.0, -13.5, 0.4]]

var _pack: Array[Node3D] = []
var _gun: Node3D
var _arm: Node3D
var _veins: StandardMaterial3D
var _lids: Array[ColorRect] = []
var _level_fov: float


func _stage() -> void:
	_level_fov = camera.fov
	for spot: Array in PACK:
		var jackal: Node3D = add_jackal(Vector3(spot[0], 0.0, spot[1]), PI)
		pose_jackal(jackal, spot[3], 1.0)
		veil(jackal, 0.6)
		add_eyes(jackal)
		_pack.append(jackal)
	_arm = ARM.instantiate() as Node3D
	add_child(_arm)
	(_arm.get_node(^"WristTag") as Node3D).visible = false
	_arm.scale = Vector3.ONE * ARM_SCALE
	var dusk: StandardMaterial3D = flat(Color(0.12, 0.05, 0.08, 0.45))
	dusk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# The set's own thread-thin veins vanish under the ink: these swell and burn so the red reads.
	_veins = flat(VEIN_DARK)
	_veins.grow = true
	_veins.grow_amount = 0.0022
	_veins.emission_enabled = true
	_veins.emission = VEIN_RED
	for node: Node in _arm.find_children("*", "MeshInstance3D", true, false):
		for surface: int in (node as MeshInstance3D).mesh.get_surface_count():
			var used: Material = (node as MeshInstance3D).get_surface_override_material(surface)
			if used != null and used.resource_name == "lab_vein":
				(node as MeshInstance3D).set_surface_override_material(surface, _veins)
			else:
				(node as MeshInstance3D).material_overlay = dusk
	_gun = GUN.instantiate() as Node3D
	camera.add_child(_gun)
	# A picture of a gun: it takes no input and makes no sound.
	_gun.process_mode = Node.PROCESS_MODE_DISABLED
	_hold_gun.call_deferred()
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	for i: int in 2:
		var lid := ColorRect.new()
		lid.color = Color.BLACK
		lid.anchor_right = 1.0
		lid.anchor_top = 0.5 * i
		lid.anchor_bottom = 0.5 * (i + 1)
		layer.add_child(lid)
		_lids.append(lid)


## The gun's own animator puts its parts and hands where they are in play (it does not run here), once the
## draw it starts with is over.
func _hold_gun() -> void:
	var animator: Node = _gun.get_node(^"Anim")
	animator.call(&"_physics_process", 0.0)
	animator.call(&"_physics_process", 3.0)
	_pose(0.0)


func _pose(delta: float) -> void:
	# Eyes: half a second of black, a first look, a blink, open.
	var open: float = smoothstep(0.45, 0.75, t) * (1.0 - 0.85 * (smoothstep(0.95, 1.05, t)
			- smoothstep(1.08, 1.3, t)))
	_lids[0].anchor_bottom = 0.5 * (1.0 - open)
	_lids[1].anchor_top = 0.5 + 0.5 * open
	for lid: ColorRect in _lids:
		lid.visible = open < 0.999
	# The push: up to the elbow, a hitch, then onto the feet.
	var first: float = smoothstep(1.7, 2.5, t)
	var up: float = smoothstep(2.8, 3.9, t)
	var spot := Vector3(0.05, 0.24, -0.1).lerp(Vector3(0.02, 0.75, 0.05), first).lerp(EYE, up)
	var roll: float = lerpf(lerpf(0.3, 0.12, first), 0.0, up)
	var pitch: float = lerpf(lerpf(-0.04, -0.28, first), 0.0, up)
	camera.position = spot
	camera.rotation = Vector3(pitch, 0.0, roll)
	camera.fov = lerpf(62.0, _level_fov, up)
	# Planted on the sand ahead, the hand digging in as the weight goes onto it.
	_arm.position = Vector3(-0.16, 0.06, -0.52).lerp(Vector3(-0.15, 0.06, -0.7), first)
	_arm.rotation = Vector3(0.0, 1.3, 0.0)
	# The red runs in, then beats.
	var red: float = smoothstep(0.8, 1.8, t)
	_veins.albedo_color = VEIN_DARK.lerp(VEIN_RED, red)
	_veins.emission_energy_multiplier = red * (1.6 + 0.9 * maxf(0.0, sin(t * TAU * 1.6)))
	var rise: float = smoothstep(3.8, 4.8, t)
	_gun.visible = rise > 0.0
	_gun.rotation = Vector3.ZERO
	_gun.position = Vector3.DOWN * GUN_DROP_M * pow(1.0 - rise, 2.0)
	var run: float = smoothstep(0.6, 5.5, t)
	for i: int in _pack.size():
		var jackal: Node3D = _pack[i]
		jackal.position.z = lerpf(PACK[i][1], PACK[i][2], run)
		pose_jackal(jackal, delta, 1.0)
		var eyes := jackal.get_node(^"Eyes") as Node3D
		var skeleton: Skeleton3D = jackal.call(&"get_skeleton")
		eyes.visible = true
		eyes.global_position = (skeleton.global_transform * skeleton.get_bone_global_pose(
				skeleton.find_bone(&"head"))).origin + Vector3(0.0, 0.1, 0.32)
