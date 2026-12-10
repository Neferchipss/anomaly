extends RefCounted
## #718: every enemy scene that a level wave resource spawns dies cleanly inside a real `Arena`.
## For body, weakpoint and satchel-blast kills it asserts: exactly one `Events.enemy_killed` with
## the right `by_weakpoint`; no attack-token lease left for the dead enemy (checked synchronously,
## before the pool's own pruning could hide a leak, also when killed mid-attack); the node frees
## itself within 5 s; the arena's remaining-enemy count drops by exactly one.

const ARENA_SCRIPT := preload("res://levels/arena/arena.gd")
const WAVE_SCRIPT := preload("res://levels/arena/arena_wave.gd")
const SPAWN_SCRIPT := preload("res://levels/arena/arena_wave_spawn.gd")
const STANDIN_SCENE := "res://levels/arena/arena_standin_enemy.tscn"
const LEVELS_DIR := "res://levels"
const FREE_WITHIN_MS := 5000
const KILL_WAIT_MS := 4000

enum Kill { BODY, WEAKPOINT, SATCHEL }

var _failed: Array[String] = []
var _killed: Array = [] # [enemy, by_weakpoint]


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_wave_enemy_dies_cleanly_in_the_arena() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scenes: Array[String] = _roster_scene_paths()
	if scenes.size() < 5:
		fail("expected at least the 5 D-001 enemy scenes in level waves, found %s" % [scenes])
	Events.enemy_killed.connect(_on_enemy_killed)
	for path: String in scenes:
		for kill: int in [Kill.BODY, Kill.WEAKPOINT, Kill.SATCHEL]:
			for mid_attack: bool in [false, true]:
				await _run_case(tree, path, kill, mid_attack)
	Events.enemy_killed.disconnect(_on_enemy_killed)


func _on_enemy_killed(enemy: Node, by_weakpoint: bool) -> void:
	_killed.append([enemy, by_weakpoint])


## Every distinct enemy scene named by any wave resource under `res://levels`.
func _roster_scene_paths() -> Array[String]:
	var out: Array[String] = []
	for tres: String in _find_tres(LEVELS_DIR):
		var res: Resource = load(tres)
		if res == null or res.get_script() != WAVE_SCRIPT:
			continue
		for entry: Variant in res.get("spawns"):
			var packed: PackedScene = entry.get("enemy_scene") as PackedScene if entry != null else null
			if packed == null or packed.resource_path == STANDIN_SCENE or out.has(packed.resource_path):
				continue
			var probe: Node = packed.instantiate()
			var is_enemy: bool = probe is EnemyBase # target dummies etc. are not roster enemies
			probe.free()
			if is_enemy:
				out.append(packed.resource_path)
	out.sort()
	return out


