extends RefCounted

const HUD := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _near_angle(got: float, want: float, label: String) -> void:
	var diff: float = absf(fposmod(got - want + 180.0, 360.0) - 180.0)
	if is_nan(got) or diff > 5.0:
		fail("%s: bearing expected near %.0f, got %.1f" % [label, want, got])


func _rig() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hud: Node = HUD.instantiate()
	tree.root.add_child(hud)
	var cam := Camera3D.new()
	tree.root.add_child(cam)
	cam.current = true
	cam.global_position = Vector3(0.0, 1.7, 0.0)
	await tree.process_frame
	return {"hud": hud, "cam": cam, "node": hud.get_node("%HitDirection")}


func _enemy_at(pos: Vector3) -> Node3D:
	var enemy := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(enemy)
	enemy.global_position = pos
	return enemy


func test_bearings() -> void:
	var xf := Transform3D(Basis.IDENTITY, Vector3(0.0, 1.7, 0.0))  # looks down -Z
	_near_angle(HitDirection.bearing_deg(xf, Vector3(0, 1, 10)), 180.0, "behind")
	_near_angle(HitDirection.bearing_deg(xf, Vector3(10, 1, 0)), 90.0, "right")
	_near_angle(HitDirection.bearing_deg(xf, Vector3(-10, 1, 0)), 270.0, "left")
	_near_angle(HitDirection.bearing_deg(xf, Vector3(0, 1, -10)), 0.0, "ahead")
	var turned := Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3.ZERO)  # looks down -X
	_near_angle(HitDirection.bearing_deg(turned, Vector3(0, 0, 10)), 270.0, "yaw 90: +Z is on the left")
	_near_angle(HitDirection.bearing_deg(turned, Vector3(-10, 0, 0)), 0.0, "yaw 90: -X is ahead")


func test_signal_drives_wedges() -> void:
	var rig: Dictionary = await _rig()
	var node: HitDirection = rig["node"]
	var behind := _enemy_at(Vector3(0.0, 1.0, 12.0))
	Events.player_damaged.emit(10.0, 90.0, behind)
	if node.wedge_count() != 1:
		fail("a Node3D attacker shows one wedge, got %d" % node.wedge_count())
	else:
		_near_angle(node.wedge_bearing(0), 180.0, "signal from behind")
	var right := _enemy_at(Vector3(9.0, 1.0, 0.0))
	Events.player_damaged.emit(10.0, 80.0, right)
	_near_angle(node.wedge_bearing(1), 90.0, "signal from the right")
	for e in [behind, right]:
		e.queue_free()
	for n in [rig["hud"], rig["cam"]]:
		n.queue_free()


func test_no_source_no_wedge() -> void:
	var rig: Dictionary = await _rig()
	var node: HitDirection = rig["node"]
	Events.player_damaged.emit(10.0, 90.0, null)
	Events.player_damaged.emit(10.0, 90.0, Node.new())  # not a Node3D
	var player := _enemy_at(Vector3(0.0, 0.0, 5.0))
	player.add_to_group(&"player")
	Events.player_damaged.emit(10.0, 90.0, player)
	if node.wedge_count() != 0:
		fail("null / non-Node3D / player sources draw nothing, got %d wedges" % node.wedge_count())
	player.queue_free()
	for n in [rig["hud"], rig["cam"]]:
		n.queue_free()


func test_wedges_cap_at_three_and_fade() -> void:
	var rig: Dictionary = await _rig()
	var node: HitDirection = rig["node"]
	var enemy := _enemy_at(Vector3(5.0, 1.0, 5.0))
	for i in 4:
		Events.player_damaged.emit(5.0, 90.0, enemy)
	if node.wedge_count() != 3:
		fail("four rapid hits show at most 3 wedges, got %d" % node.wedge_count())
	node._process(HitDirection.LIFETIME_S + 0.01)
	if node.wedge_count() != 0:
		fail("wedges are gone after 0.6 s, got %d" % node.wedge_count())
	enemy.queue_free()
	for n in [rig["hud"], rig["cam"]]:
		n.queue_free()


func test_wedge_stays_in_outer_band() -> void:
	var node := HitDirection.new()
	node.size = Vector2(1280.0, 720.0)
	for bearing in range(0, 360, 15):
		for p: Vector2 in node.wedge_points(float(bearing)):
			var x_in: float = minf(p.x, node.size.x - p.x) / node.size.x
			var y_in: float = minf(p.y, node.size.y - p.y) / node.size.y
			if maxf(x_in, y_in) > 0.12 and minf(x_in, y_in) > 0.12:
				fail("bearing %d: point %s leaves the outer 12 percent" % [bearing, p])
			if p.x < 0.0 or p.y < 0.0 or p.x > node.size.x or p.y > node.size.y:
				fail("bearing %d: point %s is off screen" % [bearing, p])
	node.free()


func test_reduced_feel_dims() -> void:
	var node := HitDirection.new()
	var saved: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = 0.0
	if not is_equal_approx(node.strength(), 0.4):
		fail("intensity 0 dims to 40 percent, got %f" % node.strength())
	Tune.data.impact_feel_intensity = saved
	if not is_equal_approx(node.strength(), 1.0):
		fail("normal intensity is full strength")
	node.free()


func test_damage_scales_strength() -> void:
	var small: float = HitDirection.damage_strength(2.0)
	var big: float = HitDirection.damage_strength(40.0)
	if small < 0.4 or small >= big:
		fail("a small hit is faint but readable and weaker than a big one: %f vs %f" % [small, big])
	if not is_equal_approx(big, 1.0):
		fail("a big hit is full strength, got %f" % big)
	var node := HitDirection.new()
	node.add_wedge(90.0, 2.0)
	node.add_wedge(90.0, 40.0)
	if node.wedge_power(0) >= node.wedge_power(1):
		fail("wedge power follows the damage amount")
	node.free()


func test_wedge_is_not_rage_red() -> void:
	if HitDirection.CREAM.r < 0.9 or HitDirection.CREAM.g < 0.8:
		fail("the wedge fill is cream, not the Rage red")
