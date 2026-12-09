extends RefCounted

const DAMAGE_NUMBERS_SCENE := preload("res://ui/damage_numbers/damage_numbers.tscn")
const DamageNumbersScript := preload("res://ui/damage_numbers/damage_numbers.gd")
const DamageNumberScript := preload("res://ui/damage_numbers/damage_number.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


class FakeEnemy extends Node3D:
	var body_damage_scale: float = 1.0


func test_resisted_body_hit_is_grey_small_and_tagged() -> void:
	var ctx: Dictionary = await _spawn()
	var dn: DamageNumbersScript = ctx["dn"]
	var enemy := FakeEnemy.new()
	enemy.body_damage_scale = 0.25
	ctx["world"].add_child(enemy)
	var hitbox := Node3D.new()  # the hit target is a child of the enemy
	enemy.add_child(hitbox)

	Events.hit_landed.emit(hitbox, Vector3(0, 1.5, -4), Vector3.BACK, 5.0, false, false)
	var active: Array[DamageNumberScript] = dn.get_active_numbers()
	if active.size() != 1:
		fail("expected 1 popup, got %d" % active.size())
	else:
		var p: DamageNumberScript = active[0]
		if p.style != DamageNumberScript.HitStyle.RESISTED:
			fail("cabled body hit should be RESISTED style")
		if not p.get_font_color().is_equal_approx(DamageNumberScript.COLOR_RESISTED):
			fail("resisted colour should be grey")
		if p.get_font_size() >= DamageNumberScript.BODY_FONT_SIZE:
			fail("resisted number should be smaller than a normal body number")
		if not p.tag_label.visible or p.tag_label.text != "RESISTED":
			fail("resisted number should show the RESISTED tag")
	_despawn(ctx)


func test_weakpoint_and_full_scale_hits_are_not_resisted() -> void:
	var ctx: Dictionary = await _spawn()
	var dn: DamageNumbersScript = ctx["dn"]
	var cabled := FakeEnemy.new()
	cabled.body_damage_scale = 0.25
	var normal := FakeEnemy.new()
	ctx["world"].add_child(cabled)
	ctx["world"].add_child(normal)

	Events.hit_landed.emit(cabled, Vector3(0, 2, -4), Vector3.BACK, 30.0, true, false)
	Events.hit_landed.emit(normal, Vector3(1, 1.5, -4), Vector3.BACK, 20.0, false, false)
	var kinds: Array = []
	for p: DamageNumberScript in dn.get_active_numbers():
		kinds.append(p.style)
		if p.style == DamageNumberScript.HitStyle.RESISTED or p.tag_label.visible:
			fail("weakpoint / 1.0-scale hit must not be styled resisted")
	if not kinds.has(DamageNumberScript.HitStyle.WEAKPOINT) or not kinds.has(DamageNumberScript.HitStyle.NORMAL):
		fail("expected one WEAKPOINT and one NORMAL popup, got %s" % str(kinds))
	_despawn(ctx)


func test_resisted_never_merges_with_normal_and_cable_removal_restores() -> void:
	var ctx: Dictionary = await _spawn()
	var dn: DamageNumbersScript = ctx["dn"]
	var enemy := FakeEnemy.new()
	ctx["world"].add_child(enemy)

	enemy.body_damage_scale = 0.25
	Events.hit_landed.emit(enemy, Vector3(0, 1.5, -4), Vector3.BACK, 5.0, false, false)
	enemy.body_damage_scale = 1.0  # cable removed
	dn.advance(0.1)
	Events.hit_landed.emit(enemy, Vector3(0, 1.5, -4), Vector3.BACK, 20.0, false, false)
	var active: Array[DamageNumberScript] = dn.get_active_numbers()
	if active.size() != 2:
		fail("resisted and normal hits must not merge, got %d popups" % active.size())
	else:
		var styles: Array = []
		for p: DamageNumberScript in active:
			styles.append(p.style)
		if not styles.has(DamageNumberScript.HitStyle.RESISTED) or not styles.has(DamageNumberScript.HitStyle.NORMAL):
			fail("expected one RESISTED and one NORMAL popup, got %s" % str(styles))
	_despawn(ctx)


func test_toggle_off_spawns_nothing() -> void:
	var ctx: Dictionary = await _spawn()
	var dn: DamageNumbersScript = ctx["dn"]
	var enemy := FakeEnemy.new()
	enemy.body_damage_scale = 0.25
	ctx["world"].add_child(enemy)
	var prev: bool = Tune.data.damage_numbers_enabled
	Tune.data.damage_numbers_enabled = false
	Events.hit_landed.emit(enemy, Vector3(0, 1.5, -4), Vector3.BACK, 5.0, false, false)
	Tune.data.damage_numbers_enabled = prev
	if not dn.get_active_numbers().is_empty():
		fail("numbers toggled off must not spawn resisted popups")
	_despawn(ctx)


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
