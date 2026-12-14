extends RefCounted
## Guided lessons (#1955): each opening step completes by doing the move, is skipped by walking on,
## gets a stronger hint after 20 s and never repeats; tool lessons do the same where the tool is given.

const SCENE_PATH := "res://levels/level1/l1_onboarding.tscn"
const PromptScript := preload("res://ui/hud/lesson_prompt.gd")
const ProgressScript := preload("res://player/progress.gd")
const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const SettingsScript := preload("res://ui/options/settings.gd")
const TEST_PATH := "user://lessons_test.cfg"
const OPENING: Array[StringName] = [&"move", &"jump", &"shoot", &"weakpoint", &"reload", &"parry"]
## z past which walking on skips a step (same order as OPENING).
const PAST_Z: Array[float] = [-34.0, -42.0, -68.0, -78.0, -95.0, -105.0]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int) -> void:
	for _i: int in n:
		await _tree().physics_frame


func _wipe() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)


## The street with its own HUD, saving lessons to the test file.
func _spawn() -> Node3D:
	var scene: Node3D = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	_tree().root.add_child(scene)
	var prompt: Node = _prompt()
	if prompt == null:
		fail("the HUD has no lesson prompt")
	else:
		prompt.set(&"progress", ProgressScript.new(TEST_PATH))
	await _frames(6)
	return scene


func _despawn(node: Node) -> void:
	for a: StringName in [&"jump", &"parry"]:
		Input.action_release(a)
	node.queue_free()
	await _frames(2)


func _prompt() -> Node:
	return _tree().get_first_node_in_group(&"lesson_prompt")


func _expect(id: StringName, action: StringName) -> void:
	var p: Node = _prompt()
	if p.call(&"current_id") != id or not bool(p.get(&"visible")):
		fail("expected the '%s' prompt, got '%s'" % [id, p.call(&"current_id")])
		return
	if action != &"":
		var key: String = InputGlyphsScript.get_action_label(action)
		if not String(p.get(&"text")).contains("[%s]" % key):
			fail("'%s' prompt must name [%s]: %s" % [id, key, p.get(&"text")])


func test_each_opening_step_completes_by_doing_the_move() -> void:
	_wipe()
	var scene: Node3D = await _spawn()
	if _prompt() == null:
		return
	var player := scene.get_node("Player") as CharacterBody3D
	_expect(&"move", &"move_forward")
	player.call(&"look", Vector2(40.0, 0.0))
	player.global_position += Vector3(0.0, 0.0, -5.0)
	await _frames(4)
	_expect(&"jump", &"jump")
	Input.action_press(&"jump")
	await _frames(4)
	Input.action_release(&"jump")
	await _frames(4)
	_expect(&"shoot", &"fire")
	var targets: Array[Node] = scene.get_node("Targets/Shoot").get_children()
	targets[0].call(&"apply_damage", 10.0, scene)
	await _frames(3)
	_expect(&"weakpoint", &"")
	for target: Node in targets:
		target.get_node("Damageable").call(&"apply_damage", 10.0, scene, true)
	await _frames(3)
	_expect(&"reload", &"reload")
	Events.reload_started.emit(&"pistol", 1.0)
	await _frames(3)
	_expect(&"parry", &"parry")

	# the held Claw: slow, harmless, and no free Claw while it is the lesson
	for group: String in ["Targets/Reload"]:
		for t: Node in scene.get_node(group).get_children():
			if t.has_method(&"apply_damage"):
				t.call(&"apply_damage", 10.0, scene)
	var trainer := scene.get_node("ParryTrainer") as Node3D
	var health: Node = player.get_node("Health")
	var hp_before: float = health.get(&"health")
	player.rotation.y = 0.0
	player.global_position = trainer.global_position + Vector3(0.0, 0.1, 2.5)
	# let a swing go by without parrying
	await _frames(200)
	if float(health.get(&"health")) != hp_before:
		fail("the held Claw's swipe must be harmless")
	if not scene.call(&"get_claws").is_empty():
		fail("no Claw may attack during the practice swing")
	_expect(&"parry", &"parry")
	var parry: Node = player.get_node("Abilities/Parry")
	for _i: int in 900:
		await _tree().physics_frame
		if bool(trainer.call(&"is_about_to_hit")):
			parry.call(&"press")
		if _prompt().call(&"current_id") == &"":
			break
	await _frames(6)
	for id: StringName in OPENING:
		if not bool(_prompt().call(&"is_done", id)):
			fail("step '%s' not done" % id)
	if scene.call(&"get_claws").is_empty():
		fail("the Claws come after the lesson")
	await _despawn(scene)


func test_walking_on_skips_every_step_and_nothing_repeats() -> void:
	_wipe()
	var scene: Node3D = await _spawn()
	if _prompt() == null:
		return
	var player := scene.get_node("Player") as CharacterBody3D
	for i: int in OPENING.size():
		_expect(OPENING[i], &"")
		player.global_position = Vector3(1.0, 0.1, PAST_Z[i])
		await _frames(4)
		if not bool(_prompt().call(&"is_done", OPENING[i])):
			fail("walking past %.0f must skip '%s'" % [PAST_Z[i], OPENING[i]])
	if _prompt().call(&"current_id") != &"":
		fail("no prompt after the last step")
	await _despawn(scene)
	# a replay / loaded game reads the same save
	var again: Node3D = await _spawn()
	if _prompt().call(&"current_id") != &"" or bool(_prompt().get(&"visible")):
		fail("a finished lesson came back: '%s'" % _prompt().call(&"current_id"))
	await _despawn(again)


