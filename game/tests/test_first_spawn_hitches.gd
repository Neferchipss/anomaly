extends RefCounted
## #2165: the first spawn does not freeze the game. Two Claws from two chutes are built on different
## physics frames, and an unmet enemy's entrance is built when its wave starts, not on the cut.

const ArenaScript := preload("res://levels/arena/arena.gd")
const WaveScript := preload("res://levels/arena/arena_wave.gd")
const SpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")
const ChuteScene := preload("res://levels/props/spawn_chute.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const IntroScene := preload("res://ui/codex/enemy_intro.tscn")
const CodexScript := preload("res://autoload/enemy_codex.gd")
const SAVE := "user://enemy_codex_hitch_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## Level 1 arena 1's first wave shape: one Claw each from two chutes.
func _arena() -> Node3D:
	var root := Node3D.new()
	var arena: Node3D = ArenaScript.new()
	arena.name = "Arena"
	arena.set("prewarm_enabled", false)
	var points := Node3D.new()
	points.name = "SpawnPoints"
	for i: int in 2:
		var chute := ChuteScene.instantiate() as Node3D
		chute.name = "Chute%d" % i
		chute.position = Vector3(i * 6.0, 0.0, -8.0)
		points.add_child(chute)
	arena.add_child(points)
	var enemies := Node3D.new()
	enemies.name = "Enemies"
	arena.add_child(enemies)
	var spawn: Resource = SpawnScript.new()
	spawn.set("enemy_scene", ClawScene)
	spawn.set("count", 2)
	var spawns: Array[SpawnScript] = [spawn]
	var wave: Resource = WaveScript.new()
	wave.set("spawns", spawns)
	var waves: Array[WaveScript] = [wave]
	arena.set("waves", waves)
	root.add_child(arena)
	return root


func test_two_claws_from_two_chutes_are_built_on_two_frames() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var root: Node3D = _arena()
	tree.root.add_child(root)
	await tree.physics_frame
	var arena: Node3D = root.get_node("Arena")
	var enemies: Node = arena.get_node("Enemies")
	var built_on: Array[int] = []
	enemies.child_entered_tree.connect(func(_node: Node) -> void: built_on.append(Engine.get_physics_frames()))
	arena.call(&"start_arena", null)
	for i: int in int(Tune.data.spawn_chute_tell_s * Engine.physics_ticks_per_second) + 20:
		await tree.physics_frame
	if built_on.size() != 2:
		fail("expected 2 Claws, got %d" % built_on.size())
	elif built_on[1] - built_on[0] < 2:
		fail("both Claws were built within a frame of each other: physics frames %s" % [built_on])
	root.queue_free()
	await tree.physics_frame
	assert(_failed.is_empty(), "\n".join(_failed))


func test_warm_up_hands_its_entrance_to_the_intro() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var intro: EnemyIntro = IntroScene.instantiate() as EnemyIntro
	tree.root.add_child(intro)
	intro.set_process(false)
	var cover: Node = (load(ShaderWarmup.SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(cover)
	var level: Node3D = _arena()
	tree.root.add_child(level)
	var codex: Node = tree.root.get_node_or_null(^"EnemyCodex")
	var met: bool = codex != null and bool(codex.call(&"has_seen", &"jackal_claw"))
	await cover.call(&"warm_up", level)
	var shot: Node3D = intro.prebuilt_shot(&"jackal_claw")
	if met:
		if shot != null:
			fail("a met enemy needs no entrance")
	elif shot == null or shot.get_parent() != intro:
		fail("the warm-up did not hand its Claw entrance to the intro")
	elif shot.visible or shot.process_mode != Node.PROCESS_MODE_DISABLED:
		fail("the waiting entrance must be hidden and still")
	for node: Node in [level, cover, intro]:
		node.get_parent().remove_child(node)
		node.free()
	assert(_failed.is_empty(), "\n".join(_failed))


func test_entrance_is_built_when_the_wave_starts() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	DirAccess.remove_absolute(SAVE)
	var codex: Node = CodexScript.new()
	tree.root.add_child(codex)
	codex.set(&"save_path", SAVE)
	codex.call(&"load_from_disk")
	codex.set(&"intros_in_headless", true)
	var intro: EnemyIntro = IntroScene.instantiate() as EnemyIntro
	intro.codex = codex
	tree.root.add_child(intro)
	intro.set_process(false)
	var camera := Camera3D.new()
	tree.root.add_child(camera)
	camera.make_current()
	var root: Node3D = _arena()
	tree.root.add_child(root)
	await tree.physics_frame
	root.get_node("Arena").call(&"start_arena", null)
	await tree.process_frame
	await tree.process_frame
	var shot: Node3D = intro.prebuilt_shot(&"jackal_claw")
	if shot == null:
		fail("the Claw entrance was not built when its wave started")
	else:
		if shot.visible or shot.process_mode != Node.PROCESS_MODE_DISABLED:
			fail("the waiting entrance must be hidden and still")
		if not camera.current:
			fail("the waiting entrance took the camera")
		var claw := Node3D.new()
		tree.root.add_child(claw)
		claw.global_position = Vector3(0.0, 0.0, -6.0)
		intro.play(&"jackal_claw", claw)
		for i: int in 20: # woken when the camera gets there (#2255)
			intro._process(0.05)
		if intro.hero_shot() != shot:
			fail("the cut built a second entrance instead of using the waiting one")
		elif not shot.visible or shot.process_mode != Node.PROCESS_MODE_INHERIT:
			fail("the entrance was not woken for the cut")
		intro.close()
		claw.queue_free()
	for node: Node in [root, camera, intro, codex]:
		node.get_parent().remove_child(node)
		node.free()
	tree.paused = false
	DirAccess.remove_absolute(SAVE)
	assert(_failed.is_empty(), "\n".join(_failed))
