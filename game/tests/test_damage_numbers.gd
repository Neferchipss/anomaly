extends RefCounted

const DAMAGE_NUMBERS_SCENE := preload("res://ui/damage_numbers/damage_numbers.tscn")
const PROOF_SCENE := preload("res://ui/damage_numbers/proof/damage_numbers_proof.tscn")
const DamageNumbersScript := preload("res://ui/damage_numbers/damage_numbers.gd")
const DamageNumberScript := preload("res://ui/damage_numbers/damage_number.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_rapid_hits_on_same_target_merge_into_sum() -> void:
	var ctx: Dictionary = await _spawn()
	var dn: DamageNumbersScript = ctx["dn"]
	var target := Node3D.new()
	ctx["world"].add_child(target)

	Events.hit_landed.emit(target, Vector3(0.0, 1.5, -4.0), Vector3.BACK, 30.0, false, false)
	dn.advance(0.10)
	Events.hit_landed.emit(target, Vector3(0.0, 1.55, -4.0), Vector3.BACK, 12.0, false, false)

	var active: Array[DamageNumberScript] = dn.get_active_numbers()
	if active.size() != 1:
		fail("expected 1 merged damage number after two hits 0.1 s apart, got %d" % active.size())
	else:
		var popup: DamageNumberScript = active[0]
		if popup.label.text != "42":
			fail("expected merged label text '42', got '%s'" % popup.label.text)
		if not is_equal_approx(popup.total_damage, 42.0):
			fail("expected total_damage 42.0, got %s" % str(popup.total_damage))
		if popup.hit_count != 2:
			fail("expected hit_count 2, got %d" % popup.hit_count)

	_despawn(ctx)


func test_merge_re_pops_and_escalates_to_weakpoint() -> void:
	var ctx: Dictionary = await _spawn()
	var dn: DamageNumbersScript = ctx["dn"]
	var target := Node3D.new()
	ctx["world"].add_child(target)

	Events.hit_landed.emit(target, Vector3(0.0, 1.4, -4.0), Vector3.BACK, 12.0, false, false)
	dn.advance(0.15)
	Events.hit_landed.emit(target, Vector3(0.0, 2.0, -4.0), Vector3.BACK, 30.0, true, false)

	var active: Array[DamageNumberScript] = dn.get_active_numbers()
	if active.size() != 1:
		fail("expected 1 merged popup after body + weakpoint hit 0.15 s apart, got %d" % active.size())
	else:
		var popup: DamageNumberScript = active[0]
		if popup.label.text != "42":
			fail("expected merged sum '42', got '%s'" % popup.label.text)
		if popup.style != DamageNumberScript.HitStyle.WEAKPOINT:
			fail("expected merged popup to escalate to WEAKPOINT style")
		if not popup.get_font_color().is_equal_approx(DamageNumberScript.COLOR_WEAKPOINT):
			fail("expected weakpoint amber colour after escalation")
		if not is_zero_approx(popup.elapsed_s):
			fail("expected merge to reset elapsed_s to 0.0 for re-pop, got %s" % str(popup.elapsed_s))

	_despawn(ctx)


## #1572: a merged hit re-pops the number but doesn't restart its rise, so steady fire keeps it
## climbing, and it still lives its full lifetime after the last hit.
func test_merged_number_keeps_rising_and_lives_after_last_hit() -> void:
	var ctx: Dictionary = await _spawn()
	var dn: DamageNumbersScript = ctx["dn"]
	var target := Node3D.new()
	ctx["world"].add_child(target)
	var point := Vector3(0.0, 1.5, -4.0)

	Events.hit_landed.emit(target, point, Vector3.BACK, 10.0, false, false)
	dn.advance(0.2)
	var popup: DamageNumberScript = dn.get_active_numbers()[0]
	var y_before: float = popup.position.y
	Events.hit_landed.emit(target, point, Vector3.BACK, 10.0, false, false)
	if dn.get_active_numbers().size() != 1:
		fail("the second hit 0.2 s later should merge, got %d numbers" % dn.get_active_numbers().size())
	if popup.position.y > y_before + 0.01:
		fail("merging snapped the number down: y %.1f -> %.1f" % [y_before, popup.position.y])
	dn.advance(0.2)
	if popup.position.y >= y_before:
		fail("the number should keep rising after a merge: y %.1f -> %.1f" % [y_before, popup.position.y])

	# 0.2 s after the last hit; it lives until LIFETIME_S after that hit
	dn.advance(DamageNumberScript.LIFETIME_S - 0.25)
	if not dn.get_active_numbers().has(popup):
		fail("the number should still show just before LIFETIME_S after the last hit")
	dn.advance(0.1)
	if dn.get_active_numbers().has(popup):
		fail("the number should be gone LIFETIME_S after the last hit")

	_despawn(ctx)


func test_weakpoint_and_rage_styles_escalate() -> void:
	var ctx: Dictionary = await _spawn()
	var dn: DamageNumbersScript = ctx["dn"]
	var t_body := Node3D.new()
	var t_weak := Node3D.new()
	var t_rage := Node3D.new()
	ctx["world"].add_child(t_body)
	ctx["world"].add_child(t_weak)
	ctx["world"].add_child(t_rage)

	Events.hit_landed.emit(t_body, Vector3(-1.0, 1.4, -4.0), Vector3.BACK, 30.0, false, false)
	Events.hit_landed.emit(t_weak, Vector3(0.0, 2.0, -4.0), Vector3.BACK, 75.0, true, false)
	Events.hit_landed.emit(t_rage, Vector3(1.0, 2.0, -4.0), Vector3.BACK, 375.0, true, true)

	var active: Array[DamageNumberScript] = dn.get_active_numbers()
	if active.size() != 3:
		fail("expected 3 separate popups for 3 targets, got %d" % active.size())
		_despawn(ctx)
		return

	var body_p: DamageNumberScript = active[0]
	var weak_p: DamageNumberScript = active[1]
	var rage_p: DamageNumberScript = active[2]

	if body_p.style != DamageNumberScript.HitStyle.NORMAL:
		fail("expected NORMAL style for body hit")
	if weak_p.style != DamageNumberScript.HitStyle.WEAKPOINT:
		fail("expected WEAKPOINT style for weakpoint hit")
	if not weak_p.get_font_color().is_equal_approx(DamageNumberScript.COLOR_WEAKPOINT):
		fail("expected weakpoint colour %s, got %s" % [DamageNumberScript.COLOR_WEAKPOINT, weak_p.get_font_color()])
	if weak_p.get_font_size() <= body_p.get_font_size():
		fail("weakpoint font size (%d) must be larger than body (%d)" % [weak_p.get_font_size(), body_p.get_font_size()])

	if rage_p.style != DamageNumberScript.HitStyle.RAGE:
		fail("expected RAGE style for Rage shot")
	if rage_p.get_font_size() <= weak_p.get_font_size():
		fail("Rage font size (%d) must be larger than weakpoint (%d)" % [rage_p.get_font_size(), weak_p.get_font_size()])
	if not rage_p.get_outline_color().is_equal_approx(DamageNumberScript.COLOR_RAGE_EDGE):
		fail("expected Rage outline colour %s, got %s" % [DamageNumberScript.COLOR_RAGE_EDGE, rage_p.get_outline_color()])

	_despawn(ctx)


func test_zero_damage_wall_hit_shows_nothing() -> void:
	var ctx: Dictionary = await _spawn()
	var dn: DamageNumbersScript = ctx["dn"]
	var wall := StaticBody3D.new()
	ctx["world"].add_child(wall)

	Events.hit_landed.emit(wall, Vector3(0.0, 1.5, -5.0), Vector3.BACK, 0.0, false, false)
	if not dn.get_active_numbers().is_empty():
		fail("expected 0 damage numbers on a wall hit (damage == 0), got %d" % dn.get_active_numbers().size())

	_despawn(ctx)


func test_hits_outside_merge_window_spawn_new_number_and_fade_out() -> void:
	var ctx: Dictionary = await _spawn()
	var dn: DamageNumbersScript = ctx["dn"]
	var target := Node3D.new()
	ctx["world"].add_child(target)

	Events.hit_landed.emit(target, Vector3(0.0, 1.5, -4.0), Vector3.BACK, 30.0, false, false)
	dn.advance(0.45)
	Events.hit_landed.emit(target, Vector3(0.0, 1.5, -4.0), Vector3.BACK, 30.0, false, false)

	var active: Array[DamageNumberScript] = dn.get_active_numbers()
	if active.size() != 2:
		fail("expected 2 popups after hits 0.45 s apart (> 0.4 s merge window), got %d" % active.size())

	dn.advance(0.75)
	if not dn.get_active_numbers().is_empty():
		fail("expected all damage numbers to fade out after ~0.7 s, still had %d" % dn.get_active_numbers().size())

	_despawn(ctx)


func test_tuning_enabled_toggle_and_scale() -> void:
	var orig_enabled: bool = Tune.data.damage_numbers_enabled
	var orig_scale: float = Tune.data.damage_numbers_scale
	var ctx: Dictionary = await _spawn()
	var dn: DamageNumbersScript = ctx["dn"]
	var t1 := Node3D.new()
	var t2 := Node3D.new()
	ctx["world"].add_child(t1)
	ctx["world"].add_child(t2)

	Tune.data.damage_numbers_enabled = false
	Events.hit_landed.emit(t1, Vector3(0.0, 1.5, -4.0), Vector3.BACK, 30.0, false, false)
	if not dn.get_active_numbers().is_empty():
		fail("expected no damage numbers when damage_numbers_enabled == false")

	Tune.data.damage_numbers_enabled = true
	Tune.data.damage_numbers_scale = 1.0
	Events.hit_landed.emit(t1, Vector3(0.0, 1.5, -4.0), Vector3.BACK, 30.0, false, false)
	var base_font_size: int = dn.get_active_numbers()[0].get_font_size()

	Tune.data.damage_numbers_scale = 2.0
	Events.hit_landed.emit(t2, Vector3(1.0, 1.5, -4.0), Vector3.BACK, 30.0, false, false)
	var scaled_font_size: int = dn.get_active_numbers()[1].get_font_size()
	if scaled_font_size <= base_font_size:
		fail("expected damage_numbers_scale=2.0 (%d) > scale=1.0 (%d)" % [scaled_font_size, base_font_size])

	Tune.data.damage_numbers_enabled = orig_enabled
	Tune.data.damage_numbers_scale = orig_scale
	_despawn(ctx)


func test_behind_camera_hit_is_hidden() -> void:
	var ctx: Dictionary = await _spawn()
	var dn: DamageNumbersScript = ctx["dn"]
	var t_front := Node3D.new()
	var t_behind := Node3D.new()
	ctx["world"].add_child(t_front)
	ctx["world"].add_child(t_behind)

	Events.hit_landed.emit(t_front, Vector3(0.0, 1.7, -4.0), Vector3.BACK, 30.0, false, false)
	Events.hit_landed.emit(t_behind, Vector3(0.0, 1.7, 10.0), Vector3.FORWARD, 30.0, false, false)

	var active: Array[DamageNumberScript] = dn.get_active_numbers()
	if active.size() != 2:
		fail("expected 2 tracked popups, got %d" % active.size())
	else:
		if not active[0].visible:
			fail("expected in-front hit popup to be visible")
		if active[1].visible:
			fail("expected behind-camera hit popup to be hidden")

	_despawn(ctx)


func test_proof_scene_loads_and_processes_frame() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var proof: Node = PROOF_SCENE.instantiate()
	tree.root.add_child(proof)
	await tree.process_frame
	if not proof.is_inside_tree():
		fail("damage_numbers_proof.tscn failed to enter SceneTree")
	tree.root.remove_child(proof)
	proof.free()


func test_hud_shows_damage_numbers() -> void:
	var hud: Node = (load("res://ui/hud/hud.tscn") as PackedScene).instantiate()
	if not (hud.get_node_or_null("DamageNumbers") is DamageNumbersScript):
		fail("hud.tscn must instance damage_numbers.tscn so every level with the HUD shows numbers")
	hud.free()


func _spawn() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.7, 3.0)
	cam.current = true
	world.add_child(cam)
	var dn: DamageNumbersScript = DAMAGE_NUMBERS_SCENE.instantiate() as DamageNumbersScript
	world.add_child(dn)
	tree.root.add_child(world)
	cam.look_at(Vector3(0.0, 1.7, -4.0), Vector3.UP)
	await tree.process_frame
	return {"world": world, "cam": cam, "dn": dn}


func _despawn(ctx: Dictionary) -> void:
	var world: Node = ctx["world"]
	world.get_parent().remove_child(world)
	world.free()
