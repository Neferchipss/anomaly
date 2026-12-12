extends Node3D
## Proof stage for #1004: the rigged Scrap Kite from the player's eye (1.7 m), 12 m away and 6.5 m up.
## Left to right: gliding, flying at speed, then the harpoon throw's tell held at 0 / 40 / 80 / 100 %
## (the clip seeked from the game's tell progress, cyan head lit, lift core visible under each).

const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")

## [label, speed_ratio, tell_progress or -1 for no throw]
const FRAMES: Array = [
	["GLIDE (still)", 0.0, -1.0],
	["FLY (4 m/s)", 1.0, -1.0],
	["TELL 0%", 0.0, 0.0],
	["TELL 40%", 0.0, 0.4],
	["TELL 80%", 0.0, 0.8],
	["TELL 100%", 0.0, 1.0],
]
const SPACING_M := 3.0
const DISTANCE_M := 12.0
const ALTITUDE_M := 6.5

var _kites: Array[ScrapKite] = []


func _ready() -> void:
	_build_stage()
	var x: float = -SPACING_M * (FRAMES.size() - 1) * 0.5
	for frame: Array in FRAMES:
		_add_kite(frame, Vector3(x, ALTITUDE_M, -DISTANCE_M))
		x += SPACING_M


func _process(delta: float) -> void:
	for i: int in _kites.size():
		var visual: ScrapKiteVisual = _kites[i].get_visual()
		var tell: float = FRAMES[i][2]
		if tell >= 0.0:
			visual.set_tell_progress(tell)
		visual.update_pose(delta, FRAMES[i][1])


func _add_kite(frame: Array, at: Vector3) -> void:
	var kite: ScrapKite = KiteScene.instantiate()
	kite.ai_enabled = false
	kite.position = at
	kite.rotation_degrees.y = 180.0 # faces the player at the origin
	add_child(kite)
	kite.set_physics_process(false)
	if float(frame[2]) >= 0.0:
		kite.start_parry_tell(INF)
		kite.get_visual().set_pose(ScrapKiteVisual.Pose.SPREAD)
		kite.get_visual().set_harpoon_lit(true)
	_kites.append(kite)
	var label := Label3D.new()
	label.text = frame[0]
	label.position = at + Vector3(0.0, -2.1, 0.0)
	label.font_size = 48
	label.pixel_size = 0.0052
	label.outline_size = 16
	label.outline_modulate = Color("#141012")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)


func _build_stage() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#397d8a")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.82, 0.74, 0.68)
	environment.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 30.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)
	var floor_box := CSGBox3D.new()
	floor_box.size = Vector3(80.0, 1.0, 60.0)
	floor_box.position = Vector3(0.0, -0.5, -10.0)
	floor_box.use_collision = true
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#c1ac91")
	mat.roughness = 0.95
	floor_box.material = mat
	add_child(floor_box)
