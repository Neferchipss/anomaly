extends RefCounted
## Headless tests for #1150: `Events.rage_burst(pos, radius)` spawns the comic shockwave (via the
## RageBurstSpawner that player.tscn mounts) at `pos`, sized to the radius; it frees itself; at most 3 live;
## `reduce_flashing` drops the word and keeps the ring.

const PLAYER_SCENE_PATH := "res://player/player.tscn"
const SettingsScript := preload("res://ui/options/settings.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _live() -> Array[Node]:
	var out: Array[Node] = []
	for n: Node in _tree().get_nodes_in_group(RageBurstVfx.GROUP):
		if not n.is_queued_for_deletion():
			out.append(n)
	return out


func _setup() -> Node:
	var overlay: Node = RageBurstSpawner.new()
	_tree().root.add_child(overlay)
	await _tree().process_frame
	SettingsScript.shared().set_value(&"reduce_flashing", false)
	return overlay


func _teardown(overlay: Node) -> void:
	for n: Node in _live():
		n.queue_free()
	overlay.queue_free()
	SettingsScript.shared().set_value(&"reduce_flashing", false)


func test_burst_spawns_at_position_scaled_to_radius() -> void:
	var overlay: Node = await _setup()
	var at := Vector3(3.0, 1.0, -4.0)
	Events.rage_burst.emit(at, 8.0)
	var live: Array[Node] = _live()
	if live.size() != 1:
		fail("one shockwave expected, got %d" % live.size())
	else:
		var fx := live[0] as RageBurstVfx
		if not fx.global_position.is_equal_approx(at):
			fail("shockwave must spawn at the Burst centre, got %s" % fx.global_position)
		if not is_equal_approx(fx.radius_m, 8.0):
			fail("radius should be 8, got %s" % fx.radius_m)
		var ring := fx.get_node_or_null(^"Ring") as MeshInstance3D
		if ring == null:
			fail("no Ring layer")
		elif not is_equal_approx(ring.scale.x * RageBurstVfx.RING_EDGE * 0.5, 8.0):
			fail("ring must end on the radius, edge at %s" % (ring.scale.x * RageBurstVfx.RING_EDGE * 0.5))
	Events.rage_burst.emit(at, 10.0)
	for n: Node in _live():
		if is_equal_approx((n as RageBurstVfx).radius_m, 10.0):
			var ring10 := n.get_node(^"Ring") as MeshInstance3D
			if not is_equal_approx(ring10.scale.x * RageBurstVfx.RING_EDGE * 0.5, 10.0):
				fail("Aftershock ring must reach 10 m")
			_teardown(overlay)
			return
	fail("no 10 m shockwave (Aftershock)")
	_teardown(overlay)


func test_burst_frees_itself_within_1_5_s() -> void:
	var overlay: Node = await _setup()
	Events.rage_burst.emit(Vector3.ZERO, 8.0)
	var fx := _live()[0] as RageBurstVfx
	fx.step(1.5)
	if not fx.is_queued_for_deletion():
		fail("shockwave must free itself within 1.5 s")
	_teardown(overlay)


func test_never_more_than_three_live() -> void:
	var overlay: Node = await _setup()
	for i: int in 6:
		Events.rage_burst.emit(Vector3(float(i), 0.0, 0.0), 8.0)
	if _live().size() > 3:
		fail("at most 3 shockwaves may be live, got %d" % _live().size())
	_teardown(overlay)


func test_reduce_flashing_drops_the_word_and_keeps_the_ring() -> void:
	var overlay: Node = await _setup()
	Events.rage_burst.emit(Vector3.ZERO, 8.0)
	var normal := _live()[0] as RageBurstVfx
	if normal.get_node_or_null(^"Word") == null:
		fail("the word flash must exist when reduce_flashing is off")
	normal.queue_free()
	SettingsScript.shared().set_value(&"reduce_flashing", true)
	Events.rage_burst.emit(Vector3.ZERO, 8.0)
	for n: Node in _live():
		if n != normal:
			if n.get_node_or_null(^"Word") != null:
				fail("reduce_flashing must drop the word")
			if n.get_node_or_null(^"Ring") == null:
				fail("reduce_flashing must keep the ring")
	_teardown(overlay)


func test_player_scene_mounts_the_spawner() -> void:
	var state := (load(PLAYER_SCENE_PATH) as PackedScene).get_state()
	var found := false
	for i: int in state.get_node_count():
		for p: int in state.get_node_property_count(i):
			if state.get_node_property_name(i, p) == &"script":
				var sc := state.get_node_property_value(i, p) as Script
				if sc != null and sc.resource_path == "res://vfx/rage/rage_burst_spawner.gd":
					found = true
	if not found:
		fail("player.tscn must mount RageBurstSpawner, or the Burst has no shockwave in the game")
