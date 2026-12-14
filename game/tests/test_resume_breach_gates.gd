extends RefCounted
## #2363: CONTINUE loads a finished arena with `Arena.restore_cleared()`, which emits only `arena_cleared`.
## The gates a finished fight blew open (they open on `wave_started`) must be open then too.

const BASIN := "res://levels/level1/l1_a2_windmill_basin.tscn"
const PLAZA := "res://levels/level3/l3_a2_overpass_plaza.tscn"
const YARD := "res://levels/level4/l4_a2_killing_yard.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_windmill_basin_breach_is_open_after_resume() -> void:
	await _check_shutter(BASIN, ^"NorthBreachShutter")


func test_overpass_plaza_tunnel_is_open_after_resume() -> void:
	await _check_shutter(PLAZA, ^"NorthTunnelShutter")


func test_killing_yard_bunker_is_open_after_resume() -> void:
	var scene: Node3D = await _load(YARD)
	var opened: Array[int] = [0]
	scene.connect(&"bunker_opened", func() -> void: opened[0] += 1)
	var roof: Node3D = scene.get_node(^"Geometry/AnnexProps/AnnexRoof")
	var pickup: Area3D = scene.get_node(^"PickupSpots/HealthSmall_AfterWave3")
	scene.get_node(^"Arena").call(&"restore_cleared")
	for n: String in ["BunkerNorthShutter", "BunkerSouthShutter"]:
		if not bool(scene.get_node(n).call(&"is_fully_open")):
			fail("%s should be open after resume" % n)
	if roof.visible:
		fail("the bunker roof slab should be hidden after resume")
	if not pickup.visible or pickup.process_mode == Node.PROCESS_MODE_DISABLED:
		fail("the wave 3 health pickup should be shown after resume")
	if opened[0] != 1:
		fail("expected the bunker to open once, got %d" % opened[0])
	await _free(scene)


## The fight's own clear must not open the bunker a second time, or bring back a wave 3 pickup already taken.
func test_killing_yard_normal_clear_replays_nothing() -> void:
	var scene: Node3D = await _load(YARD)
	var arena: Node = scene.get_node(^"Arena")
	var id: StringName = arena.call(&"resolved_arena_id")
	var pickup: Area3D = scene.get_node(^"PickupSpots/HealthSmall_AfterWave3")
	Events.wave_started.emit(id, 3)
	Events.wave_started.emit(id, 4)
	pickup.visible = false
	var opened: Array[int] = [0]
	scene.connect(&"bunker_opened", func() -> void: opened[0] += 1)
	Events.arena_cleared.emit(id)
	if opened[0] != 0:
		fail("a normal clear must not emit bunker_opened again")
	if pickup.visible:
		fail("a normal clear must not show a taken pickup again")
	await _free(scene)


func _check_shutter(path: String, shutter_path: NodePath) -> void:
	var scene: Node3D = await _load(path)
	var shutter: Node = scene.get_node(shutter_path)
	if not bool(shutter.call(&"is_locked")):
		fail("%s should start closed" % shutter_path)
	# Another arena's clear changes nothing.
	Events.arena_cleared.emit(&"some_other_arena")
	if not bool(shutter.call(&"is_locked")):
		fail("%s must ignore another arena's clear" % shutter_path)
	scene.get_node(^"Arena").call(&"restore_cleared")
	if not bool(shutter.call(&"is_fully_open")):
		fail("%s should be open after resume" % shutter_path)
	if int(shutter.call(&"get_hiss_play_count")) != 0:
		fail("%s should open without the hiss on resume" % shutter_path)
	await _free(scene)


func _load(path: String) -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(path) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await tree.physics_frame
	return scene


func _free(scene: Node3D) -> void:
	scene.queue_free()
	await (Engine.get_main_loop() as SceneTree).physics_frame
