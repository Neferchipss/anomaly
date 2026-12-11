extends RefCounted
## #1292: damage feedback stays readable and edge-only while the Rage red frame is up.

const HUD := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _rig() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hud: Node = HUD.instantiate()
	tree.root.add_child(hud)
	var cam := Camera3D.new()
	tree.root.add_child(cam)
	cam.current = true
	cam.global_position = Vector3(0.0, 1.7, 0.0)
	await tree.process_frame
	Events.rage_activated.emit()
	return {"hud": hud, "cam": cam}


func _enemy_at(pos: Vector3) -> Node3D:
	var enemy := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(enemy)
	enemy.global_position = pos
	return enemy


## Centre 40 percent of the screen (30..70 percent on each axis).
func _centre(size: Vector2) -> Rect2:
	return Rect2(size * 0.3, size * 0.4)


func _hit_from(pos: Vector3, label: String) -> void:
	var rig: Dictionary = await _rig()
	var hud: Node = rig["hud"]
	var wedge: HitDirection = hud.get_node("%HitDirection")
	var health: Node = hud.get_node("%HealthPanel")
	var edge: ScreenEdgeFx = hud.get_node("%ScreenEdgeFx")
	var enemy := _enemy_at(pos)
	var size := Vector2(1920.0, 1080.0)
	if not edge.has_method("damage_color") or not health.has_method("flash_color"):
		fail("%s: the flash colours must be queryable (damage_color / flash_color)" % label)
		hud.queue_free()
		enemy.queue_free()
		(rig["cam"] as Node).queue_free()
		return
	wedge.size = size
	edge.size = size
	if not edge.is_rage_active():
		fail("%s: Rage frame should be up" % label)
	Events.player_damaged.emit(20.0, 80.0, enemy)
	if wedge.wedge_count() != 1:
		fail("%s: the hit shows one wedge in Rage, got %d" % [label, wedge.wedge_count()])
	else:
		var centre: Rect2 = _centre(size)
		var pts: PackedVector2Array = wedge.wedge_points(wedge.wedge_bearing(0))
		for p: Vector2 in pts:
			if centre.has_point(p):
				fail("%s: wedge point %s is in the centre 40%%" % [label, p])
		var centroid: Vector2 = (pts[0] + pts[1] + pts[2]) / 3.0
		if label == "left" and centroid.x > size.x * 0.15:
			fail("%s: wedge should sit on the left edge, centroid %s" % [label, centroid])
		if label == "behind" and centroid.y < size.y * 0.85:
			fail("%s: wedge should sit on the bottom edge, centroid %s" % [label, centroid])
	if not health.is_damage_flashing():
		fail("%s: health flash did not start in Rage" % label)
	if not edge.is_damage_flashing():
		fail("%s: screen-edge flash did not start in Rage" % label)
	# the edge flash must not be the Rage red, and must stay in the outer band
	var col: Color = edge.damage_color()
	if col.g < 0.5:
		fail("%s: damage flash in Rage is still red (%s)" % [label, col])
	var band: float = edge.damage_band_px()
	if band <= ScreenEdgeFx.RAGE_BORDER_PX + 4.0:
		fail("%s: damage band %.1f px does not reach past the Rage band" % [label, band])
	if band >= size.x * 0.3 or band >= size.y * 0.3:
		fail("%s: damage band %.1f px reaches the centre 40%%" % [label, band])
	var hc: Color = health.flash_color()
	if hc.g < 0.5:
		fail("%s: health flash is still red in Rage (%s)" % [label, hc])
	# reserved hues: no amber, cyan or acid green (cream has r >= g >= b)
	for c: Color in [col, hc]:
		if c.g > c.r + 0.02 or c.b > c.g + 0.02:
			fail("%s: damage colour %s uses a reserved hue" % [label, c])
	enemy.queue_free()
	hud.queue_free()
	(rig["cam"] as Node).queue_free()


func test_hit_from_left_in_rage() -> void:
	await _hit_from(Vector3(-10.0, 1.0, 0.0), "left")


func test_hit_from_behind_in_rage() -> void:
	await _hit_from(Vector3(0.0, 1.0, 12.0), "behind")
