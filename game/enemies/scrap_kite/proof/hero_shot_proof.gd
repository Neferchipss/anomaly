extends CanvasLayer
## #2022 proof: the Kite's hero shot through its own camera at several moments, one panel each, over a
## plain sky and floor. Set `times` and `columns` in the scene.

const SHOT := preload("res://enemies/scrap_kite/hero_shot.tscn")

@export var times: Array[float] = [0.45, 1.12, 2.0, 3.0]
@export var columns: int = 2
@export var panel: Vector2i = Vector2i(960, 540)


func _ready() -> void:
	for i: int in times.size():
		var container := SubViewportContainer.new()
		container.position = Vector2((i % columns) * panel.x, (i / columns) * panel.y)
		container.size = panel
		add_child(container)
		var view := SubViewport.new()
		view.size = panel
		view.own_world_3d = true
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		container.add_child(view)
		_dress(view)
		var shot: Node3D = SHOT.instantiate()
		view.add_child(shot)
		var player := shot.get_node(^"AnimationPlayer") as AnimationPlayer
		player.pause()
		player.seek(times[i], true)
		if times[i] > 1.12 and times[i] < 1.5:
			shot.call(&"kick_dust")
		var label := Label.new()
		label.text = "%.2f s" % times[i]
		label.position = container.position + Vector2(12, 8)
		label.add_theme_font_size_override(&"font_size", 26)
		add_child(label)


func _dress(view: SubViewport) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#4a7fa8")
	sky_mat.sky_horizon_color = Color("#e8b97c")
	sky_mat.ground_horizon_color = Color("#c2925f")
	sky_mat.ground_bottom_color = Color("#6b4a32")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b79a86")
	env.ambient_light_energy = 0.7
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 205.0, 0.0)
	sun.light_color = Color("#ffe3bd")
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	view.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60.0, 60.0)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#b98d5e")
	mat.roughness = 1.0
	ground.material_override = mat
	view.add_child(ground)
