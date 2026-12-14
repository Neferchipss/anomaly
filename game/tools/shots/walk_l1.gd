extends Node
## #2154: walks Level 1's real route at player height and saves one 1920x1080 picture per stop, HUD and gun on.
##   godot --path game --rendering-driver vulkan res://tools/shots/walk_l1.tscn -- --out=before [--only=a,b]
## Pictures go to `res://proof_out/walk_<out>/`.

## [name, piece, x, z (piece space), yaw_deg (0 = the piece's forward), pitch_deg, settle frames]
const STOPS: Array = [
	["o01", "Onboarding", 0.0, -2.0, 0.0, 0.0],
	["o02", "Onboarding", 0.0, -11.0, 0.0, 0.0],
	["o03", "Onboarding", 0.0, -20.0, 0.0, 0.0],
	["o03u", "Onboarding", 0.0, -20.0, 0.0, 25.0],
	["o04", "Onboarding", 0.0, -29.0, 0.0, 0.0],
	["o05", "Onboarding", 0.0, -38.0, 25.0, 0.0],
	["o06", "Onboarding", 0.0, -47.0, -25.0, 0.0],
	["o07", "Onboarding", 0.0, -56.0, 0.0, 0.0],
	["o08", "Onboarding", 0.0, -65.0, 25.0, 5.0],
	["o09", "Onboarding", 0.0, -74.0, 0.0, 0.0],
	["o10", "Onboarding", 0.0, -83.0, -25.0, 0.0],
	["o11", "Onboarding", 0.0, -92.0, 0.0, 0.0],
	["o12", "Onboarding", 0.0, -101.0, 0.0, 0.0],
	["o13", "Onboarding", 0.0, -110.0, 25.0, 0.0],
	["o14", "Onboarding", 0.0, -119.0, 0.0, 0.0],
	["o15", "Onboarding", 0.0, -128.0, -20.0, 0.0],
	["o16", "Onboarding", 0.0, -137.0, 0.0, 0.0],
	["o17", "Onboarding", 0.0, -146.0, 0.0, 0.0],
	["c01", "A1DryCistern", 0.0, 17.0, 0.0, 0.0],
	["c02", "A1DryCistern", 0.0, 9.0, 0.0, 5.0],
	["c03", "A1DryCistern", 0.0, 0.0, 0.0, 0.0],
	["c04", "A1DryCistern", 0.0, 0.0, 90.0, 5.0],
	["c05", "A1DryCistern", 0.0, 0.0, -90.0, 5.0],
	["c06", "A1DryCistern", 0.0, -7.0, 180.0, 0.0],
	["c07", "A1DryCistern", 0.0, -10.0, 0.0, 10.0],
	["b01", "A2WindmillBasin", 0.0, 24.0, 0.0, 0.0],
	["b02", "A2WindmillBasin", 0.0, 14.0, 0.0, 5.0],
	["b03", "A2WindmillBasin", -7.0, 7.0, -30.0, 10.0],
	["b04", "A2WindmillBasin", 0.0, 8.0, 90.0, 5.0],
	["b05", "A2WindmillBasin", 0.0, 8.0, -90.0, 5.0],
	["b06", "A2WindmillBasin", 6.0, -4.0, -45.0, 0.0],
	["b07", "A2WindmillBasin", 0.0, -9.0, 180.0, 5.0],
	["b08", "A2WindmillBasin", 14.0, -12.0, -45.0, 0.0],
	["g01", "RiggersGap", 0.0, -62.0, 0.0, 0.0],
	["g02", "RiggersGap", 0.0, -70.0, 25.0, 0.0],
	["g03", "RiggersGap", 0.0, -79.0, 0.0, 0.0],
	["g04", "RiggersGap", 0.0, -88.0, -30.0, 0.0],
	["g05", "RiggersGap", 0.0, -97.0, 0.0, 0.0],
	["g06", "RiggersGap", 0.0, -106.0, 0.0, 0.0],
	["g07", "RiggersGap", 0.0, -115.0, 0.0, 15.0],
	["g08", "RiggersGap", 0.0, -124.0, 0.0, 30.0],
	["g09", "RiggersGap", 0.0, -141.0, 0.0, 25.0],
	["g10", "RiggersGap", 0.0, -151.0, 0.0, 0.0],
	["g11", "RiggersGap", 0.0, -151.0, 180.0, 0.0],
	["p01", "CrusherPit", 0.0, 21.0, 0.0, 0.0],
	["p02", "CrusherPit", 0.0, 12.0, 0.0, 10.0],
	["p03", "CrusherPit", 0.0, 4.0, 0.0, 35.0],
	["p04", "CrusherPit", 0.0, 2.0, 90.0, 10.0],
	["p05", "CrusherPit", 0.0, 2.0, -90.0, 10.0],
	["p06", "CrusherPit", 0.0, -6.0, 180.0, 10.0],
	["p07", "CrusherPit", 0.0, -8.0, 0.0, 0.0],
	["p08", "CrusherPit", 0.0, -17.0, 0.0, 0.0],
]

const SETTLE := 14

var _level: Node3D = null


func _ready() -> void:
	var out := "before"
	var only: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	get_window().size = Vector2i(1920, 1080)
	Engine.max_fps = 30
	var dir := ProjectSettings.globalize_path("res://proof_out/walk_" + out)
	DirAccess.make_dir_recursive_absolute(dir)
	_level = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	add_child(_level)
	var player := _level.get_node(^"Player") as CharacterBody3D
	player.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	player.set_physics_process(false)
	# A window that loses focus pauses the game: no pause menu in a walk.
	for menu: Node in _level.find_children("PauseMenu", "", true, false):
		menu.free()
	await _frames(40)
	var floor_y := 0.0
	for stop: Array in STOPS:
		var piece := _level.get_node(NodePath(String(stop[1]))) as Node3D
		var spot: Vector3 = piece.to_global(Vector3(stop[2], 0.0, stop[3]))
		# First move there at the old height so streaming shows the piece, then find the floor under the feet.
		player.global_position = Vector3(spot.x, floor_y + 0.1, spot.z)
		await _frames(3)
		floor_y = _floor_under(player, spot.x, floor_y, spot.z)
		# The yard's trench is crossed on the hooks, at the yard's own height.
		if String(stop[1]) == "RiggersGap":
			floor_y = piece.global_position.y
		if not only.is_empty() and not only.has(String(stop[0])):
			continue
		player.global_position = Vector3(spot.x, floor_y, spot.z)
		player.velocity = Vector3.ZERO
		player.rotation.y = piece.global_rotation.y + deg_to_rad(stop[4])
		(player.get_viewport().get_camera_3d()).rotation.x = deg_to_rad(stop[5])
		for i: int in SETTLE:
			_keep_alive(player)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(String(stop[0]) + ".png"))
		print("[walk] %s at %s" % [stop[0], player.global_position])
	get_tree().quit(0)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _floor_under(player: CharacterBody3D, x: float, near_y: float, z: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, near_y + 3.0, z), Vector3(x, near_y - 12.0, z), 1)
	query.exclude = [player.get_rid()]
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else near_y


func _keep_alive(player: Node) -> void:
	for child: Node in player.get_children():
		if child.has_method(&"heal"):
			child.call(&"heal", 1000.0)
