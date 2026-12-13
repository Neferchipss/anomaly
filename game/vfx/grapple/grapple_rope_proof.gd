extends Node3D
## #731 proof: the real player grapples in the test arena; its own view is captured at six moments
## (stepping the pull and the rope one physics tick at a time) and laid out as one strip.

const HOOK := Vector3(0.0, 7.0, -4.0)
const START := Vector3(0.0, 0.0, 12.0)
const TICK := 1.0 / 60.0
const TILE := Vector2i(640, 360)

var _player: Player
var _camera: Camera3D
var _grapple: Node
var _rope: Node
var _tiles: Array[Image] = []
var _labels: Array[String] = []


func _ready() -> void:
	if "--slow" in OS.get_cmdline_user_args():
		_play_slow_demo()
		return
	add_child((load("res://levels/test/test_arena.tscn") as PackedScene).instantiate())
	var point := (load("res://levels/props/grapple_point.tscn") as PackedScene).instantiate() as Node3D
	point.position = HOOK
	add_child(point)
	_player = (load("res://player/player.tscn") as PackedScene).instantiate() as Player
	_player.position = START
	add_child(_player)
	_camera = _player.get_node(^"Camera") as Camera3D
	_grapple = _player.get_node(^"Abilities/Grapple")
	_rope = _grapple.get_node(^"GrappleRope")
	_run.call_deferred()


## `-- --slow`: the chained-pull demo at a quarter speed, for the 25 % clip.
func _play_slow_demo() -> void:
	var demo: Node = (load("res://player/dev/grapple_demo.tscn") as PackedScene).instantiate()
	add_child(demo)
	demo.call(&"start_autoplay")
	Engine.time_scale = 0.25


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _run() -> void:
	for i: int in 30:
		await get_tree().physics_frame
	_camera.current = true
	_aim()
	for node: Node in [_player, _grapple, _rope]:
		node.set_process(false)
		node.set_physics_process(false)
	await get_tree().physics_frame
	if not _grapple.call(&"try_grapple"):
		push_error("[rope_proof] the pull did not start")
		return

	await _advance(2)
	await _capture("1 shoot-out, 0.03 s")
	await _advance(4)
	await _capture("2 latch, 0.10 s")
	await _advance(10)
	await _capture("3 mid-pull, thinned")
	while _grapple.call(&"is_pulling"):
		var left: float = float(_grapple.get(&"_pull_duration")) - float(_grapple.get(&"_pull_elapsed"))
		if left <= 3.0 * TICK:
			break
		await _advance(1)
	await _capture("4 arriving")
	while _grapple.call(&"is_pulling"):
		await _advance(1)
	await _capture("5 retract, 0.02 s")
	await _advance(2)
	await _capture("6 retract, 0.05 s")
	_show_strip()


func _advance(ticks: int) -> void:
	for i: int in ticks:
		await get_tree().physics_frame
		if _grapple.call(&"is_pulling"):
			_grapple.call(&"step", TICK)
		_aim()
		_grapple.call(&"_update_rope")
		_rope.call(&"step", TICK)


func _aim() -> void:
	var eye: Vector3 = _player.global_position + _camera.position
	var to: Vector3 = (HOOK - eye).normalized()
	_player.rotation.y = atan2(-to.x, -to.z)
	_camera.rotation.x = clampf(asin(clampf(to.y, -1.0, 1.0)), -0.9, 1.2)


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	_tiles.append(image)
	_labels.append(label)


func _show_strip() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color("#141012")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.set_anchors_preset(Control.PRESET_CENTER)
	grid.grow_horizontal = Control.GROW_DIRECTION_BOTH
	grid.grow_vertical = Control.GROW_DIRECTION_BOTH
	back.add_child(grid)
	for i: int in _tiles.size():
		var tile := TextureRect.new()
		tile.texture = ImageTexture.create_from_image(_tiles[i])
		grid.add_child(tile)
		var label := Label.new()
		label.text = _labels[i]
		label.position = Vector2(12.0, 8.0)
		label.add_theme_font_size_override(&"font_size", 28)
		label.add_theme_color_override(&"font_outline_color", Color.BLACK)
		label.add_theme_constant_override(&"outline_size", 10)
		tile.add_child(label)
