extends Node3D
## #1587 proof: three cover crates of arena "a" are smashed at frame 80 and an arena restart
## (Breakable.restore_arena, what Arena.reset_arena calls) puts them back at frame 160.

var _frame := 0
var _crates: Array[Breakable] = []


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.1, 0.1, 0.12)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	for i: int in 3:
		var crate := Breakable.new()
		crate.kind = "cover_crate"
		crate.arena_id = &"a"
		crate.position = Vector3(-2.5 + 2.5 * i, 0, 0)
		add_child(crate)
		_crates.append(crate)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 80:
		for crate: Breakable in _crates:
			crate.call(&"_break", null)
	elif _frame == 160:
		Breakable.restore_arena(get_tree(), &"a")
