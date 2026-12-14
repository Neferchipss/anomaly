extends RefCounted
## #2045: each reload animation ends with its reload (today's 1.0 / 1.6 / 2.0 s), the magazine seats on
## the tick the ammo fills, any action stops the inspect at once, and nothing delays a shot.

const PLAYER := "res://player/player.tscn"
const RELOAD_S: Dictionary = {&"pistol": 1.0, &"rifle": 1.6, &"volley": 2.0}
const MAG_PIECE: Dictionary = {&"pistol": "pistol_magazine", &"rifle": "rifle_magazine", &"volley": "volley_block"}

var _failed: Array[String] = []
var _world: Node3D
var _gun: Node3D
var _anim: Node
var _shots: int = 0
var _finished: int = 0
var _finished_frame: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _ticks(count: int) -> void:
	for i: int in count:
		await _tree().physics_frame
		await _tree().process_frame


func _setup() -> void:
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_world.add_child((load(PLAYER) as PackedScene).instantiate())
	_tree().root.add_child(_world)
	_gun = _world.get_child(1).get_node("Camera/MultiF")
	_anim = _gun.get_node("Anim")
	Events.weapon_fired.connect(_on_fired)
	Events.reload_finished.connect(_on_finished)
	await _ticks(40)


func _teardown() -> void:
	for action: StringName in [&"fire", &"reload", &"parry", &"jump"]:
		Input.action_release(action)
	Events.weapon_fired.disconnect(_on_fired)
	Events.reload_finished.disconnect(_on_finished)
	_world.get_parent().remove_child(_world)
	_world.free()


