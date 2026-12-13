extends RefCounted
## Which kills burst into gibs (#1579): the real `Satchel.detonate()` and the real Multi-F, on 40 HP targets.

const PLAYER_SCENE := preload("res://player/player.tscn")
const GORE_SCENE := preload("res://vfx/gore/gore_vfx.tscn")
const POUNCER_SCENE := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const DAMAGEABLE_SCRIPT := preload("res://combat/damageable.gd")

const HP := 40.0
const LOW_HP := 10.0

var _failed: Array[String] = []
var _kills: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func test_satchel_kill_gibs() -> void:
	await _run_satchel(true, false)


func test_satchel_kill_on_pouncer_gibs() -> void:
	await _run_satchel(true, true)


func test_rage_shot_body_kill_gibs() -> void:
	await _run_shot(true, &"pistol", true, 6.0, HP, true)
	await _run_shot(true, &"rifle", true, 6.0, LOW_HP, true)
	await _run_shot(true, &"volley", true, 12.0, LOW_HP, true)


func test_volley_body_kill_gibs_only_up_close() -> void:
	await _run_shot(true, &"volley", false, 6.0, HP, true)
	await _run_shot(true, &"volley", false, 12.0, LOW_HP, false)


func test_pistol_body_kill_does_not_gib() -> void:
	await _run_shot(true, &"pistol", false, 6.0, LOW_HP, false)


func test_gore_off_shows_no_gibs() -> void:
	await _run_satchel(false, false)
	await _run_shot(false, &"pistol", true, 6.0, HP, false)
	await _run_shot(false, &"volley", false, 6.0, HP, false)


func _run_satchel(gore_on: bool, pouncer: bool) -> void:
	var was_enabled: bool = Tune.data.gore_enabled
	Tune.data.gore_enabled = gore_on
	var ctx: Dictionary = await _make_world()
	var world: Node3D = ctx["world"]
	var player: Player = ctx["player"]
	player.position = Vector3(0.0, 0.05, 25.0)
	if pouncer:
		var enemy: EnemyBase = POUNCER_SCENE.instantiate() as EnemyBase
		enemy.ai_enabled = false
		enemy.position = Vector3(1.5, 0.05, 0.0)
		world.add_child(enemy)
	else:
		_add_target(world, Vector3(1.5, 1.0, 0.0), HP)
	await _ticks(3)

	var satchel: Node = player.get_node(^"Abilities/Satchel")
	satchel.throw_charge()
	var charge: Node3D = satchel.get_live_charge()
	var at := Vector3(0.0, 1.0, 0.0)
	charge.stick_at(at, Vector3.UP, null)
	charge.global_position = at
	await _ticks(2)
	_kills = 0
	satchel.detonate()
	_expect(ctx["gore"], gore_on, "satchel kill (%s, gore %s)" % ["Pouncer" if pouncer else "target", gore_on])
	_teardown(world, was_enabled)


## Fires one real Multi-F shot at a body whose front face is `distance` m along the aim.
func _run_shot(gore_on: bool, mode: StringName, rage: bool, distance: float, hp: float, expect_gibs: bool) -> void:
	var was_enabled: bool = Tune.data.gore_enabled
	Tune.data.gore_enabled = gore_on
	var ctx: Dictionary = await _make_world()
	var world: Node3D = ctx["world"]
	var player: Player = ctx["player"]
	var camera: Camera3D = player.get_node(^"Camera")
	var forward: Vector3 = -camera.global_basis.z
	# 3 x 3 m face, so every volley pellet lands
	_add_target(world, camera.global_position + forward * (distance + 0.3), hp, Vector3(3.0, 3.0, 0.6))
	await _ticks(3)

	var gun: Node = camera.get_node(^"MultiF")
	gun.set_mode(mode)
	gun.set(&"_rage_shot_ready", rage)
	_kills = 0
	gun.call(&"_shoot")
	_expect(ctx["gore"], expect_gibs,
			"%s%s body kill at %d m (gore %s)" % ["Rage " if rage else "", mode, int(distance), gore_on])
	_teardown(world, was_enabled)


func _expect(gore: Node, gibs: bool, what: String) -> void:
	var count: int = gore.get_active_gib_count()
	if _kills != 1:
		fail("setup: %s made %d kills" % [what, _kills])
	if gibs and (count < 4 or count > 8):
		fail("%s should burst 4-8 gibs, got %d" % [what, count])
	elif not gibs and count != 0:
		fail("%s should not gib, got %d" % [what, count])


func _on_killed(_enemy: Node, _by_weakpoint: bool) -> void:
	_kills += 1


func _make_world() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	world.add_child(_make_box_body(Vector3(100.0, 1.0, 100.0), Vector3(0.0, -0.5, 0.0)))
	var player: Player = PLAYER_SCENE.instantiate() as Player
	player.position = Vector3(0.0, 0.05, 0.0)
	world.add_child(player)
	var gore: Node = GORE_SCENE.instantiate()
	world.add_child(gore)
	tree.root.add_child(world)
	Events.enemy_killed.connect(_on_killed)
	await _ticks(8)
	return {"world": world, "player": player, "gore": gore}


func _make_box_body(size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)
	body.position = pos
	return body


func _add_target(world: Node3D, pos: Vector3, hp: float, size := Vector3(0.6, 0.6, 0.6)) -> void:
	var body: StaticBody3D = _make_box_body(size, pos)
	var health: Node = DAMAGEABLE_SCRIPT.new()
	health.name = "Damageable"
	health.max_health = hp
	body.add_child(health)
	world.add_child(body)


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _teardown(world: Node3D, gore_was_enabled: bool) -> void:
	Tune.data.gore_enabled = gore_was_enabled
	Events.enemy_killed.disconnect(_on_killed)
	world.get_parent().remove_child(world)
	world.free()
