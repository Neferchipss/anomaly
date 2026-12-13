extends RefCounted
## Headless tests for Task #534: the Redline forks Second Round and Embers (D-005, proposal A §3).

const PLAYER := "res://player/player.tscn"
const DAMAGEABLE_SCRIPT := preload("res://combat/damageable.gd")
const HURTBOX_SCRIPT := preload("res://combat/hurtbox.gd")

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _rage: Node
var _gun: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_tuning_numbers() -> void:
	if not is_equal_approx(Tune.data.skill_second_round_damage, 100.0):
		fail("skill_second_round_damage must be 100")
	if Tune.data.skill_embers_kills != 3 or not is_equal_approx(Tune.data.skill_embers_restart, 30.0):
		fail("Embers must be 3 kills / 30")


func test_second_round_loads_half_strength_shot_once() -> void:
	await _setup([&"second_round"])
	_gun.call(&"set_mode", &"pistol")
	var first: Node = _enemy(Vector3(0.0, 1.7, -4.0), 500.0)
	var second: Node = _enemy(Vector3(0.0, 1.7, -4.0), 1000.0)
	second.get_parent().visible = true
	second.get_parent().position.x = 6.0  # out of the line until aimed
	await _ticks(2)
	await _activate()
	await _tap(&"fire")
	if not _gun.call(&"is_rage_shot_ready"):
		fail("a weakpoint kill by the Rage shot must load the bonus shot")
	# move the second enemy into the line, then take the bonus shot
	first.get_parent().queue_free()
	second.get_parent().position.x = 0.0
	await _ticks(40)  # the pistol's fire cooldown
	await _tap(&"fire")
	var hp: float = float(second.get(&"health"))
	if not is_equal_approx(hp, 750.0):
		fail("bonus shot must deal 250 on a weakpoint, enemy has %.1f of 1000" % hp)
	if _gun.call(&"is_rage_shot_ready"):
		fail("the bonus shot must not reload itself in the same activation")
	_done()


func test_second_round_needs_the_node() -> void:
	await _setup([])
	_gun.call(&"set_mode", &"pistol")
	_enemy(Vector3(0.0, 1.7, -4.0), 500.0)
	await _ticks(2)
	await _activate()
	await _tap(&"fire")
	if _gun.call(&"is_rage_shot_ready"):
		fail("without Second Round nothing is loaded")
	_done()


func test_second_round_needs_a_weakpoint_kill_by_the_rage_shot() -> void:
	await _setup([&"second_round"])
	_gun.call(&"set_mode", &"pistol")
	var tough: Node = _enemy(Vector3(0.0, 1.7, -4.0), 5000.0)
	await _ticks(2)
	await _activate()
	await _tap(&"fire")
	if _gun.call(&"is_rage_shot_ready"):
		fail("a hit that does not kill loads nothing")
	if tough.get(&"health") >= 5000.0:
		fail("test set-up: the enemy should have been hit")
	# a kill that did not come from the Rage shot
	Events.enemy_killed.emit(tough.get_parent(), true)
	if _gun.call(&"is_rage_shot_ready"):
		fail("a kill outside the Rage shot loads nothing")
	_done()


func test_second_round_reloads_once_per_activation() -> void:
	await _setup([&"second_round"])
	_gun.call(&"set_mode", &"pistol")
	_enemy(Vector3(0.0, 1.7, -4.0), 250.0)
	await _ticks(2)
	await _activate()
	await _tap(&"fire")
	if not _gun.call(&"is_rage_shot_ready"):
		fail("first weakpoint kill should load the bonus")
	_enemy(Vector3(0.0, 1.7, -4.0), 250.0)
	await _ticks(40)  # the pistol's fire cooldown
	await _tap(&"fire")  # bonus kills too (250 on weakpoint)
	if _gun.call(&"is_rage_shot_ready"):
		fail("the bonus shot's own kill must not load another")
	_done()


