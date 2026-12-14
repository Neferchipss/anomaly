extends Node3D
## Stage for a loading picture (#2034): one of the game's own levels, its HUD put away, and its enemies
## standing where the stage says. The picture is what the player sees on arrival: the stage makes the
## player's own camera the current one. `tools/screenshot_rig.tscn` loads a stage and saves the frame;
## `render_pictures.mjs` runs it for all four levels.

## The level to show.
@export_file("*.tscn") var level_scene: String = ""
## Each entry: {"scene": enemy scene path, "position": [x, y, z], "yaw": degrees}. `position` is from
## the player (x right, -z ahead); the enemy is put on the floor under it.
@export var enemies: Array[Dictionary] = []


var _view: Camera3D


func _ready() -> void:
	var packed: PackedScene = load(level_scene)
	if packed == null:
		push_error("picture_stage: cannot load %s" % level_scene)
		return
	var level: Node = packed.instantiate()
	add_child(level)
	for layer: Node in level.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var player: Node = level.get_node_or_null(^"Player")
	var origin := Transform3D.IDENTITY
	if player is Node3D:
		origin = (player as Node3D).global_transform
		(player as Node3D).visible = false
		player.process_mode = Node.PROCESS_MODE_DISABLED
	# The floor is only in the physics space after a step.
	await get_tree().physics_frame
	await get_tree().physics_frame
	for entry: Dictionary in enemies:
		var scene: PackedScene = load(String(entry.get("scene", ""))) as PackedScene
		if scene == null:
			continue
		var enemy: Node3D = scene.instantiate() as Node3D
		if enemy == null:
			continue
		# Standing still: no AI, no attacks, no sound. It is only drawn.
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		level.add_child(enemy)
		var at: Array = entry.get("position", [0, 0, 0])
		var spot: Vector3 = origin * Vector3(float(at[0]), float(at[1]), float(at[2]))
		var hit: Dictionary = _floor_under(spot)
		enemy.global_position = hit.get("position", spot)
		enemy.rotation_degrees.y = float(entry.get("yaw", 0.0))
		if enemy.is_in_group(&"enemy"):
			enemy.remove_from_group(&"enemy")
	if player != null:
		for camera: Node in player.find_children("*", "Camera3D", true, false):
			_view = camera as Camera3D
			_view.make_current()
			break


## The shot (`tools/screenshot_rig.tscn`) places its own camera: the player's camera, which carries the
## comic look, takes that place and field of view every frame, so a spec's `position`, `look_at` and `fov`
## choose the picture.
func _process(_delta: float) -> void:
	if _view == null or not is_instance_valid(_view) or get_parent() == null:
		return
	for node: Node in get_parent().get_children():
		if node is Camera3D and node != _view:
			_view.global_transform = (node as Camera3D).global_transform
			_view.fov = (node as Camera3D).fov
			return


func _floor_under(from: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 40.0)
	return get_world_3d().direct_space_state.intersect_ray(query)
