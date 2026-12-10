extends Node3D
## Dev only (#530 proof): the real player and gun shoot a line of Jackal Claws. Three pistol weakpoint
## hits arm Deadeye, the fourth shot pierces three Claws, then a weakpoint kill in a pack of fodder
## triggers Domino. Each moment is frozen (effects stepped by hand) so a still can catch it:
## ARMED, PIERCE and DOMINO each hold for HOLD_FRAMES physics frames.

const CLAW_SCENE := "res://enemies/jackal_claw/jackal_claw.tscn"
const POUNCER_SCENE := "res://enemies/jackal_pouncer/jackal_pouncer.tscn"
const PLAYER_SCENE := "res://player/player.tscn"
const HOLD_FRAMES := 240
const BIG_HEALTH := 100000.0

enum Phase { AIM_LINE, ARMED, PIERCE, AIM_PACK, DOMINO, DONE }

var _phase: Phase = Phase.AIM_LINE
var _frame: int = 0
var _hold_left: int = 0
var _player: Node3D
var _gun: Node
var _line: Array[Node3D] = []
var _victim: Node3D
var _pack: Array[Node3D] = []
var _pierce_seen: bool = false
var _ripple_seen: bool = false


func _ready() -> void:
	Skills.set(&"_owned", {&"deadeye": true, &"domino": true})
	_build_world()
	_player = (load(PLAYER_SCENE) as PackedScene).instantiate()
	add_child(_player)
	for n: Node in _player.find_children("*", "Node3D", true, false):
		if n.has_method(&"cycle_mode"):
			_gun = n
			break
	for d: float in [6.0, 9.0, 12.0, 15.0]:
		var claw: Node3D = _spawn(CLAW_SCENE, Vector3(0.0, 0.0, -d))
		var dmg: Variant = claw.get(&"damageable")
		dmg.max_health = BIG_HEALTH
		dmg.health = BIG_HEALTH
		_line.append(claw)
	_victim = _spawn(CLAW_SCENE, Vector3(-5.0, 0.0, -9.0))
	_pack = [
		_spawn(CLAW_SCENE, Vector3(-3.2, 0.0, -8.2)),
		_spawn(CLAW_SCENE, Vector3(-6.8, 0.0, -8.4)),
		_spawn(CLAW_SCENE, Vector3(-5.2, 0.0, -11.0)),
		_spawn(POUNCER_SCENE, Vector3(-3.6, 0.0, -10.4)),
	]
	_aim_at((_line[0].get_node(^"MaskHitbox") as Node3D).global_position)
	print("[demo] line spawned")


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _hold_left > 0:
		_hold_left -= 1
		_release_fire()
		return
	match _phase:
		Phase.AIM_LINE:
			_pulse_fire()
			if int(_gun.get(&"_deadeye_streak")) >= 3:
				_enter(Phase.ARMED)
				_freeze_fx(0.1)
		Phase.ARMED:
			_pulse_fire()
			if int(_gun.get(&"_deadeye_streak")) == 0:
				_enter(Phase.PIERCE)
				_freeze_fx(0.1)
		Phase.PIERCE:
			_aim_at((_victim.get_node(^"MaskHitbox") as Node3D).global_position)
			_phase = Phase.AIM_PACK
			_hold_left = 20
		Phase.AIM_PACK:
			_pulse_fire()
			if bool(_victim.get(&"is_dead")):
				_enter(Phase.DOMINO)
				_freeze_fx(0.2)
		Phase.DOMINO, Phase.DONE:
			_release_fire()


func _enter(phase: Phase) -> void:
	_phase = phase
	_hold_left = HOLD_FRAMES
	_release_fire()
	print("[demo] frame %d -> %s" % [_frame, Phase.keys()[phase]])


func _pulse_fire() -> void:
	match _frame % 4:
		0:
			Input.action_press(&"fire")
		2:
			Input.action_release(&"fire")


func _release_fire() -> void:
	Input.action_release(&"fire")


## Stops every running skill effect where it is, after `seconds` of its life.
func _freeze_fx(seconds: float) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_freeze_in(get_tree().root, seconds)


func _freeze_in(node: Node, seconds: float) -> void:
	if node.has_method(&"is_running") and node.has_method(&"step") and node.get(&"age_s") != null:
		node.set_process(false)
		node.call(&"step", seconds)
	for child: Node in node.get_children():
		_freeze_in(child, seconds)


func _spawn(path: String, at: Vector3) -> Node3D:
	var enemy: Node3D = (load(path) as PackedScene).instantiate()
	enemy.set("ai_enabled", false)
	enemy.set("auto_cleanup_on_death", false)
	enemy.position = at
	enemy.rotation.y = atan2(at.x, at.z)
	add_child(enemy)
	return enemy


func _aim_at(target: Vector3) -> void:
	var cam := _player.find_children("*", "Camera3D", true, false)[0] as Camera3D
	var to_target: Vector3 = target - cam.global_position
	var flat: float = Vector2(to_target.x, to_target.z).length()
	var d_yaw: float = rad_to_deg(wrapf(_player.rotation.y - atan2(-to_target.x, -to_target.z), -PI, PI))
	var d_pitch: float = rad_to_deg(atan2(to_target.y, flat) - cam.rotation.x)
	_player.call(&"look", Vector2(d_yaw, d_pitch))


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.85, 0.4, 0.26)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.74, 0.68)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	add_child(sun)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	ground.add_child(shape)
	var mesh := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = box.size
	mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.757, 0.675, 0.569)
	mesh.material_override = mat
	ground.add_child(mesh)
	ground.position = Vector3(0.0, -0.5, 0.0)
	add_child(ground)