func test_second_round_works_on_a_kite_and_relights_the_hud_icon() -> void:
	await _setup([&"second_round"])
	_gun.call(&"set_mode", &"pistol")
	var kite: Node3D = (load("res://enemies/scrap_kite/scrap_kite.tscn") as PackedScene).instantiate()
	kite.position = Vector3(0.0, 1.7, -40.0)  # clear of the player until the shot
	_world.add_child(kite)
	kite.set_physics_process(false)
	var core: Node3D = null
	for n: Node in kite.find_children("*", "Area3D", true, false):
		if bool(n.get(&"is_weakpoint")):
			core = n as Node3D
	if core == null:
		fail("test set-up: the Kite has no core hurtbox")
		_done()
		return
	var hud: Node = (load("res://ui/hud/hud.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	await _ticks(2)
	await _activate()
	var bar: Node = hud.find_child("RageBar", true, false)
	# the core dead ahead of the camera, 5 m out
	kite.global_position += Vector3(0.0, 1.7, -5.0) - core.global_position
	await _tap(&"fire")
	await _ticks(60)
	if not _gun.call(&"is_rage_shot_ready"):
		fail("a Rage shot killing a Kite by its core must load the bonus shot")
	if not bool(bar.call(&"is_shot_lit")):
		fail("the HUD shot icon must be lit again when Second Round loads")
	hud.free()
	_done()


func test_embers_counts_kills_inside_one_rage() -> void:
	await _setup([&"embers"])
	var foe := Node.new()
	Events.enemy_killed.emit(foe, true)  # before Rage: does not count
	Events.enemy_killed.emit(foe, true)
	await _activate()
	Events.enemy_killed.emit(foe, false)  # not a weakpoint
	Events.enemy_killed.emit(foe, true)
	Events.enemy_killed.emit(foe, true)
	_end_rage()
	_expect_meter(0.0, "two weakpoint kills in the Rage")
	await _activate_again()
	for i: int in 3:
		Events.enemy_killed.emit(foe, true)
	if not is_equal_approx(float(_rage.get(&"meter")), 100.0):
		fail("Embers pays nothing while Rage is active")
	_end_rage()
	_expect_meter(30.0, "three weakpoint kills in the Rage")
	foe.free()
	_done()


func test_embers_needs_the_node() -> void:
	await _setup([])
	await _activate()
	var foe := Node.new()
	for i: int in 3:
		Events.enemy_killed.emit(foe, true)
	_end_rage()
	_expect_meter(0.0, "without Embers")
	foe.free()
	_done()


func test_embers_count_is_cleared_between_activations() -> void:
	await _setup([&"embers"])
	await _activate()
	var foe := Node.new()
	for i: int in 2:
		Events.enemy_killed.emit(foe, true)
	_end_rage()
	await _activate_again()
	Events.enemy_killed.emit(foe, true)
	_end_rage()
	_expect_meter(0.0, "kills of an earlier Rage must not carry over")
	foe.free()
	_done()


func _expect_meter(value: float, label: String) -> void:
	var m: float = float(_rage.get(&"meter"))
	if not is_equal_approx(m, value):
		fail("%s: expected meter %.1f, got %.1f" % [label, value, m])


func _setup(owned: Array) -> void:
	var skills: Node = (Engine.get_main_loop() as SceneTree).root.get_node(^"Skills")
	var dict: Dictionary = {}
	for id: StringName in owned:
		dict[id] = true
	skills.set(&"_owned", dict)
	_world = Node3D.new()
	_world.add_child(_box(Vector3(200.0, 1.0, 200.0), Vector3(0.0, -0.5, 0.0)))
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	(Engine.get_main_loop() as SceneTree).root.add_child(_world)
	_rage = _player.get_node(^"Rage")
	_gun = _player.get_node(^"Camera/MultiF")
	await _ticks(4)


func _done() -> void:
	Input.action_release(&"fire")
	Input.action_release(&"rage")
	var skills: Node = (Engine.get_main_loop() as SceneTree).root.get_node(^"Skills")
	skills.set(&"_owned", {})
	if _world != null:
		_world.free()
		_world = null


func _activate() -> void:
	Events.hit_landed.emit(_player, Vector3.ZERO, Vector3.UP, 1000.0, true, false)
	await _tap(&"rage")
	if not bool(_rage.get(&"is_active")):
		fail("test set-up: Rage should be active")


func _activate_again() -> void:
	await _activate()


func _end_rage() -> void:
	_rage.call(&"step", Tune.data.rage_duration_s + 1.0)


## An enemy with a weakpoint Hurtbox dead ahead (as in the Rage shape tests); returns its Damageable.
func _enemy(at: Vector3, max_hp: float) -> Node:
	var enemy := CharacterBody3D.new()
	enemy.position = at
	var body := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.8
	body.shape = sphere
	enemy.add_child(body)
	var health: Node = DAMAGEABLE_SCRIPT.new()
	health.set(&"max_health", max_hp)
	enemy.add_child(health)
	var wp := Area3D.new()
	wp.set_script(HURTBOX_SCRIPT)
	wp.set(&"is_weakpoint", true)
	wp.position = Vector3(0.0, 0.0, 0.35)
	var wp_shape := CollisionShape3D.new()
	var wp_sphere := SphereShape3D.new()
	wp_sphere.radius = 0.22
	wp_shape.shape = wp_sphere
	wp.add_child(wp_shape)
	enemy.add_child(wp)
	_world.add_child(enemy)
	return health


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	s.shape = shape
	b.add_child(s)
	b.position = at
	return b


func _ticks(count: int) -> void:
	for i: int in count:
		await (Engine.get_main_loop() as SceneTree).physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)
