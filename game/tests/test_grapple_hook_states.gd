extends RefCounted
## Headless tests for the hook looks and the crosshair brackets (#725).

const PLAYER_SCENE := preload("res://player/player.tscn")
const POINT_SCENE := preload("res://levels/props/grapple_point.tscn")
const HUD_SCENE := preload("res://ui/hud/hud.tscn")
const EYE := Vector3(0.0, 1.7, 0.0)

var _failed: Array[String] = []
var _world: Node3D
var _player: Player
var _camera: Camera3D
var _grapple: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_target_in_range_and_out_of_range_looks() -> void:
	_setup()
	var aimed: Node3D = _add_point(_at(0.0, 10.0))
	var off_cone: Node3D = _add_point(_at(20.0, 10.0))
	var far: Node3D = _add_point(_at(-20.0, 30.0))
	var very_far: Node3D = _add_point(_at(35.0, 60.0))
	await _ticks(3)
	_expect(aimed, &"target", "10 m hook in the cone")
	_expect(off_cone, &"in_range", "10 m hook 20 degrees off the crosshair")
	_expect(far, &"out_of_range", "30 m hook")
	_expect(very_far, &"out_of_range", "60 m hook")

	var mat: ShaderMaterial = _ring(far)
	_check(is_equal_approx(float(mat.get_shader_parameter("ring_alpha")), 0.35),
			"out-of-range ring is not at 35% alpha")
	_check(is_zero_approx(float(mat.get_shader_parameter("idle_pulse"))), "out-of-range ring pulses")
	mat = _ring(off_cone)
	_check(is_equal_approx(float(mat.get_shader_parameter("ring_alpha")), 1.0), "in-range ring is dimmed")
	_check(is_equal_approx(float(mat.get_shader_parameter("idle_pulse")), 1.0), "in-range ring has no pulse")
	_teardown()


func test_hook_behind_a_wall_is_out_of_range() -> void:
	_setup()
	var hidden: Node3D = _add_point(_at(0.0, 12.0))
	_add_wall(Vector3(0.0, 1.7, -6.0), Vector3(4.0, 4.0, 1.0))
	await _ticks(3)
	_expect(hidden, &"out_of_range", "hook behind a wall")
	_teardown()


func test_used_hook_is_locked_then_returns() -> void:
	_setup()
	var hook: Node3D = _add_point(_at(0.0, 10.0))
	await _ticks(3)
	_check(_grapple.try_grapple(), "could not start the pull")
	for i: int in 90:
		if not _grapple.is_pulling():
			break
		await _ticks(1)
	_player.global_position = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	_player.rotation.y = deg_to_rad(40.0)
	await _ticks(3)
	_expect(hook, &"locked", "hook just used")
	var drain: float = float(_ring(hook).get_shader_parameter("drain"))
	_check(drain > 0.8 and drain <= 1.0, "fresh lock drain is %s" % drain)
	await _ticks(60)
	var later: float = float(_ring(hook).get_shader_parameter("drain"))
	_check(later > 0.3 and later < 0.65, "drain half way through the lock is %s" % later)
	await _ticks(70)
	_expect(hook, &"in_range", "hook 2 s after the lock")
	_check(is_zero_approx(float(_ring(hook).get_shader_parameter("drain"))), "drain not cleared")
	_teardown()


func test_at_most_eight_line_of_sight_checks_per_scan() -> void:
	_setup()
	for i: int in 12:
		_add_point(_at(-33.0 + 6.0 * i, 15.0))
	for i: int in 4:
		_add_point(_at(-30.0 + 20.0 * i, 32.0))
	await _ticks(3)
	_grapple.refresh_target()
	var checks: int = _grapple.last_scan_los_checks
	_check(checks == Tune.data.grapple_los_checks_max and checks == 8,
			"expected 8 line-of-sight checks, got %d" % checks)
	_check(_grapple.current_target != null, "no target among 12 hooks in front")
	_teardown()


func test_crosshair_brackets_follow_the_target_signal() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var hud: CanvasLayer = HUD_SCENE.instantiate() as CanvasLayer
	tree.root.add_child(hud)
	var cross: Crosshair = hud.get_node(^"Root/Crosshair") as Crosshair
	cross.set_process(false)
	var point := Node3D.new()
	tree.root.add_child(point)
	_check(is_zero_approx(cross.bracket_alpha()), "brackets visible with no target")

	Events.grapple_target_changed.emit(point)
	cross.advance_brackets(0.06)
	_check(is_equal_approx(cross.bracket_alpha(), 1.0), "brackets not fully in after 0.06 s")
	_check(is_equal_approx(cross.bracket_half_px(), 14.0), "brackets did not snap to 14 px")

	Events.grapple_target_changed.emit(null)
	cross.advance_brackets(0.05)
	_check(cross.bracket_alpha() > 0.0, "brackets cut instead of fading")
	cross.advance_brackets(0.05)
	_check(is_zero_approx(cross.bracket_alpha()), "brackets still visible 0.1 s after the loss")

	point.free()
	hud.free()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_player = PLAYER_SCENE.instantiate() as Player
	_world.add_child(_player)
	tree.root.add_child(_world)
	_add_wall(Vector3(0.0, -0.5, 0.0), Vector3(200.0, 1.0, 200.0))
	_camera = _player.get_node(^"Camera") as Camera3D
	_grapple = _player.get_node(^"Abilities/Grapple")


func _teardown() -> void:
	_world.get_parent().remove_child(_world)
	_world.free()


## A spot at eye height, `deg` to the right of the starting aim and `dist` metres away.
func _at(deg: float, dist: float) -> Vector3:
	var a: float = deg_to_rad(deg)
	return EYE + Vector3(sin(a), 0.0, -cos(a)) * dist


func _add_point(pos: Vector3) -> Node3D:
	var pt: Node3D = POINT_SCENE.instantiate() as Node3D
	pt.position = pos
	_world.add_child(pt)
	return pt


func _add_wall(pos: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	wall.add_child(col)
	wall.position = pos
	_world.add_child(wall)


func _ring(point: Node3D) -> ShaderMaterial:
	return (point.get_node(^"SignifierRing") as MeshInstance3D).material_override as ShaderMaterial


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _expect(point: Node3D, state: StringName, what: String) -> void:
	var got: StringName = point.call(&"get_state")
	_check(got == state, "%s: expected %s, got %s" % [what, state, got])


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
