extends Node3D
## Proof stage for the Scrap Kite (#374), a test arena with a player marker.
## x = 0: three Kites circling 6-12 m up and out, with the orbit band drawn on the floor.
## x = 40: the wing-spread tell (flat wings, lit cyan head, glint) beside a drifting Kite, and a
##         harpoon in flight.
## x = 80: the crash: a core-killed Kite corkscrewing down with its shadow disc, over Claws that
##         the junk burst is about to hit.

const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const HarpoonScene := preload("res://enemies/scrap_kite/kite_harpoon.tscn")
const BurstScript := preload("res://enemies/jackal_pouncer/pouncer_burst.gd")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")

var _posed: Array[ScrapKite] = []


func _ready() -> void:
	_build_stage()
	_build_orbit()
	_build_tell()
	_build_crash()


func _process(delta: float) -> void:
	for kite: ScrapKite in _posed:
		kite.get_visual().update_pose(delta, 0.0)


func _build_orbit() -> void:
	var player := _marker(Vector3.ZERO)
	for radius: float in [Tune.data.kite_orbit_min_m, Tune.data.kite_orbit_max_m]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius - 0.05
		torus.outer_radius = radius + 0.05
		torus.rings = 96
		ring.mesh = torus
		ring.position.y = 0.03
		ring.material_override = _mat(Color("#73644f"))
		player.add_child(ring)
	_staged(Vector3(-9.0, 7.0, -5.0), 40.0)
	_staged(Vector3(7.0, 9.5, -8.5), -30.0)
	_staged(Vector3(10.0, 6.4, 4.0), -120.0)
	_label("ORBIT: 6-12 m UP, 6-12 m OUT", Vector3(0.0, 13.0, -4.0))


func _build_tell() -> void:
	var player := _marker(Vector3(40.0, 0.0, 6.0))
	var tell_kite := _staged(Vector3(40.0, 2.7, 0.0), 0.0)
	tell_kite.start_parry_tell(INF)
	tell_kite.get_visual().set_pose(ScrapKiteVisual.Pose.SPREAD)
	tell_kite.get_visual().set_harpoon_lit(true)
	tell_kite.get_visual().set_draw_back(1.0)
	_staged(Vector3(44.5, 3.2, -2.0), -50.0)
	var harpoon: Node3D = HarpoonScene.instantiate()
	add_child(harpoon)
	harpoon.call(&"fire", tell_kite, Vector3(41.8, 1.9, 2.4), player, Tune.data.kite_harpoon_speed)
	harpoon.set_physics_process(false)
	_label("1. WINGS FLAT + CYAN HEAD (0.9 s)", Vector3(40.0, 4.9, 0.0))
	_label("2. SLOW HARPOON: PARRY IT", Vector3(42.4, 0.9, 2.4))


func _build_crash() -> void:
	var falling := _staged(Vector3(77.5, 3.6, 0.0), 20.0)
	var visual: ScrapKiteVisual = falling.get_visual()
	visual.set_pose(ScrapKiteVisual.Pose.CRASH)
	visual.burst_core()
	falling.call(&"_show_shadow")
	_claw(Vector3(81.0, 0.0, -0.4), 190.0)
	_claw(Vector3(83.0, 0.0, 0.5), 160.0)
	var burst: BurstScript = BurstScript.new()
	burst.radius_m = Tune.data.kite_crash_radius_m
	burst.frozen_progress = 0.4
	burst.position = Vector3(82.0, 1.6, 0.0)
	add_child(burst)
	_label("1. CORE BURSTS: IT FALLS", Vector3(77.5, 6.1, 0.0))
	_label("2. CRASH HURTS ENEMIES, NOT YOU", Vector3(82.0, 4.9, 0.0))


func _staged(at: Vector3, yaw_deg: float) -> ScrapKite:
	var kite: ScrapKite = KiteScene.instantiate()
	kite.ai_enabled = false
	kite.position = at
	kite.rotation_degrees.y = yaw_deg
	add_child(kite)
	kite.set_physics_process(false)
	_posed.append(kite)
	return kite


func _marker(at: Vector3) -> Node3D:
	var player := Node3D.new()
	player.position = at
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
	return player


func _claw(at: Vector3, yaw_deg: float) -> void:
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	claw.position = at
	claw.rotation_degrees.y = yaw_deg
	add_child(claw)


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
	floor_box.size = Vector3(160.0, 1.0, 60.0)
	floor_box.position = Vector3(40.0, -0.5, 0.0)
	floor_box.use_collision = true
	floor_box.material = _mat(Color("#c1ac91"))
	add_child(floor_box)


func _mat(colour: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.95
	return mat
