extends Node3D
## Proof (#955): frame cost of 12 rigged Claws on screen, vsync off. Prints the mean frame time with
## the poses frozen, animating, and animating with the mane simulators, splits the time spent in
## `update_pose` (animation tree) from the rest (skinning, mane), then quits. Run windowed: godot --path game res://enemies/jackal_claw/proof/claw_perf_proof.tscn

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const WARMUP := 120
const FRAMES := 1500
const ROUNDS := 4
const MODES: Array[String] = ["warm", "frozen", "animating", "animating+mane"]

var _visuals: Array[Node] = []
var _tree_usec: int = 0


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_window().size = Vector2i(1920, 1080)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50.0, 20.0, 0.0)
	add_child(light)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 1.7, 8.0)
	camera.fov = Tune.data.player_fov_deg
	add_child(camera)
	for i: int in 12:
		var claw: Node3D = ClawScene.instantiate()
		claw.set("ai_enabled", false)
		claw.position = Vector3(-4.5 + 1.8 * (i % 6), 0.0, -2.0 if i < 6 else 1.0)
		claw.rotation.y = PI
		add_child(claw)
		claw.set_physics_process(false)
		_visuals.append(claw.get_node(^"VisualRoot"))
	_run()


func _run() -> void:
	var total: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var tree_ms: Array[float] = [0.0, 0.0, 0.0, 0.0]
	for round_index: int in ROUNDS:
		for mode: int in MODES.size():
			for visual: Node in _visuals:
				(visual.call(&"get_skeleton") as Skeleton3D).get_node(^"Mane").set(&"active", false)
			await _frames(WARMUP, mode)
			_tree_usec = 0
			var start: int = Time.get_ticks_usec()
			await _frames(FRAMES, mode)
			total[mode] += float(Time.get_ticks_usec() - start) / 1000.0 / FRAMES
			tree_ms[mode] += float(_tree_usec) / 1000.0 / FRAMES
	for mode: int in range(1, MODES.size()):
		print("PERF %s: %.3f ms/frame, of it update_pose %.3f ms" % [MODES[mode], total[mode] / ROUNDS, tree_ms[mode] / ROUNDS])
	var skin: float = (total[2] - total[1] - tree_ms[2]) / ROUNDS
	var mane: float = (total[3] - total[2] - (tree_ms[3] - tree_ms[2])) / ROUNDS
	print("PERF 12 Claws: skinning %.3f ms + mane %.3f ms = %.3f ms (animation tree %.3f ms on top)" % [skin, mane, skin + mane, tree_ms[2] / ROUNDS])
	get_tree().quit()


func _frames(count: int, mode: int) -> void:
	for _i: int in count:
		if mode >= 2:
			var delta: float = get_process_delta_time()
			var start: int = Time.get_ticks_usec()
			for visual: Node in _visuals:
				visual.call(&"update_pose", delta, 1.0)
				if mode == 2:
					# The "no mane" mode: update_pose turns the nearest manes on, so switch them off again.
					(visual.call(&"get_skeleton") as Skeleton3D).get_node(^"Mane").set(&"active", false)
			_tree_usec += Time.get_ticks_usec() - start
		await get_tree().process_frame
