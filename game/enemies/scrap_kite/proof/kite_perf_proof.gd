extends Node3D
## #1234 proof: Scrap Kite (intact, broken core) and Herald visuals under one light, for before/after
## shots of the speed pass. No AI, fixed poses, so two captures differ only by the model.

const KiteVisual := preload("res://enemies/scrap_kite/scrap_kite_visual.gd")
const Herald := preload("res://enemies/herald/herald_visual.gd")


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9a948a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cfc8bc")
	env.ambient_light_energy = 0.5
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, 150.0, 0.0)
	add_child(sun)

	_kite(Vector3(-4.0, 2.0, 0.0), false)
	_kite(Vector3(0.0, 2.0, 0.0), true)
	var herald: Node3D = Herald.new()
	herald.position = Vector3(5.0, 0.0, 0.0)
	add_child(herald)


func _kite(at: Vector3, broken: bool) -> void:
	var kite: ScrapKiteVisual = KiteVisual.new()
	kite.position = at
	add_child(kite)
	kite.update_pose(0.0, 0.0)
	if broken:
		kite.burst_core()
