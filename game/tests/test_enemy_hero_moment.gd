extends RefCounted
## #2019: the frame round an enemy's entrance: all five types with and without a hero shot, the name
## slam, the skip, the press that never reaches the game, the wall fallback and the 0.6 s hold.

const IntroScene := preload("res://ui/codex/enemy_intro.tscn")
const CodexScript := preload("res://autoload/enemy_codex.gd")
const PLACEHOLDER := "res://ui/codex/proof/placeholder_hero_shot.tscn"
const SAVE := "user://enemy_hero_moment_test.cfg"
const TYPES: Array[StringName] = [&"jackal_claw", &"jackal_pouncer", &"scrap_kite", &"brute", &"herald"]
## The task's lengths: about 2 s Jackals, 3 s Kite, 5 s Brute and Herald.
const LENGTHS: Dictionary = {
	&"jackal_claw": 2.0, &"jackal_pouncer": 2.0, &"scrap_kite": 3.0, &"brute": 5.0, &"herald": 5.0,
}
const STEP := 0.05

var _failed: Array[String] = []
var _spawned: Array[Node] = []


## Counts presses that got past the introduction.
class Listener extends Node:
	var heard: int = 0

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
			heard += 1


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _add(node: Node) -> Node:
	_tree().root.add_child(node)
	_spawned.append(node)
	return node


func _intro() -> EnemyIntro:
	DirAccess.remove_absolute(SAVE)
	var codex: Node = CodexScript.new()
	_add(codex)
	codex.set(&"save_path", SAVE)
	codex.call(&"load_from_disk")
	codex.set(&"intros_in_headless", true)
	var intro: EnemyIntro = IntroScene.instantiate() as EnemyIntro
	intro.codex = codex
	_add(intro)
	intro.set_process(false) # tests drive `_process` themselves
	return intro


func _camera() -> Camera3D:
	var camera := Camera3D.new()
	_add(camera)
	camera.make_current()
	return camera


## A stand-in enemy 12 m ahead with a hitbox, turned to face the camera.
func _enemy(id: StringName) -> Node3D:
	var enemy := Node3D.new()
	enemy.scene_file_path = CodexEntries.find(id)["scene"]
	enemy.add_to_group(&"enemy")
	var hitbox := Area3D.new()
	hitbox.name = "Hitbox"
	enemy.add_child(hitbox)
	_add(enemy)
	enemy.global_position = Vector3(0.0, -1.0, -12.0)
	enemy.rotation.y = PI
	return enemy


func _with_shots(intro: EnemyIntro) -> void:
	for id: StringName in TYPES:
		intro.shot_paths[id] = PLACEHOLDER


func _without_shots(intro: EnemyIntro) -> void:
	for id: StringName in TYPES:
		intro.shot_paths[id] = "res://ui/codex/proof/no_such_shot.tscn"


## Drives the camera from the player's eyes to the shot (#2255).
func _arrive(intro: EnemyIntro) -> void:
	for i: int in 30:
		if intro.hero_shot() == null or intro.is_shot_playing() or intro.is_card_shown():
			return
		intro._process(0.05)


## Seconds until the card, driving the entrance by hand.
func _run_to_card(intro: EnemyIntro) -> float:
	var t := 0.0
	while not intro.is_card_shown() and t < 10.0:
		intro._process(STEP)
		t += STEP
	return t


func _send(event: InputEvent, pressed: bool) -> void:
	event.set(&"pressed", pressed)
	_tree().root.push_input(event)


func _tap(event: InputEvent) -> void:
	_send(event.duplicate(), true)
	_send(event.duplicate(), false)


func _key() -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	return key


func _click() -> InputEventMouseButton:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	return click


func _pad() -> InputEventJoypadButton:
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	return pad


func _cleanup() -> void:
	for node: Node in _spawned:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.free()
	_spawned.clear()
	_tree().paused = false
	DirAccess.remove_absolute(SAVE)


