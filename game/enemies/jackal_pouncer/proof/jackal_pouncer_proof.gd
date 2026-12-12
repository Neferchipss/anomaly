extends Node3D
## Proof stage for Jackal Pouncer (#150).
## x = 0: three live Pouncers circling a player marker (leaps held off).
## x = 40: crouch tell beside an idle Pouncer and a Jackal Claw (silhouette check).
## x = 80: a bottle burst mid-leap, with the blast held at one moment.

const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const PouncerScript := preload("res://enemies/jackal_pouncer/jackal_pouncer.gd")
const BurstScript := preload("res://enemies/jackal_pouncer/pouncer_burst.gd")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")

var _posed: Array[JackalPouncerVisual] = []


func _ready() -> void:
	_build_stage()
	_build_orbit()
	_build_crouch()
	_build_burst()
	_build_burst_strip()


func _process(delta: float) -> void:
	for visual: JackalPouncerVisual in _posed:
		visual.update_pose(delta, 0.0)


func _build_orbit() -> void:
	var player := Node3D.new()
	add_child(player)
	var marker := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.4
	cylinder.bottom_radius = 0.4
	cylinder.height = 1.7
	marker.mesh = cylinder
	marker.position.y = 0.85
	marker.material_override = _mat(Color("#383d47"))
	player.add_child(marker)
	for radius: float in [Tune.data.pouncer_orbit_min_m, Tune.data.pouncer_orbit_max_m]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius - 0.05
		torus.outer_radius = radius + 0.05
		torus.rings = 96
		ring.mesh = torus
		ring.material_override = _mat(Color("#73644f"))
		player.add_child(ring)
	for at: Vector3 in [Vector3(0.0, 0.0, -10.0), Vector3(8.6, 0.0, -5.0), Vector3(-8.6, 0.0, -5.0)]:
		var pouncer: PouncerScript = PouncerScene.instantiate()
		pouncer.position = at
		add_child(pouncer)
		pouncer.set_target(player)
		pouncer.set("_cooldown_left", 1000.0)


func _build_crouch() -> void:
	var crouching := _staged(Vector3(40.0, 0.0, 0.0), 170.0)
	crouching.start_parry_tell(INF)
	var visual := crouching.get_node(^"VisualRoot") as JackalPouncerVisual
	visual.set_crouch(true, 1.0)
	_posed.append(visual)
	var idle := _staged(Vector3(37.9, 0.0, 0.0), 155.0)
	_posed.append(idle.get_node(^"VisualRoot") as JackalPouncerVisual)
	_claw(Vector3(42.4, 0.0, 0.0), 195.0)


func _build_burst() -> void:
	# Left: the bottle has just burst and it corkscrews away. Right: the explosion among Claws.
	var pouncer := _staged(Vector3(77.3, 1.0, 0.0), 205.0)
	var visual := pouncer.get_node(^"VisualRoot") as JackalPouncerVisual
	visual.set_leaping(true)
	visual.update_pose(0.016, 0.0)
	visual.burst_bottle(&"bottle_right")
	visual.rotation_degrees = Vector3(10.0, 0.0, 28.0)
	var burst: BurstScript = BurstScript.new()
	burst.radius_m = Tune.data.pouncer_explosion_radius_m
	burst.bottle_flight_s = 0.4
	burst.frozen_progress = 0.45
	burst.position = Vector3(82.2, 1.7, -0.8)
	add_child(burst)
	_claw(Vector3(80.4, 0.0, -0.2), 170.0)
	_claw(Vector3(84.0, 0.0, -0.2), 190.0)
	_label("1. BOTTLE BURSTS: CORKSCREW", Vector3(77.4, 4.1, 0.0))
	_label("2. EXPLODES (3 m, ENEMIES ONLY)", Vector3(82.4, 4.7, 0.0))


## Four held moments of the burst for the #1175 proof strip, 8 m apart from x = 120.
func _build_burst_strip() -> void:
	var names: Array[String] = ["1. CORKSCREW", "2. FLASH", "3. DUST", "4. FADE"]
	var moments: Array[float] = [0.22, 0.45, 0.62, 0.9]
	for i: int in 4:
		var burst: BurstScript = BurstScript.new()
		burst.radius_m = Tune.data.pouncer_explosion_radius_m
		burst.bottle_flight_s = 0.4
		burst.frozen_progress = moments[i]
		burst.position = Vector3(120.0 + 8.0 * float(i), 1.5, 0.0)
		add_child(burst)
		_label(names[i], Vector3(120.0 + 8.0 * float(i), 3.5, 0.0))


func _label(text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.font_size = 56
	label.pixel_size = 0.0052
	label.outline_size = 16
	label.outline_modulate = Color("#141012")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)


func _claw(at: Vector3, yaw_deg: float) -> void:
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	claw.position = at
	claw.rotation_degrees.y = yaw_deg
	add_child(claw)


func _staged(at: Vector3, yaw_deg: float) -> PouncerScript:
	var pouncer: PouncerScript = PouncerScene.instantiate()
	pouncer.ai_enabled = false
	pouncer.position = at
	pouncer.rotation_degrees.y = yaw_deg
	add_child(pouncer)
	pouncer.set_physics_process(false)
	return pouncer


func _build_stage() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#d96743")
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
	floor_box.size = Vector3(200.0, 1.0, 60.0)
	floor_box.position = Vector3(60.0, -0.5, 0.0)
	floor_box.use_collision = true
	floor_box.material = _mat(Color("#c1ac91"))
	add_child(floor_box)


func _mat(colour: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.95
	return mat
