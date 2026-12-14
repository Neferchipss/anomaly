extends Node3D
## #2156 reveal walk: Level 3 seen as the player sees it. The frozen player (gun, HUD) is stood on the floor under
## the screenshot rig's camera, and a Claw stands at every other chute so the light on enemies can be judged.

const LEVEL := "res://levels/level3/level_3.tscn"
const CLAW := "res://enemies/jackal_claw/jackal_claw.tscn"
const EYE_M := 1.7

@export var reveal_pass: bool = true

var _player: CharacterBody3D = null
var _view: Camera3D = null
var _rig_cam: Camera3D = null


func _ready() -> void:
	var level: Node3D = (load(LEVEL) as PackedScene).instantiate() as Node3D
	level.set(&"reveal_pass", reveal_pass)
	add_child(level)
	_player = level.get_node(^"Player") as CharacterBody3D
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_view = _player.get_node(^"Camera") as Camera3D
	var index: int = 0
	for marker: Node in level.find_children("*", "Marker3D", true, false):
		if not marker is SpawnChute:
			continue
		index += 1
		if index % 2 == 0:
			continue
		var claw: Node3D = (load(CLAW) as PackedScene).instantiate() as Node3D
		claw.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(claw)
		claw.global_transform = (marker as Node3D).global_transform.orthonormalized()


func _physics_process(_delta: float) -> void:
	if _rig_cam == null:
		for cam: Node in get_tree().root.find_children("*", "Camera3D", true, false):
			if not is_ancestor_of(cam):
				_rig_cam = cam as Camera3D
		if _rig_cam == null:
			return
	var eye: Vector3 = _rig_cam.global_position
	var ray := PhysicsRayQueryParameters3D.create(eye + Vector3.UP * 0.3, eye + Vector3.DOWN * 12.0)
	ray.exclude = [_player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	var feet: float = (hit.position as Vector3).y if not hit.is_empty() else eye.y - EYE_M
	_player.global_position = Vector3(eye.x, feet, eye.z)
	_player.rotation = Vector3(0.0, _rig_cam.global_rotation.y, 0.0)
	_view.rotation = Vector3(_rig_cam.global_rotation.x, 0.0, 0.0)
	_view.make_current()