func _on_fired(_mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	_shots += 1


func _on_finished(_mode: StringName) -> void:
	_finished += 1
	_finished_frame = Engine.get_physics_frames()


func _piece(mode: StringName) -> MeshInstance3D:
	return _gun.get_node("Viewmodel/Model").find_child(MAG_PIECE[mode], true, false) as MeshInstance3D


func test_each_reload_ends_with_the_reload_and_seats_as_the_ammo_fills() -> void:
	await _setup()
	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		_gun.call("set_mode", mode)
		await _ticks(20)
		if not is_equal_approx(float(Tune.data.get("%s_reload_s" % mode)), RELOAD_S[mode]):
			fail("%s reload is not %.1f s" % [mode, RELOAD_S[mode]])
		var rest: Vector3 = _piece(mode).position
		_gun.call("_shoot", false)
		await _ticks(30)
		var short: int = _gun.call("in_mag", mode)
		_finished = 0
		_gun.call("reload")
		var ticks: int = 0
		var from: int = Engine.get_physics_frames()
		var moved: float = 0.0
		var late: float = 0.0
		while _finished == 0 and ticks < 200:
			await _ticks(1)
			ticks = Engine.get_physics_frames() - from
			if _finished > 0:
				ticks = _finished_frame - from
				break
			if _gun.call("in_mag", mode) != short:
				fail("%s: ammo filled before the magazine seated" % mode)
				break
			var off: float = _piece(mode).position.distance_to(rest) + _piece(mode).basis.get_euler().length()
			moved = maxf(moved, off)
			if float(_anim.call("reload_progress")) > 0.75:
				late = maxf(late, off)
		if absi(ticks - int(RELOAD_S[mode] * 60.0)) > 2:
			fail("%s: reload took %d ticks" % [mode, ticks])
		if moved < 0.05 or late < 0.02:
			fail("%s: part barely moves (max %.3f, late %.3f)" % [mode, moved, late])
		if float(_anim.call("reload_progress")) >= 0.0:
			fail("%s: animation still running after the reload" % mode)
		if _gun.call("in_mag", mode) <= short:
			fail("%s: ammo did not fill" % mode)
		var seat: float = _piece(mode).position.distance_to(rest) + _piece(mode).basis.get_euler().length()
		if seat > 0.002:
			fail("%s: part not seated on the fill tick (%.4f)" % [mode, seat])
	_teardown()


func test_reload_scales_and_a_cancel_resets() -> void:
	await _setup()
	_gun.call("set_mode", &"volley")
	await _ticks(20)
	_gun.call("_shoot", false)
	await _ticks(60)
	var from: int = Engine.get_physics_frames()
	_gun.call("reload")
	await _ticks(60)
	# a busy laptop runs several physics frames per loop: compare with the frames that really ran
	var expected: float = minf((Engine.get_physics_frames() - from) / 120.0, 1.0)
	if expected < 1.0 and absf(float(_anim.call("reload_progress")) - expected) > 0.03:
		fail("volley halfway: progress %.3f" % float(_anim.call("reload_progress")))
	_gun.call("switch_mode", &"pistol")
	await _ticks(30)
	if float(_anim.call("reload_progress")) >= 0.0:
		fail("cancelled reload still animating")
	var block := _gun.get_node("Viewmodel/Model").find_child("volley_block", true, false) as Node3D
	if block.basis.get_euler().length() > 0.001:
		fail("volley block left open after a cancel")
	_teardown()


func test_holding_reload_on_a_full_magazine_inspects_and_any_action_stops_it() -> void:
	await _setup()
	for action: StringName in [&"fire", &"parry", &"jump", &"mode_rifle"]:
		_gun.call("set_mode", &"pistol")
		_gun.call("restore_ammo", {&"pistol": Vector2i(int(Tune.data.pistol_mag_size), -1)})
		Input.action_release(&"reload")
		await _ticks(60)
		Input.action_press(&"reload")
		await _ticks(40)
		if not _anim.call("is_inspecting"):
			fail("no inspect before %s" % action)
		_shots = 0
		Input.action_press(action)
		await _ticks(1)
		if _anim.call("is_inspecting"):
			fail("%s did not stop the inspect at once" % action)
		if action == &"fire" and _shots != 1:
			fail("shot delayed by the inspect (%d on the first tick)" % _shots)
		Input.action_release(action)
	# a reload that ends with the button still held never turns into an inspect
	Input.action_release(&"reload")
	_gun.call("set_mode", &"pistol")
	await _ticks(30)
	_gun.call("_shoot", false)
	await _ticks(30)
	Input.action_press(&"reload")
	await _ticks(100)
	if _anim.call("is_inspecting"):
		fail("reload flowed into an inspect")
	_teardown()


func test_firing_is_not_delayed_by_draw_or_seat_tail() -> void:
	await _setup()
	_gun.call("set_mode", &"pistol")
	await _ticks(20)
	_anim.call("draw")
	_shots = 0
	Input.action_press(&"fire")
	await _ticks(1)
	if _shots != 1:
		fail("draw delayed the shot")
	Input.action_release(&"fire")
	await _ticks(30)
	_finished = 0
	_gun.call("reload")
	while _finished == 0:
		await _ticks(1)
	_shots = 0
	Input.action_press(&"fire")
	await _ticks(2)
	if _shots != 1:
		fail("the seat tail delayed the shot")
	_teardown()


## Is any gun or shell triangle within 4% of the half screen height of the crosshair?
func _covers_middle(faces: Dictionary) -> bool:
	var camera := _gun.get_parent() as Camera3D
	var radius: float = tan(deg_to_rad(camera.fov) * 0.5) * 0.04
	var to_camera: Transform3D = camera.global_transform.affine_inverse()
	var found: Array[Node] = _gun.get_node("Viewmodel/Model").find_children("*", "MeshInstance3D", true, false)
	found.append_array(_gun.get_node("Viewmodel/Rig").find_children("*", "MeshInstance3D", true, false))
	for node: Node in found:
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		if not faces.has(mi.mesh):
			faces[mi.mesh] = mi.mesh.get_faces()
		var points: PackedVector3Array = (to_camera * mi.global_transform) * (faces[mi.mesh] as PackedVector3Array)
		for i: int in range(0, points.size(), 3):
			# the volley block's bounds markers are points, not anything drawn
			if points[i].is_equal_approx(points[i + 1]) and points[i].is_equal_approx(points[i + 2]):
				continue
			if points[i].z > -0.01 or points[i + 1].z > -0.01 or points[i + 2].z > -0.01:
				continue
			var a := Vector2(points[i].x, points[i].y) / -points[i].z
			var b := Vector2(points[i + 1].x, points[i + 1].y) / -points[i + 1].z
			var c := Vector2(points[i + 2].x, points[i + 2].y) / -points[i + 2].z
			if Geometry2D.point_is_inside_triangle(Vector2.ZERO, a, b, c):
				return true
			for edge: Array in [[a, b], [b, c], [c, a]]:
				if Geometry2D.get_closest_point_to_segment(Vector2.ZERO, edge[0], edge[1]).length() < radius:
					return true
	return false


func test_reloads_and_inspect_leave_the_middle_of_the_screen_clear() -> void:
	await _setup()
	var faces: Dictionary = {}
	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		_gun.call("set_mode", mode)
		await _ticks(30)
		_gun.call("_shoot", false)
		await _ticks(30)
		_finished = 0
		_gun.call("reload")
		var ticks: int = 0
		while _finished == 0 and ticks < 200:
			await _ticks(1)
			ticks += 1
			if _covers_middle(faces):
				fail("%s reload covers the middle at progress %.2f" % [mode, float(_anim.call("reload_progress"))])
				break
		while _finished == 0 and ticks < 200:
			await _ticks(1)
			ticks += 1
		await _ticks(30)
		_gun.call("restore_ammo", {mode: Vector2i(int(Tune.data.get("%s_mag_size" % mode)), -1)})
		Input.action_press(&"reload")
		await _ticks(30)
		if not _anim.call("is_inspecting"):
			fail("%s: no inspect" % mode)
		while _anim.call("is_inspecting"):
			await _ticks(1)
			if _covers_middle(faces):
				fail("%s inspect covers the middle at %.2f s" % [mode, float(_anim.get("_inspect_age"))])
				break
		Input.action_release(&"reload")
		await _ticks(10)
	_teardown()


func test_volley_barrels_recoil_one_after_another() -> void:
	await _setup()
	_gun.call("set_mode", &"volley")
	await _ticks(20)
	var barrels: Array = _anim.get("_barrels")
	if barrels.size() != 4:
		fail("expected 4 barrels, got %d" % barrels.size())
		_teardown()
		return
	_gun.call("_shoot", false)
	await _ticks(2)
	if not (barrels[0].position.z > 0.01 and barrels[3].position.z < 0.001):
		fail("barrels not in sequence: %s / %s" % [barrels[0].position.z, barrels[3].position.z])
	await _ticks(40)
	for b: Node3D in barrels:
		if absf(b.position.z) > 0.001:
			fail("a barrel did not pump back")
	_teardown()


## #2108: the magazine does the work on screen (in view for at least 40 % of the pistol reload) and
## nothing holds still for more than 0.12 s. (#2261 took the hand off the gun.)
func test_pistol_reload_shows_the_magazine_and_never_holds_still() -> void:
	await _setup()
	_gun.call("set_mode", &"pistol")
	await _ticks(20)
	_gun.call("_shoot", false)
	await _ticks(60)
	var camera := _gun.get_parent() as Camera3D
	var half_h: float = tan(deg_to_rad(camera.fov) * 0.5)
	var magazine: MeshInstance3D = _piece(&"pistol")
	var centre: Vector3 = magazine.mesh.get_aabb().get_center()
	_finished = 0
	_gun.call("reload")
	var last: int = Engine.get_physics_frames()
	var total: int = 0
	var shown: int = 0
	var still: int = 0
	var longest: int = 0
	var ref: Array[Vector3] = []
	while _finished == 0 and total < 200:
		await _ticks(1)
		var step: int = Engine.get_physics_frames() - last
		last += step
		total += step
		var at: Vector3 = camera.global_transform.affine_inverse() * (magazine.global_transform * centre)
		if at.z < 0.0 and absf(at.x / at.z) < half_h * 16.0 / 9.0 and absf(at.y / at.z) < half_h * 0.95:
			shown += step
		var now: Array[Vector3] = [_gun.position, _gun.rotation * 0.1, magazine.position]
		var moved: float = INF if ref.is_empty() else 0.0
		for i: int in ref.size():
			moved += now[i].distance_to(ref[i])
		if moved > 0.008:
			ref = now
			still = 0
		else:
			still += step
			longest = maxi(longest, still)
	if shown < total * 0.4:
		fail("pistol reload: magazine in view for %d of %d ticks" % [shown, total])
	if longest > 7:
		fail("pistol reload holds still for %.2f s" % (longest / 60.0))
	_teardown()
