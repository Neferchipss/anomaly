extends RefCounted
## Headless test for the boss phase checkpoints (Task #1308): dying in Phase 2 or 3 of the real boss
## hall restarts at that phase with the health, per-mode ammo and satchels held when it started, and
## with at least 1 satchel. Covers the Phase 2 and Phase 3 checkpoints, and the 0-satchel case.

const HeartScene := preload("res://enemies/boss/boss_heart.tscn")
const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"

var _heart: BossController
var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_phase_2_checkpoint_restores_loadout() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await _run_restart_case(tree, 2, 2, "phase 2 checkpoint, 2 satchels")


func test_phase_3_checkpoint_restores_loadout() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await _run_restart_case(tree, 3, 2, "phase 3 checkpoint, 2 satchels")


func test_zero_satchels_restart_with_one() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await _run_restart_case(tree, 2, 0, "phase 2 checkpoint, 0 satchels")
	await _run_restart_case(tree, 3, 0, "phase 3 checkpoint, 0 satchels")


## Holds a known loadout at the checkpoint, spends it, dies, restarts, and checks the result.
func _run_restart_case(tree: SceneTree, checkpoint: int, satchels_held: int, label: String) -> void:
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	# A death screen in the tree makes `Events.restart_requested` the restart, as in the real level.
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	tree.root.add_child(screen)

	var player: Node3D = stage.get_node("Player")
	var health: Node = player.get_node("Health")
	var gun: Node = player.get_node("Camera/MultiF")
	var satchel: Node = player.get_node("Abilities/Satchel")

	# Known loadout, held when the checkpoint phase starts.
	_heart.begin()
	_heart.start_phase(2)
	health.health = 40.0
	gun.restore_ammo({&"pistol": Vector2i(5, -1), &"rifle": Vector2i(7, 30), &"volley": Vector2i(2, 6)})
	satchel.set_satchel_count(satchels_held)
	_heart.start_phase(checkpoint) # the checkpoint is saved as the phase starts
	var want_health: float = maxf(health.health, Tune.data.player_max_health * Tune.data.respawn_health_floor_frac)
	var want_ammo: Dictionary = gun.ammo_snapshot()
	var want_satchels: int = maxi(satchels_held, 1)

	# Spend everything and die.
	satchel.set_satchel_count(0)
	gun.restore_ammo({&"pistol": Vector2i(0, -1), &"rifle": Vector2i(0, 0), &"volley": Vector2i(0, 0)})
	health.health = 5.0
	health.apply_damage(9999.0, null)
	if not health.is_dead:
		fail("%s: the player did not die" % label)
	await _ticks(tree, 2)

	Events.restart_requested.emit()
	await _ticks(tree, 2)

	if stage.get_phase() != checkpoint:
		fail("%s: restart put you in phase %d, want %d" % [label, stage.get_phase(), checkpoint])
	if health.is_dead:
		fail("%s: still dead after the restart" % label)
	if absf(health.health - want_health) > 0.01:
		fail("%s: health %.1f after restart, want %.1f" % [label, health.health, want_health])
	var got_ammo: Dictionary = gun.ammo_snapshot()
	for mode: StringName in want_ammo:
		if got_ammo.get(mode) != want_ammo[mode]:
			fail("%s: %s ammo %s after restart, want %s" % [label, mode, got_ammo.get(mode), want_ammo[mode]])
	if satchel.get_satchel_count() != want_satchels:
		fail("%s: %d satchels after restart, want %d" % [label, satchel.get_satchel_count(), want_satchels])

	tree.root.remove_child(screen)
	screen.free()
	_cleanup(tree, _heart)
	_cleanup(tree, stage)
	await _ticks(tree, 2)


func test_alive_restart_keeps_phase_start_loadout() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	tree.root.add_child(screen)
	var health: Node = stage.get_node("Player/Health")
	_heart.begin()
	health.health = 80.0
	_heart.start_phase(2)
	health.health = 5.0
	Events.restart_requested.emit()
	await _ticks(tree, 2)
	if absf(health.health - 80.0) > 0.01:
		fail("alive restart gave %.1f HP, want the phase-start 80" % health.health)
	tree.root.remove_child(screen)
	screen.free()
	_cleanup(tree, _heart)
	_cleanup(tree, stage)
	await _ticks(tree, 2)


func test_low_checkpoint_restores_the_floor() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	var screen := Node.new()
	screen.add_to_group(&"death_screen")
	tree.root.add_child(screen)
	var health: Node = stage.get_node("Player/Health")
	_heart.begin()
	health.health = 20.0
	_heart.start_phase(2)
	health.apply_damage(9999.0, null)
	await _ticks(tree, 2)
	Events.restart_requested.emit()
	await _ticks(tree, 2)
	if absf(health.health - Tune.data.player_max_health * Tune.data.respawn_health_floor_frac) > 0.01:
		fail("a 20 HP checkpoint restored %.1f, want the 50%% floor" % health.health)
	tree.root.remove_child(screen)
	screen.free()
	_cleanup(tree, _heart)
	_cleanup(tree, stage)
	await _ticks(tree, 2)


func test_paper_skin_restore_stays_under_the_cap() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var ideas: Node = tree.root.get_node("BadIdeas")
	var was_override: bool = ideas.debug_override
	var was_autosave: bool = ideas.autosave
	var was_active: bool = ideas.is_active(&"paper_skin")
	ideas.autosave = false
	ideas.debug_override = true
	ideas.set_active(&"paper_skin", true)

	var stage: BossHeartStage = await _load_stage(tree)
	if stage != null:
		var screen := Node.new()
		screen.add_to_group(&"death_screen")
		tree.root.add_child(screen)
		var health: Node = stage.get_node("Player/Health")
		var cap: float = health.max_health()
		var shown: Array[Vector2] = []
		var on_health := func(hp: float, max_hp: float) -> void:
			shown.append(Vector2(hp, max_hp))
		_heart.begin()
		health.health = 20.0
		_heart.start_phase(2)
		health.apply_damage(9999.0, null)
		await _ticks(tree, 2)
		Events.player_health_changed.connect(on_health)
		Events.restart_requested.emit()
		await _ticks(tree, 2)
		Events.player_health_changed.disconnect(on_health)
		if health.health > cap + 0.01:
			fail("Paper Skin: restore gave %.1f HP, above the %.1f cap" % [health.health, cap])
		if shown.is_empty() or not shown[-1].is_equal_approx(Vector2(cap, cap)):
			fail("Paper Skin: the HUD was told %s, want %.0f of %.0f" % [shown, cap, cap])
		tree.root.remove_child(screen)
		screen.free()
		_cleanup(tree, _heart)
		_cleanup(tree, stage)

	ideas.set_active(&"paper_skin", was_active)
	ideas.debug_override = was_override
	ideas.autosave = was_autosave
	await _ticks(tree, 2)


func _load_stage(tree: SceneTree) -> BossHeartStage:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		fail("failed to load %s" % SCENE_PATH)
		return null
	var inst: BossHeartStage = packed.instantiate() as BossHeartStage
	if inst == null:
		fail("root is not a BossHeartStage")
		return null
	tree.root.add_child(inst)
	_heart = HeartScene.instantiate()
	_heart.auto_advance = false
	tree.root.add_child(_heart)
	await _ticks(tree, 4)
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for _i: int in range(count):
		await tree.physics_frame
