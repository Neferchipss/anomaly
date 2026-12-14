extends Node
## #2079 proof: for each case the real level in its own viewport, one frame and another 0.5 s later, side by side
## (the ambient clock is stepped by hand, so the gap is exact). Pick the cases with `page`.

const W := 640
const H := 360

## level, player spot (for streaming), camera, look at, ambient time of the first frame, label, what happens first
const PAGES: Array = [
	[
		["level1/level_1", Vector3(3, -9.5, -212), Vector3(4, -5.0, -208), Vector3(-1, -4.5, -220), 9.6, "L1 basin: sand, windmill, rags, cable ends", ""],
		["level2/level_2", Vector3(0, 0.1, 9), Vector3(3, 5.0, 13), Vector3(0, 9.0, -5), 5.0, "L2 derrick: scraps, crane sparks, chains, birds after a shot", "shoot"],
		["level2/level_2", Vector3(0, -4.4, -40), Vector3(1.5, -1.0, -33), Vector3(0, 1.8, -52), 5.0, "L2 street: laundry and scraps", ""],
		["level3/level_3", Vector3(0, 5.1, -68), Vector3(3, 8.0, -66), Vector3(-5, 8.5, -86), 4.0, "L3 yard: washing line, paper", ""],
		["level3/level_3", Vector3(0, 12.1, -4), Vector3(4, 14.5, -8), Vector3(-8, 12.0, -34), 4.0, "L3 rampart: awnings and paper", ""],
		["level1/level_1", Vector3(0, 0.1, -2), Vector3(0, 4.0, -2), Vector3(-14, 11.0, -80), 9.6, "L1 ridge: dust devil, sand, rags", ""],
	],
	[
		["level3/level_3", Vector3(0, 12.1, -4), Vector3(0, 27, -6), Vector3(18, 75, -300), 4.0, "L3 sky: lightning behind the wreck (second frame)", "bolt"],
		["level3/level_3", Vector3(-6, 0.1, -120), Vector3(-6, 6, -118), Vector3(-14, 8, -144), 4.8, "Foundry: steam on the beat, drips, cables, dust after a blast", "boom"],
		["boss/boss_stage", Vector3(0, 0.1, 22), Vector3(2, 7, 25), Vector3(-10, 11, -8), 4.8, "Boss hall: steam, drips, cables, ceiling dust", "boom"],
		["level4/level_4", Vector3(0, 0.4, -283), Vector3(0, 3.5, -280), Vector3(-3, 4.5, -300), 4.8, "L4 armory: steam, drips, cables", "boom"],
		["level5/level_5", Vector3(0, -21.9, -245.4), Vector3(0, -16, -243.4), Vector3(-8, -14, -269.4), 4.8, "L5 foundry: steam, drips, cables, dust after a blast", "boom"],
	],
]

@export var page: int = 0

var _view: SubViewport
var _grid: GridContainer


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override(&"h_separation", 4)
	_grid.add_theme_constant_override(&"v_separation", 4)
	layer.add_child(_grid)
	_view = SubViewport.new()
	_view.size = Vector2i(W, H)
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	for c: Array in PAGES[page]:
		await _shoot(c)
	print("AMBIENT_PROOF done")


func _shoot(c: Array) -> void:
	var level: Node3D = (load("res://levels/%s.tscn" % c[0]) as PackedScene).instantiate()
	_view.add_child(level)
	var player := level.find_child("Player", true, false) as Node3D
	if player != null:
		player.global_position = c[1]
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.visible = false
	for n: Node in level.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.fov = 68.0
	level.add_child(cam)
	cam.look_at_from_position(c[2], c[3])
	cam.current = true
	for i: int in 20:
		await get_tree().physics_frame
	cam.current = true
	var life: Node = level.get_node("AmbientLife")
	life.set_process(false)
	for n: Node in life.call(&"get_effects", &"lightning"):
		n.set_process(false)
	_advance(life, c[4] - float(life.get(&"time_s")))
	match c[6]:
		"shoot":
			Events.weapon_fired.emit(&"rifle", Vector3.ZERO, Vector3.FORWARD)
			_advance(life, 1.6)
		"boom":
			Events.explosion.emit(cam.global_position - cam.global_basis.z * 10.0, 4.0, 10.0, null)
			_advance(life, 0.9)
	var first: Image = await _grab()
	if c[6] == "bolt":
		_advance(life, 0.3)
		for n: Node in life.call(&"get_effects", &"lightning"):
			while not n.call(&"is_flashing"):
				n.call(&"step", 0.05)
			n.call(&"step", 0.15)
		_advance(life, 0.2)
	else:
		_advance(life, 0.5)
	var second: Image = await _grab()
	_cell(first, "%s" % c[5])
	_cell(second, "+0.5 s")
	_view.remove_child(level)
	level.free()


func _advance(life: Node, seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		life.call(&"step", minf(left, 0.05))
		left -= 0.05


func _grab() -> Image:
	for i: int in 6:
		await RenderingServer.frame_post_draw
	return _view.get_texture().get_image()


func _cell(image: Image, text: String) -> void:
	var rect := TextureRect.new()
	rect.texture = ImageTexture.create_from_image(image)
	var label := Label.new()
	label.text = text
	label.position = Vector2(8, 4)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 6)
	rect.add_child(label)
	_grid.add_child(rect)
