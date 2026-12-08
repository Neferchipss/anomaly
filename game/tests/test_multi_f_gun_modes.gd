extends RefCounted
## D-002 gun modes (#219): range falloff, stowed reload, per-mode fire cooldown.

const PLAYER := "res://player/player.tscn"

var _failed: Array[String] = []
var _shots: Array[StringName] = []
var _hits: Array[float] = [] # damage per hit_landed
var _ammo: Array = [] # [mode, in_mag, reserve]
var _world: Node3D
var _wall: StaticBody3D
var _gun: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_rifle_falloff() -> void:
	await _check_falloff(&"rifle", {10.0: 12.0, 15.0: 12.0, 22.5: 9.0, 30.0: 6.0, 50.0: 6.0})


func test_volley_falloff() -> void:
	await _check_falloff(&"volley", {5.0: 14.0, 8.0: 14.0, 11.5: 8.75, 15.0: 3.5, 25.0: 3.5})


func test_pistol_has_no_falloff_or_spread() -> void:
	if Tune.data.pistol_spread_deg != 0.0:
		fail("pistol_spread_deg is %s" % Tune.data.pistol_spread_deg)
	await _check_falloff(&"pistol", {5.0: 30.0, 60.0: 30.0})


func test_falloff_applies_to_hurtbox_hits() -> void:
	await _setup()
	_wall.position.z = -100.0 # out of the way
	var enemy := Node3D.new()
	var health: Node = (load("res://combat/damageable.gd") as GDScript).new()
	health.name = "Damageable"
	enemy.add_child(health)
	var eye: Vector3 = (_gun.get_parent() as Node3D).global_position
	var part: StaticBody3D = _box(Vector3(6, 6, 1), Vector3(eye.x, eye.y, eye.z - 30.5))
	part.set_script(load("res://combat/hurtbox.gd"))
	enemy.add_child(part)
	_world.add_child(enemy)
	var spread: float = Tune.data.rifle_spread_deg
	Tune.data.rifle_spread_deg = 0.0
	_gun.call("set_mode", &"rifle")
	await _ticks(10)
	var before: float = health.get("health")
	_hits.clear()
	await _tap(&"fire")
	Tune.data.rifle_spread_deg = spread
	var lost: float = before - float(health.get("health"))
	if _hits.is_empty() or absf(_hits[0] - 6.0) > 0.02 or absf(lost - 6.0) > 0.02:
		fail("hurtbox at 30 m reported %s and lost %s, expected 6" % [_hits, lost])
	_done()


func test_reserve_maximums() -> void:
	await _setup()
	for pair: Array in [[&"pistol", -1], [&"rifle", 160], [&"volley", 24]]:
		if _gun.call("reserve", pair[0]) != pair[1]:
			fail("%s reserve %s, expected %s" % [pair[0], _gun.call("reserve", pair[0]), pair[1]])
	_done()


func test_stowed_mode_refills_from_reserve_after_the_delay() -> void:
	await _setup()
	_gun.call("set_mode", &"volley")
	await _tap(&"fire")
	_gun.call("set_mode", &"pistol")
	_ammo.clear()
	await _ticks(114) # 1.9 s
	_expect(&"volley", 5, 24, "before 2 s")
	await _ticks(8)
	_expect(&"volley", 6, 23, "after 2 s")
	if _ammo != [[&"volley", 6, 23]]:
		fail("expected one ammo_changed for the stowed volley, got %s" % [_ammo])
	_done()


func test_taking_a_mode_back_out_restarts_the_clock() -> void:
	await _setup()
	await _tap(&"fire")
	_gun.call("set_mode", &"rifle")
	await _ticks(90)
	_gun.call("set_mode", &"pistol")
	await _ticks(60)
	_expect(&"pistol", 11, -1, "while it is out")
	_gun.call("set_mode", &"rifle")
	await _ticks(90)
	_expect(&"pistol", 11, -1, "1.5 s after being put away again")
	await _ticks(35)
	_expect(&"pistol", 12, -1, "2 s after being put away again")
	_done()


func test_stowed_refill_is_limited_by_the_reserve() -> void:
	var normal: int = Tune.data.volley_reserve_max
	Tune.data.volley_reserve_max = 1
	await _setup()
	Tune.data.volley_reserve_max = normal
	_gun.call("set_mode", &"volley")
	await _tap(&"fire")
	await _ticks(55)
	await _tap(&"fire")
	_gun.call("set_mode", &"pistol")
	await _ticks(125)
	_expect(&"volley", 5, 0, "with one shell in reserve")
	_done()


