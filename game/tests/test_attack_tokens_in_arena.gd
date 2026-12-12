extends RefCounted
## #1176: during a whole Level 1 Windmill Basin last wave (default tuning), the attack-token
## caps hold every frame and no enemy starts an attack while outside the camera frustum.

const SCENE_PATH := "res://levels/level1/l1_a2_windmill_basin.tscn"
const SAMPLE_SECONDS := 15.0
const MAX_FRAMES := 4000

var _failed: Array[String] = []
var _starts: Array = []  # [name, on_screen]
var _wired: Dictionary = {}
var _pool: AttackTokenPool
var _cam: Camera3D


func fail(msg: String) -> void:
	_failed.append(msg)


func test_default_rule_values() -> void:
	if Tune.data.enemy_attack_tokens_melee != 2:
		fail("enemy_attack_tokens_melee is %d, expected 2" % Tune.data.enemy_attack_tokens_melee)
	if Tune.data.enemy_attack_tokens_ranged != 1:
		fail("enemy_attack_tokens_ranged is %d, expected 1" % Tune.data.enemy_attack_tokens_ranged)
	if not Tune.data.enemy_attack_require_onscreen:
		fail("enemy_attack_require_onscreen is off, expected true")


func test_last_wave_respects_tokens_and_onscreen_rule() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var scene: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(scene)
	await _ticks(tree, 4)
	var arena: Node3D = scene.get_node("Arena")
	var player: Node3D = scene.get_node("Player")
	player.get_node("Rage").set_physics_process(false)
	_cam = player.get_node("Camera") as Camera3D
	_cam.make_current()
	_pool = AttackTokenPool.get_for_tree(tree)
	_pool.token_granted.connect(_on_token_granted)

	player.global_position = Vector3(0.0, 0.05, 10.2)
	await _ticks(tree, 4)
	# Skip to the last wave by killing each earlier wave.
	var last: int = int(arena.call("get_wave_count"))
	var guard: int = 0
	while int(arena.call("get_current_wave")) < last and guard < 40:
		guard += 1
		for e: Node in scene.get_node("Arena/Enemies").get_children():
			_kill(e, player)
		await _ticks(tree, 3)
	if int(arena.call("get_current_wave")) != last:
		fail("never reached the last wave (at %d of %d)" % [int(arena.call("get_current_wave")), last])
		_finish(tree, scene)
		return

	# The last wave now drops out of the north bay chutes, ~20 m from the entrance: walk into the arena so it engages (#1085).
	player.global_position = Vector3(0.0, 0.05, -2.0)
	var sim_s: float = 0.0
	var frames: int = 0
	var max_melee: int = 0
	var max_ranged: int = 0
	var yaw_flip_s: float = 0.0
	while sim_s < SAMPLE_SECONDS and frames < MAX_FRAMES:
		await tree.physics_frame
		var dt: float = get_physics_dt(tree)
		sim_s += dt
		frames += 1
		# Keep the player alive and keep turning the camera away from half the pack.
		yaw_flip_s += dt
		player.rotation.y = (PI * 0.5) if int(yaw_flip_s / 3.0) % 2 == 0 else (-PI * 0.5)
		_wire_new_enemies(scene.get_node("Arena/Enemies"))
		max_melee = maxi(max_melee, _pool.active_count(AttackTokenPool.AttackKind.MELEE))
		max_ranged = maxi(max_ranged, _pool.active_count(AttackTokenPool.AttackKind.RANGED))
		if max_melee > 2:
			fail("%d melee attacks active at once (frame %d)" % [max_melee, frames])
			break
		if max_ranged > 1:
			fail("%d ranged attacks active at once (frame %d)" % [max_ranged, frames])
			break
	if _starts.is_empty():
		fail("no attack started in %.1f s; the test proved nothing" % sim_s)
	for s: Array in _starts:
		if not bool(s[1]):
			fail("%s started an attack while off-screen" % str(s[0]))
	_finish(tree, scene)


func get_physics_dt(tree: SceneTree) -> float:
	return (1.0 / float(Engine.physics_ticks_per_second)) * Engine.time_scale


func _wire_new_enemies(container: Node) -> void:
	for e: Node in container.get_children():
		var id: int = e.get_instance_id()
		if _wired.has(id):
			continue
		_wired[id] = true
		if e.has_signal(&"swipe_tell_started"):
			e.connect(&"swipe_tell_started", func(_i: int, _d: float) -> void: _record(e))
		if e.has_signal(&"leap_started"):
			e.connect(&"leap_started", func(_p: Vector3) -> void: _record(e))
		if e.has_signal(&"harpoon_thrown"):
			e.connect(&"harpoon_thrown", func(_h: Node3D) -> void: _record(e))


func _on_token_granted(attacker: Node3D, _kind: int) -> void:
	# Judge on-screen at the moment the pool grants, with the camera transform the pool just used.
	if not is_instance_valid(attacker):
		return
	_starts.append([attacker.name, _on_screen(attacker)])


## A tell signal fires some frames after its grant (the camera may have yawed since), so it is
## judged by the grant record; only a tell with no token held at all is judged by the current view.
func _record(enemy: Node) -> void:
	if not is_instance_valid(enemy) or not (enemy is Node3D):
		return
	if _pool.has_token(enemy as Node3D):
		return
	_starts.append([enemy.name, _on_screen(enemy as Node3D)])


## Independent of the pool's own check, so a pool that always says "on screen" fails this test.
func _on_screen(enemy: Node3D) -> bool:
	var pt: Vector3 = enemy.global_position + Vector3(0.0, 1.0, 0.0)
	if enemy.has_method(&"get_attack_visibility_point"):
		pt = enemy.call(&"get_attack_visibility_point") as Vector3
	return not _cam.is_position_behind(pt) and _cam.is_position_in_frustum(pt)


func _kill(enemy: Node, source: Node) -> void:
	var dmg: Node = enemy.get_node_or_null("Damageable")
	if dmg != null and not enemy.is_queued_for_deletion():
		dmg.call("apply_damage", 100000.0, source, true)


func _finish(tree: SceneTree, scene: Node) -> void:
	if _pool != null and _pool.token_granted.is_connected(_on_token_granted):
		_pool.token_granted.disconnect(_on_token_granted)
	# get_for_tree() made this pool on /root (no current scene in tests). Free it, or every later
	# test file's enemies find it first and ignore their own arena's pool (test_brute ranged token).
	if _pool != null and is_instance_valid(_pool) and not scene.is_ancestor_of(_pool):
		_pool.get_parent().remove_child(_pool)
		_pool.free()
	_pool = null
	if scene.get_parent() == tree.root:
		tree.root.remove_child(scene)
	scene.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame
	# Claws drop out of SpawnChutes after a 0.7 s tell: let pending chute spawns land (#1085).
	for arena: Node in tree.root.find_children("Arena", "Node", true, false):
		var wait: int = 0
		while arena.has_method(&"get_pending_spawn_count") and int(arena.call(&"get_pending_spawn_count")) > 0 and wait < 300:
			wait += 1
			await tree.physics_frame