func test_stronger_hint_after_20_seconds() -> void:
	_wipe()
	var scene: Node3D = await _spawn()
	if _prompt() == null:
		return
	var p: Node = _prompt()
	var first: String = p.get(&"text")
	p.call(&"step", 19.0)
	if p.get(&"text") != first:
		fail("hint got stronger before 20 s")
	p.call(&"step", 1.5)
	if p.get(&"text") == first:
		fail("no stronger hint after 20 s")
	await _despawn(scene)


func test_option_turns_the_lessons_off() -> void:
	_wipe()
	var settings: SettingsScript = SettingsScript.shared()
	settings.set_value(&"lessons", false)
	var scene: Node3D = await _spawn()
	if _prompt() != null and bool(_prompt().get(&"visible")):
		fail("lessons off, but a prompt shows")
	await _despawn(scene)
	settings.set_value(&"lessons", true)


func _bare_prompt() -> PromptScript:
	var p := PromptScript.new()
	p.progress = ProgressScript.new(TEST_PATH)
	_tree().root.add_child(p)
	await _frames(1)
	return p


func test_tool_lessons_show_where_given_and_end_when_used() -> void:
	_wipe()
	var p: PromptScript = await _bare_prompt()
	for row: Array in [[&"grapple", &"grapple"], [&"volley", &"mode_volley"], [&"satchel", &"satchel"]]:
		var tool: StringName = row[0]
		Events.tool_unlocked.emit(tool)
		var key: String = "[%s]" % InputGlyphsScript.get_action_label(row[1])
		if p.current_id() != tool or not p.text.contains(key):
			fail("'%s' lesson wrong: '%s' %s" % [tool, p.current_id(), p.text])
		match tool:
			&"grapple":
				Events.grapple_started.emit(null)
			&"volley":
				Events.weapon_fired.emit(&"volley", Vector3.ZERO, Vector3.FORWARD)
			&"satchel":
				Events.satchels_changed.emit(3)
				Events.satchels_changed.emit(2)
				Events.explosion.emit(Vector3.ZERO, 4.0, 10.0, null)
		if p.current_id() != &"" or not p.is_done(tool):
			fail("'%s' lesson must end when used once" % tool)
		Events.tool_unlocked.emit(tool)
		if p.current_id() != &"":
			fail("'%s' lesson repeated" % tool)

	# Rage: taught when the bar is first full, then the dash it allows
	Events.rage_changed.emit(Tune.data.rage_max * 0.5)
	if p.current_id() != &"":
		fail("no Rage lesson before the bar is full")
	Events.rage_changed.emit(Tune.data.rage_max)
	if p.current_id() != &"rage" or not p.text.contains("[%s]" % InputGlyphsScript.get_action_label(&"rage")):
		fail("Rage lesson wrong: %s" % p.text)
	Events.rage_activated.emit()
	if p.current_id() != &"dash" or not p.text.contains("[%s]" % InputGlyphsScript.get_action_label(&"dash")):
		fail("dash lesson must follow Rage: '%s' %s" % [p.current_id(), p.text])
	p.on_dashed(Vector3.FORWARD)
	if p.current_id() != &"" or not p.is_done(&"dash"):
		fail("dash lesson must end after one dash")
	if not p.progress.has_shown_hint(&"dash"):
		fail("the first-use dash hint must not repeat the lesson")
	p.queue_free()
	await _frames(2)


func test_every_tool_lesson_is_skipped_by_walking_on() -> void:
	_wipe()
	var p: PromptScript = await _bare_prompt()
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.add_to_group(&"player")
	_tree().root.add_child(player)
	for id: StringName in [&"grapple", &"volley", &"satchel", &"rage"]:
		if id == &"rage":
			Events.rage_changed.emit(Tune.data.rage_max)
		else:
			Events.tool_unlocked.emit(id)
		await _frames(3)
		await _tree().process_frame
		player.global_position.z -= 80.0
		await _tree().process_frame
		await _tree().process_frame
		if p.current_id() != &"" or not p.is_done(id):
			fail("walking on must skip '%s', still '%s'" % [id, p.current_id()])
	p.queue_free()
	player.queue_free()
	await _frames(2)


func test_no_first_use_hint_over_a_lesson() -> void:
	_wipe()
	var p: PromptScript = await _bare_prompt()
	var hints := FirstUseHints.new()
	hints.progress = p.progress
	_tree().root.add_child(hints)
	await _frames(1)
	Events.tool_unlocked.emit(&"grapple")
	if hints.try_show(&"parry"):
		fail("a first-use hint showed over a lesson")
	p.queue_free()
	hints.queue_free()
	await _frames(2)
