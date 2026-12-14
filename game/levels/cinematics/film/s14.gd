extends "res://levels/cinematics/film/pack_set.gd"
## s14 (5.5 s): from behind, low, dawn in front: Nine pushes up off the sand, the red comes into one arm, the pack
## runs in; push into the back of his head, half a second of black, then his eyes and the gun coming up. The last
## frame is Level 1's first: the player's eyes at the start and the gun where the player holds it.

const GUN := preload("res://weapons/multi_f/multi_f.tscn")
const NINE := preload("res://art/cinematic/people/nine.tscn")
const EYE := Vector3(0.0, 1.7, 0.0)
## The push-up takes this long on screen; black runs from x to y.
const PUSH_S := 2.5
const VEIN_RED := Color("ff2d3a")
const VEIN_DARK := Color("4a2630")
const VEIN_GROW_M := 0.006
const BLOOD_LAYER := 2
const BLACK_S := Vector2(3.15, 3.65)
const GUN_DROP_M := 0.45
## [x, start z, end z, stride offset].
const PACK: Array = [[-0.7, -17.0, -6.5, 0.05], [1.9, -20.0, -9.0, 0.3], [-3.2, -22.0, -10.5, 0.47],
		[4.3, -24.0, -12.0, 0.18], [-5.6, -26.0, -13.5, 0.4]]

var _pack: Array[Node3D] = []
var _gun: Node3D
var _nine: Node3D
var _fill: DirectionalLight3D
var _veins: StandardMaterial3D
var _blood: OmniLight3D
var _lids: Array[ColorRect] = []


func _stage() -> void:
	for spot: Array in PACK:
		var jackal: Node3D = add_jackal(Vector3(spot[0], 0.0, spot[1]), PI)
		pose_jackal(jackal, spot[3], 1.0)
		veil(jackal, 0.6)
		add_eyes(jackal)
		_pack.append(jackal)
	# Face down with his head toward the pack; he ends on his feet facing them, his back to the lens.
	_nine = NINE.instantiate() as Node3D
	_nine.rotation.y = PI
	_nine.set(&"hold_at", 0.0)
	add_child(_nine)
	_thicken_veins()
	_blood = OmniLight3D.new()
	_blood.light_color = VEIN_RED
	_blood.omni_range = 0.5
	# On him only: on the sand it reads as a stage spot.
	_blood.light_cull_mask = BLOOD_LAYER
	for node: Node in _nine.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).layers |= BLOOD_LAYER
	add_child(_blood)
	_fill = DirectionalLight3D.new()
	_fill.rotation = Vector3(deg_to_rad(-25.0), deg_to_rad(35.0), 0.0)
	_fill.light_color = Color(0.55, 0.5, 0.75)
	_fill.light_energy = 0.45
	add_child(_fill)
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


## The player's own view, cut to the part the letterbox shows: the bars then go without the picture moving.
func _level_fov() -> float:
	var share: float = get_viewport().get_visible_rect().size.y / get_tree().root.get_visible_rect().size.y
	return rad_to_deg(atan(tan(deg_to_rad(Tune.data.player_fov_deg) * 0.5) * share)) * 2.0


## The model's veins are too thin to read from behind: these swell and burn.
func _thicken_veins() -> void:
	_veins = flat(VEIN_DARK)
	_veins.grow = true
	_veins.grow_amount = VEIN_GROW_M
	_veins.emission_enabled = true
	_veins.emission = VEIN_RED
	for node: Node in _nine.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface: int in mesh.mesh.get_surface_count():
			var used: Material = mesh.get_surface_override_material(surface)
			if used != null and used.resource_name == "person_vein":
				mesh.set_surface_override_material(surface, _veins)


## The gun's own animator puts its parts and hands where they are in play (it does not run here), once the
## draw it starts with is over.
func _hold_gun() -> void:
	var animator: Node = _gun.get_node(^"Anim")
	animator.call(&"_physics_process", 0.0)
	animator.call(&"_physics_process", 3.0)
	_pose(0.0)


func _pose(delta: float) -> void:
	var eyes_view: bool = t >= BLACK_S.y
	_nine.visible = not eyes_view
	_fill.visible = not eyes_view
	_blood.visible = not eyes_view
	# Black over the cut into Nine's head, then his eyes snap open.
	var open: float = 1.0 - smoothstep(BLACK_S.x - 0.12, BLACK_S.x, t) + smoothstep(BLACK_S.y, BLACK_S.y + 0.2, t)
	_lids[0].anchor_bottom = 0.5 * (1.0 - open)
	_lids[1].anchor_top = 0.5 + 0.5 * open
	for lid: ColorRect in _lids:
		lid.visible = open < 0.999
	if eyes_view:
		camera.position = EYE
		camera.rotation = Vector3.ZERO
		camera.fov = _level_fov()
	else:
		var move: AnimationPlayer = _nine.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var share: float = clampf((t - 0.25) / PUSH_S, 0.0, 1.0)
		move.seek(share * move.get_animation(&"push_up").length, true)
		var red: float = smoothstep(0.3, 1.2, t)
		_veins.albedo_color = VEIN_DARK.lerp(VEIN_RED, red)
		_veins.emission_energy_multiplier = red * (1.8 + 1.0 * maxf(0.0, sin(t * TAU * 1.6)))
		# The red spills off the right hand onto the arm.
		var bones: Skeleton3D = _nine.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var hand: int = bones.find_bone(&"hand_r")
		_blood.position = (bones.global_transform * bones.get_bone_global_pose(hand)).origin + Vector3(0.14, 0.2, 0.1)
		_blood.light_energy = red * (1.5 + 0.9 * maxf(0.0, sin(t * TAU * 1.6)))
		# Low behind him, creeping in; then straight into the back of his head.
		var into: float = smoothstep(2.3, BLACK_S.x, t)
		var from := Vector3(0.55, 0.32, 3.0).lerp(Vector3(0.4, 0.7, 2.6), smoothstep(0.0, 2.3, t))
		var aim := Vector3(0.0, 0.45, -0.3).lerp(Vector3(0.0, 1.15, -0.4), smoothstep(0.9, 2.3, t))
		var head := Vector3(0.0, 1.66, 0.0)
		camera.position = from.lerp(head + Vector3(0.0, 0.03, 0.3), into * into)
		camera.look_at(aim.lerp(head, into))
		camera.fov = 46.0
	var rise: float = smoothstep(4.0, 4.9, t)
	_gun.visible = eyes_view and rise > 0.0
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
