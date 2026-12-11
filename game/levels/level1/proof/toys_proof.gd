extends Node3D
## Proof scene for #1125. For Levels 2, 3 and 5: the level's first toy (taken from its real Ledger scene)
## standing, and a second copy of it knocked flat by a hit (`apply_damage`, the same call a shot makes).
## Level n sits at x = n * 100 on a bare floor, so the shots can look at one level at a time.

const LEDGERS: Array = [
	["res://levels/level2/l2_ledger.tscn", &"YardSign", 100.0],
	["res://levels/level3/l3_ledger_layer.tscn", &"ShantySign", 200.0],
	["res://levels/level5/l5_ledger_layer.tscn", &"IntakeSign", 300.0],
]


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.6, 0.65)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.72)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	add_child(sun)
	for entry: Array in LEDGERS:
		var ledger: Node = (load(entry[0]) as PackedScene).instantiate()
		var source: Node3D = ledger.get_node("Toys/" + String(entry[1])) as Node3D
		var standing: Node3D = source.duplicate() as Node3D
		var flat: Node3D = source.duplicate() as Node3D
		ledger.free()
		var x: float = entry[2]
		var floor_mesh := MeshInstance3D.new()
		var plane := BoxMesh.new()
		plane.size = Vector3(30, 0.2, 30)
		floor_mesh.mesh = plane
		floor_mesh.position = Vector3(x, -0.1, 0)
		add_child(floor_mesh)
		add_child(standing)
		add_child(flat)
		standing.position = Vector3(x, 0, 0)
		flat.position = Vector3(x + 3.0, 0, 0)
		# the shot: the same call a bullet makes; it falls, lies 1.6 s, then rises
		flat.call(&"apply_damage", 10.0, null)