func test_all_five_play_without_a_hero_shot() -> void:
	var intro: EnemyIntro = _intro()
	_without_shots(intro)
	_camera()
	var slams: Array[StringName] = []
	intro.name_slammed.connect(func(id: StringName) -> void: slams.append(id))
	for id: StringName in TYPES:
		slams.clear()
		var enemy: Node3D = _enemy(id)
		intro.play(id, enemy)
		if not _tree().paused or intro.is_card_shown() or intro.hero_shot() != null:
			fail("%s: the fight should freeze on the spinning-model entrance" % id)
		if (intro.get_node("%NamePlate") as Control).visible:
			fail("%s: the name must not be there before it slams in" % id)
		var seconds: float = _run_to_card(intro)
		# The slow-down on the slam adds a fraction of a second.
		if seconds < LENGTHS[id] - STEP or seconds > LENGTHS[id] + 0.3:
			fail("%s: entrance took %.2f s, wanted about %.1f" % [id, seconds, LENGTHS[id]])
		if slams != [id] or not (intro.get_node("%NamePlate") as Control).visible:
			fail("%s: the name should slam in once, got %s" % [id, slams])
		if not intro.is_card_shown() or not _tree().paused:
			fail("%s: the card should hold the fight frozen" % id)
		intro._process(30.0)
		if not intro.is_open():
			fail("%s: the card must wait for a key" % id)
		intro._process(0.6)
		_tap(_key())
		if intro.is_open() or _tree().paused:
			fail("%s: a key did not leave the card" % id)
		enemy.remove_from_group(&"enemy")
	_cleanup()


func test_all_five_play_their_hero_shot() -> void:
	var intro: EnemyIntro = _intro()
	_with_shots(intro)
	var eyes: Camera3D = _camera()
	for id: StringName in TYPES:
		var enemy: Node3D = _enemy(id)
		intro.play(id, enemy)
		_arrive(intro)
		var shot: Node3D = intro.hero_shot()
		if shot == null:
			fail("%s: no hero shot" % id)
			continue
		if enemy.visible:
			fail("%s: the live enemy should be hidden under its shot" % id)
		if not shot.global_position.is_equal_approx(enemy.global_position) \
				or not shot.global_basis.is_equal_approx(enemy.global_basis):
			fail("%s: the shot should play where the enemy stands, facing as it does" % id)
		if _tree().root.get_camera_3d() != shot.get_node("Shot") or intro.is_in_own_world():
			fail("%s: the eyes should cut to the shot's camera" % id)
		if not shot.can_process():
			fail("%s: the shot must run while the fight is frozen" % id)
		var plate: Control = intro.get_node("%NamePlate")
		intro._process(0.9)
		if plate.visible:
			fail("%s: the name slammed before plate_at (1.0 s)" % id)
		intro._process(0.2)
		if not plate.visible:
			fail("%s: the name did not slam at plate_at" % id)
		_run_to_card(intro)
		var figure: Node3D = shot.get_node("Figure")
		if not figure.position.is_equal_approx(Vector3(0.0, 1.0, 0.0)):
			fail("%s: the card should hold the last pose" % id)
		intro.close()
		if _tree().root.get_camera_3d() != eyes or not enemy.visible or _tree().paused:
			fail("%s: closing should give back the player's eyes and the enemy" % id)
		if intro.hero_shot() != null:
			fail("%s: the shot should be gone" % id)
		enemy.remove_from_group(&"enemy")
	_cleanup()


## The enemy tasks' own shots, as each one lands: found at its path, played to the card, cleared away.
func test_the_real_shots_play_through() -> void:
	var intro: EnemyIntro = _intro()
	var eyes: Camera3D = _camera()
	for id: StringName in TYPES:
		var path: String = String(CodexEntries.find(id)["scene"]).get_base_dir() + "/hero_shot.tscn"
		if not ResourceLoader.exists(path):
			continue
		var enemy: Node3D = _enemy(id)
		intro.play(id, enemy)
		if intro.hero_shot() == null:
			fail("%s: %s does not follow the hero shot contract" % [id, path])
		else:
			var seconds: float = _run_to_card(intro)
			if not intro.is_card_shown():
				fail("%s: no card after %.1f s" % [id, seconds])
		intro.close()
		if _tree().root.get_camera_3d() != eyes or not enemy.visible or _tree().paused:
			fail("%s: closing should give back the player's eyes and the enemy" % id)
		enemy.remove_from_group(&"enemy")
	_cleanup()


func test_first_sight_plays_the_entrance_once() -> void:
	var intro: EnemyIntro = _intro()
	_with_shots(intro)
	_camera()
	_enemy(&"brute")
	intro.scan()
	if intro.showing_id() != &"brute" or intro.hero_shot() == null or intro.is_card_shown():
		fail("first sight should start the Brute's entrance")
	intro.close()
	intro.scan()
	if intro.is_open():
		fail("the Brute was introduced twice")
	_cleanup()


