extends Node
## Renders the busiest arena with its biggest wave standing in it into a viewport nobody sees, at the
## window's size, and times each preset (#2140). The arena's scripts, sound and UI are stripped, so nothing runs.

const SettingsScript := preload("res://ui/options/settings.gd")
const PickScript := preload("res://ui/options/quality_pick.gd")
## Worst 1 % frames and most draw calls in `tools/perf/report.md`.
const ARENA_PATH := "res://levels/level3/l3_a1_slanted_bazaar.tscn"
const EYE_HEIGHT := 1.7
const ROW := 6
const SPACING := 2.2
const FIRST_ROW_M := 6.0

var _view: SubViewport
var _arena_scene: PackedScene


## Loads the arena in the background, so the splash keeps moving. False when it could not.
func load_arena() -> bool:
	if ResourceLoader.load_threaded_request(ARENA_PATH) != OK:
		return false
	while ResourceLoader.load_threaded_get_status(ARENA_PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	if ResourceLoader.load_threaded_get_status(ARENA_PATH) != ResourceLoader.THREAD_LOAD_LOADED:
		return false
	_arena_scene = ResourceLoader.load_threaded_get(ARENA_PATH) as PackedScene
	return _arena_scene != null


## Call after `load_arena`. Returns the finished `quality_pick.gd`.
func run() -> RefCounted:
	var pick := PickScript.new()
	var started: int = Time.get_ticks_usec()
	build(_arena_scene)
	var applied: String = ""
	while not pick.done:
		if pick.preset != applied:
			applied = pick.preset
			apply_preset(applied)
		await get_tree().process_frame
		pick.feed(frame_ms(), (Time.get_ticks_usec() - started) / 1000.0)
	_view.queue_free()
	return pick


## The hidden viewport with the stand-in load.
func build(arena_scene: PackedScene) -> void:
	var root: Window = get_tree().root
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.size = root.size
	_view.msaa_3d = root.msaa_3d
	_view.screen_space_aa = root.screen_space_aa
	_view.scaling_3d_mode = root.scaling_3d_mode
	_view.scaling_3d_scale = root.scaling_3d_scale
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	RenderingServer.viewport_set_measure_render_time(_view.get_viewport_rid(), true)

	var level: Node = arena_scene.instantiate()
	var arena: Node = level if level.get(&"waves") != null else level.get_node_or_null(^"Arena")
	var wave: Array[PackedScene] = biggest_wave(arena.get(&"waves") if arena != null else [])
	var feet := Vector3.ZERO
	var forward := Vector3.FORWARD
	var checkpoint := level.get_node_or_null(^"Arena/CheckpointSpawn") as Node3D
	var spawns: Node = level.get_node_or_null(^"Arena/SpawnPoints")
	if checkpoint != null and spawns != null and spawns.get_child_count() > 0:
		feet = checkpoint.position
		# Into the arena: from the checkpoint towards the middle of the spawn points.
		var middle := Vector3.ZERO
		for marker: Node in spawns.get_children():
			middle += (marker as Node3D).position
		var ahead: Vector3 = middle / spawns.get_child_count() - checkpoint.position
		ahead.y = 0.0
		if ahead.length() > 0.1:
			forward = ahead.normalized()

	strip(level)
	_view.add_child(level)
	var camera := Camera3D.new()
	camera.fov = Tune.data.player_fov_deg
	_view.add_child(camera)
	var eye: Vector3 = feet + Vector3.UP * EYE_HEIGHT
	camera.look_at_from_position(eye, eye + forward)
	camera.make_current()

	var right: Vector3 = forward.cross(Vector3.UP).normalized()
	for i: int in range(wave.size()):
		var enemy := wave[i].instantiate() as Node3D
		if enemy == null:
			continue
		# As in the shader warm-up: enemies build their own models, so they keep their scripts but never run.
		enemy.set_meta(&"prewarm", true)
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		_view.add_child(enemy)
		if enemy.is_in_group(&"enemy"):
			enemy.remove_from_group(&"enemy")
		@warning_ignore("integer_division")
		var row: int = i / ROW
		var at: Vector3 = feet + forward * (FIRST_ROW_M + row * SPACING) \
				+ right * (i % ROW - (ROW - 1) * 0.5) * SPACING
		enemy.look_at_from_position(at, Vector3(feet.x, at.y, feet.z))


## One scene per enemy of the wave with the most enemies.
static func biggest_wave(waves: Array) -> Array[PackedScene]:
	var best: Array[PackedScene] = []
	for wave: Resource in waves:
		if wave == null:
			continue
		var found: Array[PackedScene] = []
		for entry: Resource in wave.get(&"spawns"):
			if entry != null and entry.call(&"is_valid"):
				for _i: int in range(int(entry.get(&"count"))):
					found.append(entry.get(&"enemy_scene"))
		if found.size() > best.size():
			best = found
	return best


## Removes every script, sound, timer, UI layer, animation driver and group, leaving only what is drawn.
static func strip(node: Node) -> void:
	for child: Node in node.get_children():
		if child is CanvasLayer or child is Control or child is Timer or child is AudioStreamPlayer \
				or child is AudioStreamPlayer2D or child is AudioStreamPlayer3D or child is AnimationMixer:
			node.remove_child(child)
			child.free()
		else:
			strip(child)
	node.set_script(null)
	for group: StringName in node.get_groups():
		node.remove_from_group(group)


## Puts the probe scene, and only it, on `preset` ("high" / "low").
func apply_preset(preset: String) -> void:
	# A throwaway, never saved: only the value the appliers read.
	var values := SettingsScript.new("")
	values.set(&"_values", {&"quality": preset})
	var todo: Array[Node] = [_view]
	while not todo.is_empty():
		var node: Node = todo.pop_back()
		if node is WorldEnvironment:
			var world := node as WorldEnvironment
			if world.compositor != null:
				if not world.has_meta(&"probe_copy"):
					world.set_meta(&"probe_copy", true)
					world.compositor = world.compositor.duplicate(true)
				values.apply_quality_to_compositor(world.compositor)
		elif node is Light3D:
			values.apply_quality_to(node as Light3D)
		else:
			values.apply_quality_to_vfx(node)
		todo.append_array(node.get_children())


## What the hidden frame cost, ms: the slower of the CPU and the GPU side. 0 when the driver gives no timing.
func frame_ms() -> float:
	var rid: RID = _view.get_viewport_rid()
	var gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(rid)
	if gpu <= 0.0:
		return 0.0
	return maxf(gpu, RenderingServer.viewport_get_measured_render_time_cpu(rid)
			+ RenderingServer.get_frame_setup_time_cpu())