func test_restored_checkpoint_still_refills_stowed_modes() -> void:
	await _setup()
	_gun.call("restore_ammo", {&"rifle": Vector2i(3, 100)})
	await _ticks(125)
	_expect(&"rifle", 40, 63, "2 s after restoring a part-empty stowed rifle")
	_done()


func test_switching_cannot_skip_the_volley_pump() -> void:
	await _setup()
	_gun.call("set_mode", &"volley")
	await _tap(&"fire") # 1 / 1.2 s = 50 ticks of cooldown
	_gun.call("switch_mode", &"pistol")
	await _ticks(2)
	_gun.call("switch_mode", &"volley")
	await _ticks(26) # switch delay over, pump not
	_shots.clear()
	await _tap(&"fire")
	if not _shots.is_empty():
		fail("volley fired again %s after swapping" % [_shots])
	await _ticks(25)
	await _tap(&"fire")
	if _shots != [&"volley"]:
		fail("volley did not fire once its own cooldown ended: %s" % [_shots])
	_done()


func test_another_mode_is_not_held_by_the_volley_cooldown() -> void:
	await _setup()
	_gun.call("set_mode", &"volley")
	await _tap(&"fire")
	_gun.call("set_mode", &"pistol")
	_shots.clear()
	await _tap(&"fire")
	if _shots != [&"pistol"]:
		fail("pistol was blocked by the volley's cooldown: %s" % [_shots])
	_done()


## `expected` maps a distance from the muzzle ray's origin (metres) to damage per hit.
## Spread is zeroed so every ray travels exactly that far.
func _check_falloff(mode: StringName, expected: Dictionary) -> void:
	var field: String = "%s_spread_deg" % mode
	var spread: float = Tune.data.get(field)
	Tune.data.set(field, 0.0)
	await _setup()
	_gun.call("set_mode", mode)
	var eye: Vector3 = (_gun.get_parent() as Node3D).global_position
	for distance: float in expected:
		_wall.position = Vector3(eye.x, eye.y, eye.z - distance - 0.5)
		await _ticks(60) # also lets the fire cooldown run out
		_hits.clear()
		await _tap(&"fire")
		if _hits.is_empty() or absf(_hits[0] - expected[distance]) > 0.02:
			fail("%s at %.1f m did %s, expected %s" % [mode, distance, _hits.slice(0, 1), expected[distance]])
	Tune.data.set(field, spread)
	_done()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.add_child(_box(Vector3(200, 1, 200), Vector3(0, -0.5, 0)))
	var player: Node3D = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(player)
	# a damageable wall, 1 m deep: the target of every shot
	_wall = _box(Vector3(6, 6, 1), Vector3(0, 2, -6))
	_wall.set_script(_wall_script())
	_world.add_child(_wall)
	tree.root.add_child(_world)
	_gun = player.find_children("MultiF", "", true, false)[0]
	await _ticks(10)
	_shots.clear()
	_hits.clear()
	_ammo.clear()
	Events.weapon_fired.connect(_on_fired)
	Events.hit_landed.connect(_on_hit)
	Events.ammo_changed.connect(_on_ammo)


func _wall_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends StaticBody3D\nfunc apply_damage(_amount: float, _source: Node) -> void:\n\tpass\n"
	script.reload()
	return script


func _done() -> void:
	Input.action_release(&"fire")
	Events.weapon_fired.disconnect(_on_fired)
	Events.hit_landed.disconnect(_on_hit)
	Events.ammo_changed.disconnect(_on_ammo)
	_world.get_parent().remove_child(_world)
	_world.free()


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	return body


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)


func _expect(mode: StringName, in_mag: int, reserve: int, when: String) -> void:
	var got: Array = [_gun.call("in_mag", mode), _gun.call("reserve", mode)]
	if got != [in_mag, reserve]:
		fail("%s ammo %s %s, expected %d/%d" % [mode, got, when, in_mag, reserve])


func _on_fired(mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	_shots.append(mode)


func _on_hit(_target: Node, _point: Vector3, _normal: Vector3, damage: float, _weak: bool, _rage: bool) -> void:
	_hits.append(damage)


func _on_ammo(mode: StringName, in_mag: int, reserve: int) -> void:
	_ammo.append([mode, in_mag, reserve])