func test_a_press_skips_back_to_the_game_and_never_reaches_it() -> void:
	var intro: EnemyIntro = _intro()
	_with_shots(intro)
	_camera()
	var listener := Listener.new()
	_add(listener)
	for event: InputEvent in [_key(), _click(), _pad()]:
		intro.play(&"herald", _enemy(&"herald"))
		intro._process(0.1)
		_tap(event)
		for i: int in 20:
			intro._process(0.05)
		if not intro.is_open() or intro.is_card_shown():
			fail("%s skipped a mashed press in the first instant" % event.get_class())
		intro._process(0.3)
		_send(event.duplicate(), true)
		if not intro.is_shot_playing():
			fail("%s: the skip should wait for the release" % event.get_class())
		_send(event.duplicate(), false)
		for i: int in 20:
			intro._process(0.05)
		if intro.is_open() or _tree().paused:
			fail("%s did not send the camera back" % event.get_class())
	if listener.heard != 0:
		fail("%d presses got through to the game (the gun would fire)" % listener.heard)
	_cleanup()


func test_a_wall_on_the_camera_path_moves_the_shot_to_its_own_world() -> void:
	var intro: EnemyIntro = _intro()
	_with_shots(intro)
	var eyes: Camera3D = _camera()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 20.0, 0.4)
	shape.shape = box
	wall.add_child(shape)
	_add(wall)
	# The enemy faces the player, so its shot's camera stands about 3 m on the player's side of it.
	wall.global_position = Vector3(0.0, 0.0, -10.5)
	await _tree().physics_frame
	await _tree().physics_frame
	var enemy: Node3D = _enemy(&"scrap_kite")
	intro.play(&"scrap_kite", enemy)
	_arrive(intro)
	var shot: Node3D = intro.hero_shot()
	if shot == null or not intro.is_in_own_world():
		fail("a camera path through a wall should play in its own world")
	elif shot.get_world_3d() == eyes.get_world_3d() or not (intro.get_node("%HeroView") as TextureRect).visible:
		fail("the shot's own world should be on screen")
	intro.close()
	if intro.is_in_own_world() or (intro.get_node("%HeroView") as TextureRect).visible or not enemy.visible:
		fail("closing should drop the shot's world and show the enemy again")
	if _tree().root.get_camera_3d() != eyes:
		fail("the player's camera should still be current")
	_cleanup()


## A flyer's shot stands on the floor under it, not at its body (#2022).
func test_a_flying_enemys_shot_stands_on_the_floor() -> void:
	var intro: EnemyIntro = _intro()
	_with_shots(intro)
	_camera()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30.0, 1.0, 30.0)
	shape.shape = box
	ground.add_child(shape)
	_add(ground)
	ground.global_position = Vector3(0.0, -1.5, -12.0)
	await _tree().physics_frame
	await _tree().physics_frame
	var enemy: Node3D = _enemy(&"scrap_kite")
	enemy.global_position.y = 4.0
	intro.play(&"scrap_kite", enemy)
	var shot: Node3D = intro.hero_shot()
	if shot == null or not is_equal_approx(shot.global_position.y, -1.0):
		fail("the shot should stand on the floor at -1.0, got %s" % (shot.global_position if shot != null else null))
	intro.close()
	_cleanup()


func test_nobody_acts_for_06_s_after_the_card() -> void:
	var intro: EnemyIntro = _intro()
	_without_shots(intro)
	_camera()
	var enemy: Node3D = _enemy(&"jackal_claw")
	var hitbox: Area3D = enemy.get_node("Hitbox")
	intro.show_card(&"jackal_claw")
	intro.close()
	intro._process(0.5)
	if enemy.can_process():
		fail("the enemy could attack 0.5 s after the card")
	if hitbox.disable_mode != CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE:
		fail("a held enemy must still take shots")
	intro._process(0.15)
	if not enemy.can_process() or enemy.process_mode != Node.PROCESS_MODE_INHERIT:
		fail("the enemy should be itself again after 0.6 s")
	if hitbox.disable_mode != CollisionObject3D.DISABLE_MODE_REMOVE:
		fail("the hitbox's disable mode was not put back")
	_cleanup()


func test_the_hud_is_out_of_the_shot() -> void:
	var hud: CanvasLayer = (load("res://ui/hud/hud.tscn") as PackedScene).instantiate() as CanvasLayer
	_add(hud)
	await _tree().process_frame
	var intro: EnemyIntro = hud.get_node("EnemyIntro")
	var root: Control = hud.get_node("%Root")
	intro.play(&"herald")
	if root.visible:
		fail("the HUD should be hidden during an entrance")
	intro.close()
	if not root.visible:
		fail("the HUD should be back after it")
	_cleanup()
