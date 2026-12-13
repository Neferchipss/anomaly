extends RefCounted
## #726: a grapple press with nothing to hook clacks, flicks the rope and says why.

const PLAYER_SCENE := preload("res://player/player.tscn")
const GRAPPLE_POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const PROMPT_SCENE := preload("res://ui/hud/grapple_prompt.tscn")

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _camera: Camera3D
var _grapple: Node
var _reasons: Array[StringName] = []
var _saved_cd: float = 2.0


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_hook_clacks_and_flicks_without_touching_the_player() -> void:
	await _setup()
	_press()
	await _ticks(2)
	_check(_reasons.size() == 1, "press_failed did not fire once, got %d" % _reasons.size())
	# the clack lasts 60 ms of real time, which a slow machine can spend in these two ticks; its player exists only once it has played
	_check(_grapple._clack_player != null, "no clack played")
	_check(is_equal_approx(_grapple._clack_player.volume_db, -12.0), "clack is not -12 dB")
	_check(_grapple.is_flicking(), "no rope flick")
	_check(not _player.motion_locked, "flick locked the player")
	_check(not _grapple.is_pulling(), "flick started a pull")
	var clack: AudioStream = _grapple._clack_player.stream
	_check(clack is AudioStreamOggVorbis and clack.resource_path.ends_with("sfx_weapon_dry_fire_01.ogg"),
			"clack is not the recorded dry-fire take")
	await _ticks(12)
	_check(not _grapple.is_flicking(), "flick did not retract in 0.12 s")
	_teardown()


func test_reasons_and_chip() -> void:
	await _setup()
	var far: Node3D = _add_point(Vector3(0.0, 1.7, -30.0))
	await _ticks(3)
	_press()
	await _ticks(2)
	_check(not _reasons.is_empty() and _reasons.back() == &"too_far",
			"30 m hook gave %s" % str(_reasons))
	far.free()
	await _ticks(3)

	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10.0, 10.0, 0.5)
	col.shape = box
	wall.add_child(col)
	wall.position = Vector3(0.0, 1.7, -6.0)
	_world.add_child(wall)
	var behind: Node3D = _add_point(Vector3(0.0, 1.7, -14.0))
	await _ticks(3)
	_press()
	await _ticks(2)
	_check(not _reasons.is_empty() and _reasons.back() == &"blocked",
			"hook behind a wall gave %s" % str(_reasons))
	await _ticks(10) # let the buffered press expire while the wall still stands
	wall.free()
	await _ticks(3)

	behind.position = Vector3(0.0, 1.7, -12.0)
	await _ticks(3)
	_check(_grapple.try_grapple(), "pull did not start on a clear hook")
	_grapple.cut_rope()
	await _ticks(3)
	var n: int = _reasons.size()
	_press()
	await _ticks(2)
	_check(_reasons.size() > n and _reasons.back() == &"locked",
			"locked hook gave %s" % str(_reasons))

	var prompt: Control = PROMPT_SCENE.instantiate()
	_world.add_child(prompt)
	await _ticks(2)
	prompt.show_failure(&"locked")
	_check(prompt.get_chip_text() == "RELOADING", "locked chip text was '%s'" % prompt.get_chip_text())
	prompt.show_failure(&"too_far")
	_check(prompt.get_chip_text() == "TOO FAR", "too_far chip text")
	prompt.show_failure(&"blocked")
	_check(prompt.get_chip_text() == "BLOCKED", "blocked chip text")
	await _ticks(30)
	_check(prompt.get_chip_text() == "BLOCKED" and prompt.visible, "chip hid before 0.6 s")
	await _ticks(12)
	_check(prompt.get_chip_text() == "" and not prompt.visible, "chip did not hide after 0.6 s")
	_teardown()


func test_stray_press_does_not_buffer() -> void:
	await _setup()
	_press()
	await _ticks(2)
	_check(_grapple._buffer_left <= 0.0, "buffer started with no hook near the cone")
	# a hook 45 degrees off to the side enters the cone 0.1 s later: must not fire
	var pt: Node3D = _add_point(Vector3(-10.0, 1.7, -10.0))
	await _ticks(6)
	pt.position = Vector3(0.0, 1.7, -10.0)
	await _ticks(6)
	_check(not _grapple.is_pulling(), "stray press fired late at a hook entering the cone")
	_teardown()


func test_valid_press_still_pulls() -> void:
	await _setup()
	_add_point(Vector3(0.0, 1.7, -12.0))
	await _ticks(3)
	_press()
	await _ticks(3)
	_check(_grapple.is_pulling(), "valid press did not start a pull")
	_check(_reasons.is_empty(), "valid press reported a failure")
	_teardown()


func test_locked_grapple_press_does_nothing() -> void:
	await _setup()
	(_player.get_node(^"ToolUnlocks") as ToolUnlocks).start_with([])
	_add_point(Vector3(0.0, 1.7, -30.0))
	await _ticks(3)
	_press()
	await _ticks(2)
	_check(_reasons.is_empty(), "locked grapple emitted press_failed %s" % str(_reasons))
	_check(not _grapple.is_clack_playing(), "locked grapple played the clack")
	_check(not _grapple.is_flicking(), "locked grapple flicked the rope")
	_check(_grapple._buffer_left <= 0.0, "locked grapple buffered the press")
	_teardown()


func test_real_failed_press_shows_the_chip() -> void:
	await _setup()
	var prompt: Control = PROMPT_SCENE.instantiate()
	_world.add_child(prompt)
	_add_point(Vector3(0.0, 1.7, -30.0))
	await _ticks(3)
	# The prompt hooks up to the grapple in _process; a slow machine can run these ticks without drawing once.
	await (Engine.get_main_loop() as SceneTree).process_frame
	await (Engine.get_main_loop() as SceneTree).process_frame
	await _ticks(1)
	_press()
	await _ticks(2)
	_check(prompt.visible and prompt.get_chip_text() == "TOO FAR",
			"a real failed press did not reach the prompt, chip '%s'" % prompt.get_chip_text())
	_teardown()


func _press() -> void:
	Input.action_press(&"grapple")
	var tree := Engine.get_main_loop() as SceneTree
	tree.physics_frame.connect(func() -> void: Input.action_release(&"grapple"),
			CONNECT_ONE_SHOT | CONNECT_DEFERRED)


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_saved_cd = Tune.data.grapple_same_point_cooldown_s
	_reasons.clear()
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(200.0, 1.0, 200.0)
	floor_col.shape = floor_box
	floor_body.add_child(floor_col)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(floor_body)
	_player = PLAYER_SCENE.instantiate() as Player
	_world.add_child(_player)
	tree.root.add_child(_world)
	_camera = _player.get_node(^"Camera") as Camera3D
	_grapple = _player.get_node(^"Abilities/Grapple")
	_grapple.press_failed.connect(func(r: StringName) -> void: _reasons.append(r))
	await _ticks(3)


func _teardown() -> void:
	Input.action_release(&"grapple")
	Tune.data.grapple_same_point_cooldown_s = _saved_cd
	_world.get_parent().remove_child(_world)
	_world.free()


func _add_point(pos: Vector3) -> Node3D:
	var pt: Node3D = GRAPPLE_POINT_SCENE.instantiate() as Node3D
	pt.position = pos
	_world.add_child(pt)
	return pt


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
