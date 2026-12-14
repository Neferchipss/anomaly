extends RefCounted
## #2290: the tutorial hall explains itself. In the assembled Level 1: the hall starts 18 m further in,
## the padlock gets its own prompt and nothing else's, the targets break apart, a real Jackal Claw behind
## a gate teaches the parry (two parries or five misses open it, and it never hurts).

const LEVEL := "res://levels/level1/level_1.tscn"
const PromptScript := preload("res://ui/hud/lesson_prompt.gd")
const ProgressScript := preload("res://player/progress.gd")
const TEST_PATH := "user://tutorial_hall_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int) -> void:
	for _i: int in n:
		await _tree().physics_frame


func _load() -> Node3D:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)
	var level: Node3D = (load(LEVEL) as PackedScene).instantiate()
	_tree().root.add_child(level)
	_prompt().set(&"progress", ProgressScript.new(TEST_PATH))
	await _frames(8)
	return level


func _free(level: Node) -> void:
	Input.action_release(&"parry")
	level.queue_free()
	await _frames(3)


func _prompt() -> Node:
	return _tree().get_first_node_in_group(&"lesson_prompt")


func test_hall_starts_further_in_and_padlock_has_its_own_prompt() -> void:
	var level: Node3D = await _load()
	var player := level.get_node("Player") as CharacterBody3D
	if player.global_position.z > -18.0:
		fail("the hall must start at least 18 m further in, player at z %.1f" % player.global_position.z)
	var lock := level.find_child("Padlock", true, false) as Node3D
	var pocket := level.find_child("Pocket", true, false) as SecretPocket
	# the door faces the player coming up the hall, the padlock on it, in front
	if pocket.global_basis.z.z < 0.99:
		fail("the pocket door must face the hall's start")
	var off: Vector3 = pocket.to_local(lock.global_position)
	if absf(off.x) > 0.1 or off.z < 0.2 or off.z > 0.6:
		fail("the padlock must hang on the door, is at %s from it" % off)
	if level.find_child("PadlockPost", true, false) != null:
		fail("the padlock's post beside the door must be gone")

	player.global_position = Vector3(0.0, 0.1, -23.0)
	player.look_at(Vector3(lock.global_position.x, 0.1, lock.global_position.z))
	await _frames(6)
	if _prompt().call(&"current_id") != &"padlock" or not String(_prompt().get(&"text")).contains("PADLOCK"):
		fail("looking at the padlock must say shoot it, got '%s' %s" % [_prompt().call(&"current_id"), _prompt().get(&"text")])

	# a shot on the amber disc opens it; the other lessons are untouched by that shot
	lock.get_node("Weakpoint").call(&"hit", 10.0, player)
	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
	await _frames(40)
	if not pocket.is_open:
		fail("the amber hit must open the pocket")
	for id: StringName in [&"shoot", &"weakpoint"]:
		if bool(_prompt().call(&"is_done", id)):
			fail("shooting the padlock must not use up the '%s' lesson" % id)
	if _prompt().call(&"current_id") == &"padlock":
		fail("the padlock prompt must go once it is open")
	if lock.global_position.y > 0.6:
		fail("the shot padlock must drop off the door, is at y %.2f" % lock.global_position.y)
	var stock: int = 0
	for node: Node in pocket.get_parent().get_children():
		if node is Area3D and pocket.to_local((node as Node3D).global_position).length() < 3.0:
			stock += 1
	if stock < 3:
		fail("something worth having must wait inside, found %d pickups" % stock)
	await _free(level)


