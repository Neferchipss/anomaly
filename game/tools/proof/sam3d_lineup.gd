extends Node3D
## Proof scene for #900 (set batch2 for #927's twelve): the fourteen SAM 3D props in two rows with a 1.8 m capsule for scale,
## under the same sun, sky and ambient as the other art lineups. The ink outline is each scene's
## own inverted-hull pass (what level props use).

const DIR := "res://art/props/sam3d/"
## [row z, [[scene name, x], ...]]
const ROWS := [
	[1.2, [["padlock", -4.0], ["jerry_can", -3.0], ["toolbox", -2.0], ["field_radio", -1.0],
		["oil_lantern", 0.0], ["ammo_crate", 1.3], ["sandbags", 3.0]]],
	[-1.8, [["furnace_vent", -5.6], ["gas_cylinders", -3.1], ["cable_spool", -1.4],
		["scrap_pile", 0.4], ["tyre_stack", 2.2], ["pallet_stack", 3.9], ["wheelbarrow", 5.4]]],
]
## #927: the twelve batch-2 props, two rows of six.
const ROWS_BATCH2 := [
	[1.4, [["hatch", -4.6], ["grapple_anchor", -3.1], ["sealed_vent", -1.9], ["searchlight", -0.6],
		["barrel", 0.7], ["car_battery", 1.7]]],
	[-1.8, [["road_barrier", -5.0], ["water_tank", -2.8], ["fuel_pump", -0.9], ["generator", 0.5],
		["crate_stack", 2.2], ["tarp_bundle", 4.0]]],
]
@export var batch2 := false


func _ready() -> void:
	for row: Array in (ROWS_BATCH2 if batch2 else ROWS):
		for entry: Array in row[1]:
			var prop := (load(DIR + entry[0] + ".tscn") as PackedScene).instantiate() as Node3D
			prop.position = Vector3(entry[1], 0.0, row[0])
			prop.rotation_degrees.y = 25.0
			add_child(prop)

	var capsule := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.3
	mesh.height = 1.8
	capsule.mesh = mesh
	capsule.position = Vector3(3.0 if batch2 else 4.0, 0.9, 2.6)
	add_child(capsule)

	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.35, 0.49, 0.54)
	sky_material.sky_horizon_color = Color(0.85, 0.4, 0.26)
	sky_material.ground_horizon_color = Color(0.85, 0.4, 0.26)
	sky_material.ground_bottom_color = Color(0.43, 0.45, 0.46)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_material
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.84, 0.76, 0.68)
	env.ambient_light_energy = 0.52
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -25.0, 0.0)
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

	var floor_box := CSGBox3D.new()
	floor_box.size = Vector3(40.0, 0.5, 40.0)
	floor_box.position.y = -0.25
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.68, 0.6, 0.5)
	floor_box.material = floor_material
	add_child(floor_box)
