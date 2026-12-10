extends Node3D
## Proof for #725: the four hook looks side by side, and the crosshair without and with brackets.
## `-- ` no args needed; used by `tools/shots/task-725.json`.

const POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const CrosshairScript := preload("res://ui/hud/crosshair.gd")
const LOOKS: Array = [
	[&"out_of_range", "OUT OF RANGE / BLOCKED"],
	[&"in_range", "IN RANGE"],
	[&"locked", "LOCKED (60% LEFT)"],
	[&"target", "TARGET"],
]
const SPACING_M := 2.6
const CAMERA_DIST_M := 9.0


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.42, 0.34, 0.3)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.78, 0.75)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, 25.0, 0.0)
	add_child(sun)

	for i: int in LOOKS.size():
		var x: float = (i - 1.5) * SPACING_M
		var point: GrapplePoint = POINT_SCENE.instantiate() as GrapplePoint
		point.position = Vector3(x, 0.4, -CAMERA_DIST_M)
		add_child(point)
		point.set_state(LOOKS[i][0])
		point.set_drain(0.6)
		_label(LOOKS[i][1], Vector3(x, -1.0, -CAMERA_DIST_M))

	var layer := CanvasLayer.new()
	add_child(layer)
	var size: Vector2 = get_viewport().get_visible_rect().size
	for i: int in 2:
		var cross: Control = CrosshairScript.new()
		cross.position = Vector2(size.x * (0.35 + 0.3 * i), size.y * 0.78)
		cross.scale = Vector2.ONE * 4.0
		layer.add_child(cross)
		if i == 1:
			var held := Node3D.new()
			add_child(held)
			cross.set_grapple_target(held)
		var text := Label.new()
		text.text = ["CROSSHAIR, NO TARGET (4x)", "CROSSHAIR, TARGET HELD (4x)"][i]
		text.add_theme_font_size_override(&"font_size", 20)
		text.position = cross.position + Vector2(-140.0, 75.0)
		layer.add_child(text)


func _label(text: String, pos: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 40
	label.pixel_size = 0.005
	label.outline_size = 12
	label.position = pos
	add_child(label)