func test_targets_break_apart_and_keep_their_prompt_until_gone() -> void:
	var level: Node3D = await _load()
	var player := level.get_node("Player") as CharacterBody3D
	player.global_position = Vector3(0.0, 0.1, -52.0)
	await _frames(6)
	if _prompt().call(&"current_id") != &"shoot" or not String(_prompt().get(&"text")).contains("SHOOT THE TARGETS"):
		fail("before the targets: expected the shoot prompt, got '%s'" % _prompt().call(&"current_id"))
	var targets: Array[Node] = level.get_node("Onboarding/Targets/Shoot").get_children()
	targets[0].get_node("Damageable").call(&"apply_damage", 10.0, player, true)
	await _frames(4)
	if not bool(targets[0].get(&"is_broken")) or (targets[0].get_node("Mesh") as Node3D).visible:
		fail("an amber hit must break the target apart")
	if _prompt().call(&"current_id") != &"weakpoint":
		fail("two targets still stand: the shooting prompt must stay, got '%s'" % _prompt().call(&"current_id"))
	for i: int in [1, 2]:
		targets[i].call(&"apply_damage", 10.0, player)
		await _frames(2)
		if bool(targets[i].get(&"is_broken")):
			fail("one body hit must not break a target")
		targets[i].call(&"apply_damage", 10.0, player)
		await _frames(2)
		if not bool(targets[i].get(&"is_broken")) or int(targets[i].get(&"collision_layer")) != 0:
			fail("two body hits must break a target and clear the way")
	await _frames(3)
	if _prompt().call(&"current_id") != &"reload":
		fail("with the targets gone the next lesson comes, got '%s'" % _prompt().call(&"current_id"))
	await _free(level)


func test_two_parries_open_the_gate() -> void:
	var level: Node3D = await _load()
	var trainer := level.get_node("Onboarding/ParryTrainer") as Node3D
	var claw := trainer.call(&"get_claw") as Node3D
	if not (claw is JackalClaw):
		fail("the parry teacher must be a real Jackal Claw")
	var player := await _at_gate(level, trainer)
	# the gate holds the player back
	Input.action_press(&"move_forward")
	await _frames(60)
	Input.action_release(&"move_forward")
	if player.global_position.z < trainer.global_position.z + 0.6:
		fail("the player walked through the closed gate to z %.1f" % player.global_position.z)

	var health: Node = player.get_node("Health")
	var hp: float = health.get(&"health")
	var parry: Node = player.get_node("Abilities/Parry")
	var cued: Array[bool] = []
	var slowest: Array[float] = [1.0]
	trainer.connect(&"cue", func(on: bool) -> void:
		cued.append(on)
		if on:
			slowest[0] = minf(slowest[0], Engine.time_scale))
	var presses: int = 0
	for _i: int in 1200:
		await _tree().physics_frame
		if not bool(trainer.call(&"is_closed")):
			break
		if bool(trainer.call(&"is_about_to_hit")) and bool(parry.call(&"press")):
			presses += 1
	if bool(trainer.call(&"is_closed")):
		fail("two good parries must open the gate (%d presses)" % presses)
	if presses != 2:
		fail("expected 2 parries to open it, took %d" % presses)
	if cued != [true, false]:
		fail("time must be held once, for the first swipe only: %s" % [cued])
	if slowest[0] > 0.1:
		fail("time was not slowed at the cue (scale %.2f)" % slowest[0])
	if float(health.get(&"health")) != hp:
		fail("the held Claw must never hurt")
	await _frames(90)
	if Engine.time_scale != 1.0:
		fail("time scale left at %.2f" % Engine.time_scale)
	Input.action_press(&"move_forward")
	await _frames(70)
	Input.action_release(&"move_forward")
	if player.global_position.z > trainer.global_position.z:
		fail("the open gate still blocks, player at z %.1f" % player.global_position.z)
	await _free(level)


func test_a_player_who_keeps_missing_is_let_through() -> void:
	var level: Node3D = await _load()
	var trainer := level.get_node("Onboarding/ParryTrainer") as Node3D
	var player := await _at_gate(level, trainer)
	var health: Node = player.get_node("Health")
	var hp: float = health.get(&"health")
	for _i: int in 2400:
		await _tree().physics_frame
		if not bool(trainer.call(&"is_closed")):
			break
	if bool(trainer.call(&"is_closed")):
		fail("never pressing must still open the gate")
	if float(health.get(&"health")) != hp:
		fail("missed swipes must not hurt")
	if not bool(_prompt().call(&"is_done", &"parry")):
		fail("letting through ends the lesson")
	await _free(level)


## Stands the player at the gate, facing the Claw, with the earlier lessons done.
func _at_gate(level: Node3D, trainer: Node3D) -> CharacterBody3D:
	for id: StringName in [&"move", &"jump", &"shoot", &"weakpoint", &"reload", &"padlock"]:
		_prompt().call(&"finish", id)
	var player := level.get_node("Player") as CharacterBody3D
	player.global_position = trainer.global_position + Vector3(0.0, 0.1, 1.8)
	player.rotation.y = 0.0
	await _frames(4)
	return player
