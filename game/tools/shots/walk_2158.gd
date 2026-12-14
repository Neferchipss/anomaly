extends SceneTree
## #2158: writes the reveal-walk shot spec (one picture every STEP_M along the Level 5 route, plus the hooks).
## godot --headless --path game -s res://tools/shots/walk_2158.gd -- --tag=before

const STEP_M := 9.0
const EYE_M := 1.7
## World-space route: Intake, Foundry entry and exit (its surfaces are #2125), Spine Catwalk, boss hall door.
const ROUTE: Array[Vector3] = [
	Vector3(0, 0, -2), Vector3(0, 0, -38), Vector3(0, -10, -120), Vector3(0, -10, -150), Vector3(0, -16, -200),
	Vector3(0, -16, -222), Vector3(0, -17, -231), Vector3(0, -22, -244), Vector3(0, -22, -264),
	Vector3(-15, -22, -276), Vector3(-15, -22, -290), Vector3(-15, -22, -320), Vector3(-15, -16, -380),
	Vector3(-15, -16, -412), Vector3(-15, -8, -476), Vector3(-15, -8, -512), Vector3(-15, -8, -534),
]
const HALL := Vector3(-15, -14.5, -564.8)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var tag := "before"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			tag = a.substr(6)
	var level := (load("res://levels/level5/level_5.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(level)
	for i: int in range(6):
		await physics_frame
	var shots: Array = []
	var carry := 0.0
	for i: int in range(ROUTE.size() - 1):
		var a: Vector3 = ROUTE[i]
		var b: Vector3 = ROUTE[i + 1]
		var length: float = a.distance_to(b)
		var d := carry
		while d < length:
			var p: Vector3 = a.lerp(b, d / length)
			var ahead: Vector3 = (b - a).normalized()
			var feet: Vector3 = _floor(level, p)
			shots.append(_shot("w%02d" % shots.size(), feet + Vector3.UP * EYE_M, feet + ahead * 10.0 + Vector3.UP * EYE_M))
			d += STEP_M
		carry = d - length
	# The boss hall: round the floor ring, looking at the Heart and out at the wall.
	for k: int in range(8):
		var ang: float = TAU * float(k) / 8.0 + TAU / 16.0
		var rim := Vector3(sin(ang), 0, cos(ang))
		var feet: Vector3 = _floor(level, HALL + rim * 18.0 + Vector3.UP * 2.0)
		shots.append(_shot("ring%d_in" % k, feet + Vector3.UP * EYE_M, HALL + Vector3.UP * 5.0))
		shots.append(_shot("ring%d_out" % k, feet + Vector3.UP * EYE_M, HALL + rim * 30.0 + Vector3.UP * 6.0))
	# Every hook, seen from a little short of it at player height.
	var n := 0
	for hook: Node in get_nodes_in_group(&"grapple_point"):
		var h: Vector3 = (hook as Node3D).global_position
		var back := Vector3(0, 0, 12)
		if h.z < -530.0:
			back = -Vector3(h.x - HALL.x, 0, h.z - HALL.z).normalized() * 14.0
		var feet: Vector3 = _floor(level, h + back)
		shots.append(_shot("hook%02d" % n, feet + Vector3.UP * EYE_M, h))
		n += 1
	# The Heart from the door side in each of the three phases.
	for phase: int in [1, 2, 3]:
		var view: Vector3 = _floor(level, HALL + Vector3(6.0, 2.0, 17.0))
		var shot: Dictionary = _shot("phase%d" % phase, view + Vector3.UP * EYE_M, HALL + Vector3.UP * 5.0)
		shot["phase"] = phase
		shot["settle_frames"] = 90
		shots.append(shot)
	var spec := {
		"scene": "res://levels/level5/level_5.tscn", "output_dir": "res://proof_out/%s" % tag,
		"width": 1920, "height": 1080, "default_settle_frames": 10, "initial_settle_frames": 40, "shots": shots,
	}
	var f := FileAccess.open("res://tools/shots/task-2158-%s.json" % tag, FileAccess.WRITE)
	f.store_string(JSON.stringify(spec, " "))
	f.close()
	print("shots: %d hooks: %d" % [shots.size(), n])
	quit()


func _floor(level: Node3D, p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 30.0)
	var hit: Dictionary = level.get_world_3d().direct_space_state.intersect_ray(q)
	return p if hit.is_empty() else hit["position"] as Vector3


func _shot(shot_name: String, pos: Vector3, look: Vector3) -> Dictionary:
	return {"name": shot_name, "position": [pos.x, pos.y, pos.z], "look_at": [look.x, look.y, look.z]}