func _find_tres(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for sub: String in dir.get_directories():
		out.append_array(_find_tres(dir_path.path_join(sub)))
	for f: String in dir.get_files():
		if f.ends_with(".tres"):
			out.append(dir_path.path_join(f))
	return out


func _run_case(tree: SceneTree, scene_path: String, kill: int, mid_attack: bool) -> void:
	var enemy_name: String = scene_path.get_file().get_basename()
	var label: String = "%s %s%s" % [enemy_name, ["body", "weakpoint", "satchel"][kill], " mid-attack" if mid_attack else ""]
	var errors_before: int = _failed.size()
	_killed.clear()

	var world := Node3D.new()
	tree.root.add_child(world)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	world.add_child(floor_body)

	var player := CharacterBody3D.new()
	player.name = "PlayerStandIn"
	player.add_to_group(&"player")
	player.position = Vector3(0.0, 0.05, 12.0)
	world.add_child(player)

	var arena: Node3D = ARENA_SCRIPT.new()
	arena.name = "Arena"
	arena.arena_id = &"roster_lifecycle"
	var markers := Node3D.new()
	markers.name = "SpawnPoints"
	arena.add_child(markers)
	var enemy_marker := Marker3D.new()
	enemy_marker.name = "EnemyMarker"
	enemy_marker.position = Vector3(0.0, 0.05, -4.0)
	markers.add_child(enemy_marker)
	var filler_marker := Marker3D.new()
	filler_marker.name = "FillerMarker"
	filler_marker.position = Vector3(30.0, 0.05, -30.0)
	markers.add_child(filler_marker)
	var enemies := Node3D.new()
	enemies.name = "Enemies"
	arena.add_child(enemies)

	var enemy_entry: Resource = SPAWN_SCRIPT.new()
	enemy_entry.enemy_scene = load(scene_path)
	enemy_entry.count = 1
	enemy_entry.spawn_marker_names.assign([&"EnemyMarker"])
	var filler_entry: Resource = SPAWN_SCRIPT.new()
	filler_entry.enemy_scene = load(STANDIN_SCENE)
	filler_entry.count = 1
	filler_entry.spawn_marker_names.assign([&"FillerMarker"])
	var wave: Resource = WAVE_SCRIPT.new()
	wave.spawns.assign([enemy_entry, filler_entry])
	arena.waves.assign([wave])
	world.add_child(arena)
	await tree.physics_frame

	arena.start_arena(player)
	await tree.physics_frame
	await tree.physics_frame

	var enemy: EnemyBase = null
	for child: Node in enemies.get_children():
		if child is EnemyBase:
			enemy = child as EnemyBase
	if enemy == null:
		fail("%s: no EnemyBase spawned by the arena" % label)
		await _teardown(tree, world)
		return

	var pool: AttackTokenPool = AttackTokenPool.get_for_node(enemy)
	var kind: int = AttackTokenPool.AttackKind.RANGED if _is_ranged(enemy) else AttackTokenPool.AttackKind.MELEE
	if mid_attack:
		if not enemy.request_attack_token(kind):
			# AI may already hold the other kind; fall back to whichever the pool grants.
			kind = AttackTokenPool.AttackKind.MELEE if kind == AttackTokenPool.AttackKind.RANGED else AttackTokenPool.AttackKind.RANGED
			enemy.request_attack_token(kind)
		if not pool.has_token(enemy):
			fail("%s: could not put the enemy mid-attack (no token granted)" % label)

	var alive_before: int = arena.get_alive_enemy_count()
	var enemy_ref: WeakRef = weakref(enemy)
	var died_count: Array[int] = [0]
	enemy.died.connect(func(_s: Node, _w: bool) -> void: died_count[0] += 1)

	_do_kill(enemy, player, kill)

	# Pouncer-style deferred deaths finish a moment later; wait for the kill signal.
	var start_ms: int = Time.get_ticks_msec()
	while _kills_for(enemy).is_empty() and Time.get_ticks_msec() - start_ms < KILL_WAIT_MS:
		await tree.physics_frame
	var kills: Array = _kills_for(enemy)
	var expect_wp: bool = kill == Kill.WEAKPOINT
	if kills.size() != 1:
		fail("%s: expected exactly one Events.enemy_killed, got %d" % [label, kills.size()])
	elif bool(kills[0][1]) != expect_wp:
		fail("%s: by_weakpoint was %s, expected %s" % [label, kills[0][1], expect_wp])

	# Synchronous check: the pool's own pruning of dead holders must not be what saves us.
	if _lease_count(pool, enemy) != 0:
		fail("%s: leaked an attack token lease after death" % label)
	if pool.has_token(enemy):
		fail("%s: pool still reports a token for the dead enemy" % label)
	if arena.get_alive_enemy_count() != alive_before - 1:
		fail("%s: arena remaining count %d -> %d, expected a drop of exactly 1" % [
			label, alive_before, arena.get_alive_enemy_count()])

	# Free within 5 s, with no second kill signal on the way.
	start_ms = Time.get_ticks_msec()
	while enemy_ref.get_ref() != null and is_instance_valid(enemy_ref.get_ref()) \
			and Time.get_ticks_msec() - start_ms < FREE_WITHIN_MS:
		await tree.physics_frame
	if enemy_ref.get_ref() != null and is_instance_valid(enemy_ref.get_ref()):
		fail("%s: still in the scene %d ms after death" % [label, FREE_WITHIN_MS])
	if _killed.size() > 1:
		fail("%s: enemy_killed fired again while the corpse was cleaning up" % label)
	if died_count[0] != 1:
		fail("%s: enemy `died` emitted %d times" % [label, died_count[0]])
	if arena.get_alive_enemy_count() != alive_before - 1:
		fail("%s: arena count changed again while freeing (%d)" % [label, arena.get_alive_enemy_count()])
	if _stale_leases(pool) > 0:
		fail("%s: pool holds a lease for a freed enemy" % label)

	print("ROSTER %-14s %-9s %s -> %s" % [enemy_name, ["body", "weakpoint", "satchel"][kill],
			"mid-attack" if mid_attack else "idle      ",
			"ok" if _failed.size() == errors_before else "FAIL"])
	await _teardown(tree, world)


func _do_kill(enemy: EnemyBase, player: Node, kill: int) -> void:
	var dmg: Damageable = enemy.get_damageable()
	var lethal: float = enemy.get_effective_max_health() * 100.0 + 1000.0
	match kill:
		Kill.BODY:
			dmg.apply_damage(lethal, player, false)
		Kill.WEAKPOINT:
			dmg.apply_damage(lethal, player, true)
		Kill.SATCHEL:
			# Same sequence as `Satchel._damage_target_with_falloff` + `detonate()`: a lethal
			# non-weakpoint hit on the direct-child Damageable, then `Events.explosion`.
			dmg.apply_damage(lethal, player, false)
			Events.explosion.emit(enemy.global_position, Tune.data.satchel_radius_m,
					Tune.data.satchel_knockback_force, player)


func _is_ranged(enemy: Node) -> bool:
	var path: String = str(enemy.scene_file_path)
	return path.contains("scrap_kite") or path.contains("brute")


func _kills_for(enemy: Node) -> Array:
	var out: Array = []
	for k: Array in _killed:
		if k[0] == enemy:
			out.append(k)
	return out


func _lease_count(pool: AttackTokenPool, enemy: Node) -> int:
	var n: int = 0
	var leases: Array = pool.get(&"_leases")
	for lease: Variant in leases:
		if enemy == null or lease.attacker == enemy:
			n += 1
	return n


func _stale_leases(pool: AttackTokenPool) -> int:
	var n: int = 0
	var leases: Array = pool.get(&"_leases")
	for lease: Variant in leases:
		if not is_instance_valid(lease.attacker):
			n += 1
	return n


func _teardown(tree: SceneTree, world: Node) -> void:
	Engine.time_scale = 1.0
	if world.get_parent() != null:
		world.get_parent().remove_child(world)
	world.free()
	await tree.physics_frame
