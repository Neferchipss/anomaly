extends RefCounted
## Task #1571: damage that no gun deals still shows its number. The Pouncer's bottle blast, the
## Scrap Kite's crash and the parried cable lash each send `Events.hit_landed` once per damaged
## target with the damage actually dealt (never as a weakpoint hit, so no Rage), and the Pouncer's
## whistle plays on the SFX bus so the effects slider controls it.

const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const CableScene := preload("res://enemies/boss/boss_cable.tscn")

var _failed: Array[String] = []
var _hits: Array[Dictionary] = []


## An enemy with little health left, so the dealt amount differs from the raw damage.
class DummyEnemy:
	extends Node3D
	var health: float = 100.0
	var damage_taken: float = 0.0

	func _init(hp: float) -> void:
		health = hp
		add_to_group(&"enemy")

	func damage_for(amount: float, _is_weakpoint: bool = false) -> float:
		return clampf(amount, 0.0, health)

	func apply_damage(amount: float, _source: Node = null) -> void:
		var dealt: float = damage_for(amount)
		health -= dealt
		damage_taken += dealt


class DummyTarget:
	extends Node3D
	var damage_taken: float = 0.0

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage_taken += amount


class DummyParry:
	extends Node

	func receive_attack(attack: Node, _target: Node, _from: Vector3) -> void:
		attack.parried.emit(self)


func fail(msg: String) -> void:
	_failed.append(msg)


func test_pouncer_bottle_blast_shows_one_number_per_damaged_enemy() -> void:
	var root := _make_root()
	var pouncer: Node3D = PouncerScene.instantiate()
	pouncer.set(&"ai_enabled", false)
	pouncer.set(&"apply_gravity", false)
	root.add_child(pouncer)
	var near := DummyEnemy.new(1000.0)
	near.position = Vector3(1.0, 0.0, 0.0)
	root.add_child(near)
	var weak := DummyEnemy.new(5.0) # takes less than the blast's damage
	weak.position = Vector3(-1.0, 0.0, 0.0)
	root.add_child(weak)
	var far := DummyEnemy.new(1000.0)
	far.position = Vector3(Tune.data.pouncer_explosion_radius_m + 10.0, 0.0, 0.0)
	root.add_child(far)
	var dead := DummyEnemy.new(0.0) # nothing left to take: no number
	dead.position = Vector3(0.0, 0.0, 1.0)
	root.add_child(dead)
	await _physics_frames(2)
	_listen()
	pouncer.call(&"_explode")
	_stop()
	_expect_hits("Pouncer blast", {near: Tune.data.pouncer_explosion_damage, weak: 5.0})
	if far.damage_taken > 0.0:
		fail("setup: the far enemy should be outside the blast")
	_free(root)


func test_kite_crash_shows_one_number_per_damaged_enemy() -> void:
	var root := _make_root()
	var kite: Node3D = KiteScene.instantiate()
	kite.set(&"ai_enabled", false)
	kite.position = Vector3(0.0, 6.0, 0.0)
	root.add_child(kite)
	var below := DummyEnemy.new(1000.0)
	below.position = Vector3(0.5, 0.0, 0.0)
	root.add_child(below)
	var weak := DummyEnemy.new(3.0)
	weak.position = Vector3(-0.5, 0.0, 0.0)
	root.add_child(weak)
	var far := DummyEnemy.new(1000.0)
	far.position = Vector3(Tune.data.kite_crash_radius_m + 10.0, 0.0, 0.0)
	root.add_child(far)
	await _physics_frames(2)
	_listen()
	kite.call(&"_crash_damage", Vector3(0.0, 0.4, 0.0))
	_stop()
	_expect_hits("Kite crash", {below: Tune.data.kite_crash_damage, weak: 3.0})
	if far.damage_taken > 0.0:
		fail("setup: the far enemy should be outside the crash")
	_free(root)


func test_parried_cable_lash_shows_the_anchor_damage() -> void:
	var root := _make_root()
	var cable: BossCable = CableScene.instantiate()
	root.add_child(cable)
	cable.set_process(false)
	cable.set_core_point(Vector3(0.0, 3.0, 0.0))
	var target := DummyTarget.new()
	target.add_to_group(&"player")
	target.position = Vector3(0.0, 0.0, 6.0)
	var abilities := Node.new()
	abilities.name = "Abilities"
	var parry := DummyParry.new()
	parry.name = "Parry"
	abilities.add_child(parry)
	target.add_child(abilities)
	root.add_child(target)
	var hp_before: float = cable.get_anchor_health()
	_listen()
	cable.lash(target)
	var t: float = 0.0
	var total: float = Tune.data.boss_cable_lash_tell_s + Tune.data.boss_cable_lash_swing_s \
			+ Tune.data.boss_cable_lash_whip_s + 0.2
	while t < total:
		cable.advance(0.02)
		t += 0.02
	_stop()
	var dealt: float = hp_before - cable.get_anchor_health()
	if dealt <= 0.0:
		fail("setup: the parry should damage the anchor")
	_expect_hits("parried lash", {cable: dealt})
	_free(root)


func test_pouncer_whistle_plays_on_the_sfx_bus() -> void:
	var pouncer: Node = PouncerScene.instantiate()
	var whistle: Node = pouncer.get_node_or_null(^"Whistle")
	if whistle == null:
		fail("the Pouncer has no Whistle node")
	elif whistle.get(&"bus") != &"SFX":
		fail("the Whistle plays on bus %s, expected SFX" % whistle.get(&"bus"))
	pouncer.free()


func _on_hit(target: Node, _point: Vector3, _normal: Vector3, damage: float, is_weakpoint: bool,
		is_rage_shot: bool) -> void:
	_hits.append({"target": target, "damage": damage, "weak": is_weakpoint, "rage": is_rage_shot})


func _listen() -> void:
	_hits.clear()
	Events.hit_landed.connect(_on_hit)


func _stop() -> void:
	if Events.hit_landed.is_connected(_on_hit):
		Events.hit_landed.disconnect(_on_hit)


## Exactly one `hit_landed` per expected target, with that target's dealt damage, and no others.
func _expect_hits(what: String, expected: Dictionary) -> void:
	for target: Node in expected:
		var mine: Array[Dictionary] = []
		for h: Dictionary in _hits:
			if h["target"] == target:
				mine.append(h)
		if mine.size() != 1:
			fail("%s: expected 1 hit_landed for %s, got %d" % [what, target.name, mine.size()])
			continue
		if not is_equal_approx(float(mine[0]["damage"]), float(expected[target])):
			fail("%s: number for %s shows %.1f, dealt %.1f" % [what, target.name, mine[0]["damage"], expected[target]])
		if mine[0]["weak"] or mine[0]["rage"]:
			fail("%s: indirect damage must not count as a weakpoint or Rage hit" % what)
	for h: Dictionary in _hits:
		if not expected.has(h["target"]):
			fail("%s: unexpected hit_landed for %s (%.1f)" % [what, h["target"], h["damage"]])


func _make_root() -> Node3D:
	var root := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	root.add_child(floor_body)
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	return root


func _free(root: Node3D) -> void:
	_stop()
	root.get_parent().remove_child(root)
	root.free()


func _physics_frames(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
