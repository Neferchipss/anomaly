extends Node3D
## Proof for #1323: a Claw, Pouncer, Kite and Herald in a row at `distance_m` from the camera at the
## origin, spaced so the framing is the same at 5 m and 20 m. `distance_m` 0 builds nothing (the
## capture's base scene). The enemies are frozen (process disabled), only their meshes draw.

@export var distance_m: float = 5.0

const SCENES: Array[String] = [
	"res://enemies/herald/herald.tscn",
	"res://enemies/jackal_claw/jackal_claw.tscn",
	"res://enemies/jackal_pouncer/jackal_pouncer.tscn",
	"res://enemies/scrap_kite/scrap_kite.tscn",
]
const FLOOR_Y := -1.6


func _ready() -> void:
	if distance_m <= 0.0:
		return
	# A Herald rejects itself while another is alive; the previous shot's (freed at end of frame) must not count.
	for old: Node in get_tree().get_nodes_in_group(&"herald"):
		if not is_ancestor_of(old):
			old.remove_from_group(&"herald")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.32, 0.30, 0.34)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.75)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	sun.light_energy = 0.8
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	floor_mesh.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.22, 0.2, 0.2)
	floor_mesh.material_override = floor_mat
	floor_mesh.position = Vector3(0, FLOOR_Y, 0)
	add_child(floor_mesh)
	# Four across a 50 degree slice of the view at any distance.
	for i: int in SCENES.size():
		var enemy := (load(SCENES[i]) as PackedScene).instantiate() as Node3D
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		enemy.position = Vector3((float(i) - 1.5) * 0.28 * distance_m, FLOOR_Y, -distance_m)
		if i == 3:
			enemy.position.y = FLOOR_Y + 1.8
		add_child(enemy)
