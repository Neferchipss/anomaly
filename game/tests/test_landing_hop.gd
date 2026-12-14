extends RefCounted
## Headless tests for #2043 (D-009 a, c): a jump within 0.15 s of landing from a grapple pull, an early
## release or a satchel blast keeps all horizontal speed (capped at the grapple's top exit speed), once
## per pull or blast; the hop is grapple air; early-release landings fire Comet; the release hint.

const PLAYER_SCENE := preload("res://player/player.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const ProgressScript := preload("res://player/progress.gd")
const HINT_PATH := "user://landing_hop_hint_test.cfg"

## Proposal C's worked example: a 15 m pull arrives at 14.4 m/s.
const EXIT_MPS := 14.4

var _failed: Array[String] = []
var _world: Node3D
var _player: Player


func fail(msg: String) -> void:
	_failed.append(msg)


func test_jump_inside_the_window_keeps_all_speed_and_is_grapple_air() -> void:
	await _setup()
	await _fly_and_land(EXIT_MPS, &"grapple")
	await _ticks(5) # about 0.1 s after touchdown
	await _press_jump()
	_check(absf(_speed() - EXIT_MPS) < 0.05, "hop speed %.2f, expected %.2f" % [_speed(), EXIT_MPS])
	_check(_player.airborne_cause() == &"grapple", "hop air is %s, expected grapple" % _player.airborne_cause())
	await _until_grounded()
	_check(absf(_speed() - EXIT_MPS) < 0.8, "ground decay started during the hop: %.2f" % _speed())
	_teardown()


func test_window_is_0_15_s() -> void:
	await _setup()
	await _fly_and_land(EXIT_MPS, &"grapple")
	await _ticks(12) # about 0.2 s: too late
	await _press_jump()
	_check(_speed() < 13.0, "a late jump kept %.2f m/s" % _speed())
	_check(_player.airborne_cause() == &"jump", "a late jump is %s, expected jump" % _player.airborne_cause())
	_teardown()


func test_one_hop_per_pull_no_chaining() -> void:
	await _setup()
	await _fly_and_land(EXIT_MPS, &"grapple")
	await _press_jump()
	await _until_grounded()
	await _ticks(5)
	var before: float = _speed()
	await _press_jump()
	_check(_player.airborne_cause() == &"jump", "second hop is %s, expected a plain jump" % _player.airborne_cause())
	_check(_speed() <= before + 0.01 and _speed() < EXIT_MPS - 0.8,
			"the hop's landing gave speed back: %.2f (was %.2f)" % [_speed(), before])
	_teardown()


func test_hop_never_above_the_grapple_top_exit_speed() -> void:
	await _setup()
	var tune: Tuning = Tune.data
	var long_s: float = clampf(tune.grapple_pull_time_s * tune.grapple_range_m / tune.grapple_ref_distance_m,
			tune.grapple_min_pull_time_s, tune.grapple_max_pull_time_s)
	var cap: float = tune.grapple_exit_speed_scale * tune.grapple_arrival_speed_ratio * tune.grapple_range_m / long_s
	_check(absf(cap - 18.46) < 0.1, "top exit speed %.2f, the design says about 18.5" % cap)
	await _fly_and_land(25.0, &"grapple")
	await _press_jump()
	_check(absf(_speed() - cap) < 0.05, "hop speed %.2f, expected the cap %.2f" % [_speed(), cap])
	_teardown()


func test_satchel_blast_landing_hops_too() -> void:
	await _setup()
	await _fly_and_land(EXIT_MPS, &"blast")
	await _ticks(5)
	await _press_jump()
	_check(absf(_speed() - EXIT_MPS) < 0.05, "blast hop speed %.2f, expected %.2f" % [_speed(), EXIT_MPS])
	_check(_player.airborne_cause() == &"grapple", "blast hop air is %s" % _player.airborne_cause())
	_teardown()


func test_other_landings_give_no_hop() -> void:
	await _setup()
	await _fly_and_land(EXIT_MPS, &"other")
	await _ticks(5)
	await _press_jump()
	_check(_speed() < EXIT_MPS - 0.8, "a pad or fall landing kept %.2f m/s" % _speed())
	_teardown()


func test_a_wall_hit_is_not_given_back() -> void:
	await _setup()
	await _fly_and_land(EXIT_MPS, &"grapple")
	_box(Vector3(20.0, 4.0, 1.0), _player.global_position + Vector3(0.0, 2.0, -1.0))
	await _ticks(4)
	await _press_jump()
	_check(_speed() < 1.0, "the hop gave back %.2f m/s after running into a wall" % _speed())
	_teardown()


func test_real_early_release_hops_and_fires_comet() -> void:
	await _setup()
	Skills.set(&"_owned", {&"comet": true})
	var comet: Node = _player.get_node(^"Comet")
	var pt: Node3D = GRAPPLE_POINT_SCENE.instantiate() as Node3D
	pt.position = Vector3(0.0, 4.0, -15.0)
	_world.add_child(pt)
	var camera: Camera3D = _player.get_node(^"Camera") as Camera3D
	await _ticks(2)
	var to: Vector3 = (pt.global_position - camera.global_position).normalized()
	_player.rotation.y = atan2(-to.x, -to.z)
	camera.rotation.x = asin(clampf(to.y, -1.0, 1.0))
	var grapple: Node = _player.get_node(^"Abilities/Grapple")
	grapple.refresh_target()
	_check(grapple.try_grapple(), "try_grapple failed")
	await _ticks(18) # past the 0.15 s early-release minimum
	_check(grapple.is_pulling(), "pull ended before the release")
	await _press_jump()
	_check(not grapple.is_pulling(), "jump did not release the pull")
	await _until_grounded()
	_check(comet.cooldown_left_s > 0.0, "Comet did not fire on an early-release landing")
	var landing: float = _speed()
	await _press_jump()
	var expected: float = minf(landing, 18.46)
	_check(absf(_speed() - expected) < 0.6, "hop after release: %.2f, landed at %.2f" % [_speed(), landing])
	_check(_player.airborne_cause() == &"grapple", "hop after release is %s" % _player.airborne_cause())
	Skills.set(&"_owned", {})
	_teardown()


func test_first_skyline_node_shows_the_release_hint_once() -> void:
	DirAccess.remove_absolute(HINT_PATH)
	Skills.set(&"_owned", {})
	await _setup()
	var hint: Label = _player.find_child("ReleaseHint", true, false) as Label
	_check(hint != null, "the player has no release hint")
	if hint == null:
		_teardown()
		return
	hint.set(&"progress", ProgressScript.new(HINT_PATH))
	var had_grapple: Variant = Skills.get(&"_tools_given")
	Skills.set(&"_tools_given", {&"grapple": true})
	Skills.set(&"_owned", {&"deadeye": true}) # any non-Skyline node
	await _frames(3)
	_check(not hint.visible, "a non-Skyline node showed the hint")
	Skills.set(&"_owned", {&"hang_time": true})
	await _frames(3)
	_check(hint.visible, "buying a Skyline node showed no hint")
	_check(hint.text.to_lower().contains("jump mid-pull to release and rise"), "hint text: %s" % hint.text)
	hint.call(&"step", 3.5)
	_check(not hint.visible, "the hint stayed up after 3 s")
	await _frames(3)
	_check(not hint.visible, "the hint showed twice")
	_check(ProgressScript.new(HINT_PATH).has_shown_hint(&"release"), "the hint is not saved as shown")
	Skills.set(&"_owned", {})
	Skills.set(&"_tools_given", had_grapple)
	DirAccess.remove_absolute(HINT_PATH)
	_teardown()


## Launches at `speed` along -Z with no input, and waits for the touchdown.
func _fly_and_land(speed: float, cause: StringName) -> void:
	_player.launch(Vector3(0.0, 6.0, -speed), cause)
	await _ticks(3)
	await _until_grounded()


func _press_jump() -> void:
	Input.action_press(&"jump")
	await _ticks(2)
	Input.action_release(&"jump")


func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _until_grounded() -> void:
	var guard: int = 0
	while _player.airborne_cause() != &"ground" and guard < 900:
		await _ticks(1)
		guard += 1
	_check(guard < 900, "player never landed")


func _box(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	body.position = at
	_world.add_child(body)


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_box(Vector3(400.0, 1.0, 400.0), Vector3(0.0, -0.5, 0.0))
	_player = PLAYER_SCENE.instantiate() as Player
	_world.add_child(_player)
	tree.root.add_child(_world)
	await _ticks(5)


func _teardown() -> void:
	Input.action_release(&"jump")
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _frames(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.process_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
