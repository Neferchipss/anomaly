extends RefCounted
## #2255: meeting an enemy flows out of the fight and back. The camera travels from the player's eyes (no
## jump in place, lens or direction), the Codex look (name plate, amber and cyan callouts, the short notes)
## sits on the live enemy, it returns by itself after about 2 s, and no plate covers the enemy at 16:9,
## 16:10 or 21:9.

const IntroScene := preload("res://ui/codex/enemy_intro.tscn")
const CodexScript := preload("res://autoload/enemy_codex.gd")
const SAVE := "user://enemy_intro_flow_test.cfg"
const TYPES: Array[StringName] = [&"jackal_claw", &"jackal_pouncer", &"scrap_kite", &"brute", &"herald"]
const STEP := 1.0 / 60.0
const EYES := Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 0.0))
const EYES_FOV := 90.0

var _failed: Array[String] = []
var _spawned: Array[Node] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _add(parent: Node, node: Node) -> Node:
	parent.add_child(node)
	_spawned.append(node)
	return node


## A player's view, an intro and a real, frozen enemy 12 m ahead, all in a window of `size`.
func _stage(id: StringName, size: Vector2i) -> Dictionary:
	DirAccess.remove_absolute(SAVE)
	var window := SubViewport.new()
	window.size = size
	_add(_tree().root, window)
	var codex: Node = CodexScript.new()
	_add(window, codex)
	codex.set(&"save_path", SAVE)
	codex.call(&"load_from_disk")
	codex.set(&"intros_in_headless", true)
	var eyes := Camera3D.new()
	_add(window, eyes)
	eyes.transform = EYES
	eyes.fov = EYES_FOV
	eyes.make_current()
	var enemy := (load(CodexEntries.find(id)["scene"]) as PackedScene).instantiate() as Node3D
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	_add(window, enemy)
	enemy.global_position = Vector3(0.0, 2.0 if id == &"scrap_kite" else 0.0, -12.0)
	enemy.rotation.y = PI
	var intro: EnemyIntro = IntroScene.instantiate() as EnemyIntro
	intro.codex = codex
	_add(window, intro)
	intro.set_process(false)
	return {"window": window, "intro": intro, "enemy": enemy, "eyes": eyes}


func _cleanup() -> void:
	for i: int in range(_spawned.size() - 1, -1, -1):
		var node: Node = _spawned[i]
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.free()
	_spawned.clear()
	_tree().paused = false
	DirAccess.remove_absolute(SAVE)


## Where the current camera is and how it looks.
func _view(window: SubViewport) -> Dictionary:
	var camera: Camera3D = window.get_camera_3d()
	return {"at": camera.global_position, "turn": camera.global_basis.get_rotation_quaternion(), "fov": camera.fov}


func _jump(a: Dictionary, b: Dictionary) -> String:
	var metres: float = (a["at"] as Vector3).distance_to(b["at"])
	var degrees: float = rad_to_deg((a["turn"] as Quaternion).angle_to(b["turn"]))
	var lens: float = absf(float(a["fov"]) - float(b["fov"]))
	return "" if metres < 1.2 and degrees < 14.0 and lens < 5.0 else \
			"%.2f m, %.1f deg, %.1f fov" % [metres, degrees, lens]


func test_the_camera_leaves_the_eyes_and_comes_back_without_a_jump() -> void:
	for id: StringName in TYPES:
		var stage: Dictionary = _stage(id, Vector2i(1280, 720))
		var intro: EnemyIntro = stage["intro"]
		var window: SubViewport = stage["window"]
		var enemy: Node3D = stage["enemy"]
		var start: Dictionary = _view(window)
		intro.play(id, enemy)
		var jump: String = _jump(start, _view(window))
		if jump != "":
			fail("%s: the first frame cuts away from the player's view (%s)" % [id, jump])
		if not enemy.visible:
			fail("%s: the enemy vanished before the camera got there" % id)
		var last: Dictionary = _view(window)
		var card_s := 0.0
		var total := 0.0
		var was_card := false
		while intro.is_open() and total < 20.0:
			var shot_playing: bool = intro.is_shot_playing()
			intro._process(STEP)
			total += STEP
			if intro.is_card_shown():
				card_s += STEP
				was_card = true
			var now: Dictionary = _view(window)
			# The entrance animations move their own camera as they like; only the joins must be smooth.
			if not (shot_playing and intro.is_shot_playing()):
				jump = _jump(last, now)
				if jump != "":
					fail("%s: the camera jumps at %.2f s (%s)" % [id, total, jump])
			last = now
		if intro.is_open():
			fail("%s: it never gave the game back" % id)
		if not was_card or card_s < 1.6 or card_s > 2.6:
			fail("%s: the Codex look held %.2f s, wanted about 2" % [id, card_s])
		var back: Dictionary = _view(window)
		if window.get_camera_3d() != stage["eyes"] or not (back["at"] as Vector3).is_equal_approx(EYES.origin) \
				or not is_equal_approx(back["fov"], EYES_FOV):
			fail("%s: the player's own view should be back" % id)
		if not enemy.visible or _tree().paused:
			fail("%s: the fight should resume with the enemy there" % id)
		_cleanup()


func test_the_codex_look_sits_on_the_live_enemy() -> void:
	for id: StringName in TYPES:
		var stage: Dictionary = _stage(id, Vector2i(1280, 720))
		var intro: EnemyIntro = stage["intro"]
		var enemy: Node3D = stage["enemy"]
		var entry: Dictionary = CodexEntries.find(id)
		intro.play(id, enemy)
		var t := 0.0
		while not intro.is_card_shown() and t < 12.0:
			intro._process(STEP)
			t += STEP
		for i: int in 40:
			intro._process(STEP)
		if not enemy.visible:
			fail("%s: the card should be on the live enemy" % id)
		var weak: Array = entry["weak_note"]
		if _text(intro, "%WeakHeading") != weak[0] or _text(intro, "%WeakLine") != weak[1]:
			fail("%s: the weak note should read %s" % [id, weak])
		var parry: Array = entry["parry_note"]
		var ends: Dictionary = intro.callout_ends()
		if not ends.has("weak"):
			fail("%s: no amber line to the weak point" % id)
		if parry.is_empty():
			if ends.has("parry"):
				fail("%s: it cannot be parried, so no cyan line" % id)
		elif not ends.has("parry") or _text(intro, "%ParryHeading") != parry[0]:
			fail("%s: no cyan line to the parry tell" % id)
		var screen := Rect2(Vector2.ZERO, Vector2(1280, 720))
		for key: String in ends:
			if not screen.has_point(ends[key]):
				fail("%s: the %s line ends off screen at %s" % [id, key, ends[key]])
		for label: Node in intro.find_children("*", "Label", true, false):
			var shown := label as Label
			if shown.is_visible_in_tree() and shown.text.length() > 40:
				fail("%s: a paragraph is still on screen: %s" % [id, shown.text])
		_cleanup()


func _text(intro: EnemyIntro, path: String) -> String:
	var label := intro.get_node_or_null(path) as Label
	return label.text if label != null and label.is_visible_in_tree() else ""


func test_no_plate_covers_the_enemy_on_three_screen_shapes() -> void:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1680, 720)]:
		for id: StringName in TYPES:
			var stage: Dictionary = _stage(id, size)
			var intro: EnemyIntro = stage["intro"]
			var enemy: Node3D = stage["enemy"]
			intro.play(id, enemy)
			var t := 0.0
			while not intro.is_card_shown() and t < 12.0:
				intro._process(STEP)
				t += STEP
			for i: int in 40:
				intro._process(STEP)
			var camera: Camera3D = (stage["window"] as SubViewport).get_camera_3d()
			var plates: Array[Rect2] = []
			for path: String in ["%NamePlate", "%WeakNote", "%ParryNote"]:
				var plate := intro.get_node_or_null(path) as Control
				if plate != null and plate.is_visible_in_tree():
					plates.append(plate.get_global_rect())
			if plates.size() < 2:
				fail("%s: expected the name and its note on screen" % id)
			var covered := ""
			for node: Node in enemy.find_children("*", "Skeleton3D", true, false):
				var skeleton := node as Skeleton3D
				for bone: int in skeleton.get_bone_count():
					var bone_name: String = skeleton.get_bone_name(bone)
					if id == &"scrap_kite" and bone_name.to_lower().contains("wing"):
						continue
					var at: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
					var on: Vector2 = camera.unproject_position(at)
					for rect: Rect2 in plates:
						if rect.has_point(on):
							covered = "%s at %s" % [bone_name, on]
			if covered != "":
				fail("%s at %s: a plate covers %s" % [id, size, covered])
			_cleanup()


func test_a_key_sends_it_back_to_the_gun() -> void:
	var stage: Dictionary = _stage(&"brute", Vector2i(1280, 720))
	var intro: EnemyIntro = stage["intro"]
	var window: SubViewport = stage["window"]
	var enemy: Node3D = stage["enemy"]
	intro.play(&"brute", enemy)
	for i: int in 90:
		intro._process(STEP)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	for pressed: bool in [true, false]:
		var event := key.duplicate() as InputEventKey
		event.pressed = pressed
		window.push_input(event)
	var last: Dictionary = _view(window)
	var total := 0.0
	while intro.is_open() and total < 1.0:
		intro._process(STEP)
		total += STEP
		var jump: String = _jump(last, _view(window))
		if jump != "":
			fail("the skip cuts back (%s)" % jump)
		last = _view(window)
	if intro.is_open() or window.get_camera_3d() != stage["eyes"] or not enemy.visible:
		fail("a key should send the camera straight back, took %.2f s" % total)
	_cleanup()


## #2287: a skip on the way out sends the HUD back from where it had got to, so it never blinks out first.
func test_a_skip_on_the_way_out_brings_the_hud_back_from_where_it_is() -> void:
	var stage: Dictionary = _stage(&"brute", Vector2i(1280, 720))
	var intro: EnemyIntro = stage["intro"]
	var window: SubViewport = stage["window"]
	var hud := Control.new()
	hud.name = "Root"
	_add(window, hud)
	hud.owner = window
	hud.unique_name_in_owner = true
	var home := Vector2(12.0, 34.0)
	var alpha := 0.9
	hud.position = home
	hud.modulate.a = alpha
	window.move_child(intro, -1)
	intro.play(&"brute", stage["enemy"])
	# Past the skip delay but well before the camera gets there: the HUD is part way out.
	var steps := 0
	while intro._open_s < EnemyIntro.SKIP_DELAY_S + 0.05 and steps < 120:
		intro._process(STEP)
		steps += 1
	if intro._phase != EnemyIntro.Phase.TRAVEL_OUT:
		fail("the test needs the skip to land on the way out")
		_cleanup()
		return
	var before_a: float = hud.modulate.a
	var before_y: float = hud.position.y
	if before_a >= alpha - 0.01:
		fail("the HUD should have started sliding out before the skip")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	for pressed: bool in [true, false]:
		var event := key.duplicate() as InputEventKey
		event.pressed = pressed
		window.push_input(event)
	intro._process(STEP)
	if not hud.visible or hud.modulate.a < before_a - 0.001 or hud.position.y > before_y + 0.001:
		fail("the HUD blinks out on the skip: alpha %.2f -> %.2f, y %.1f -> %.1f, visible %s" % [
				before_a, hud.modulate.a, before_y, hud.position.y, hud.visible])
	var total := 0.0
	while intro.is_open() and total < 2.0:
		intro._process(STEP)
		total += STEP
	if intro.is_open():
		fail("the skip should close the intro")
	if not hud.visible or not hud.position.is_equal_approx(home) or not is_equal_approx(hud.modulate.a, alpha):
		fail("the HUD should be back in place, at %s alpha %.2f" % [hud.position, hud.modulate.a])
	_cleanup()


## Found on the Shrike in the Hanging Derrick: a plate between the player and the shot's camera.
func test_the_camera_goes_over_cover_not_through_it() -> void:
	var stage: Dictionary = _stage(&"jackal_claw", Vector2i(1280, 720))
	var intro: EnemyIntro = stage["intro"]
	var window: SubViewport = stage["window"]
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 1.2, 0.3)
	shape.shape = box
	wall.add_child(shape)
	_add(window, wall)
	wall.global_position = Vector3(0.0, 0.6, -8.0)
	await _tree().physics_frame
	await _tree().physics_frame
	intro.play(&"jackal_claw", stage["enemy"])
	var space: PhysicsDirectSpaceState3D = window.find_world_3d().direct_space_state
	var last: Vector3 = window.get_camera_3d().global_position
	var hits: Array[String] = []
	var total := 0.0
	while intro.is_open() and total < 20.0:
		var shot_playing: bool = intro.is_shot_playing()
		intro._process(STEP)
		total += STEP
		var now: Vector3 = window.get_camera_3d().global_position
		var ray := PhysicsRayQueryParameters3D.create(last, now, 1, [(stage["enemy"] as CollisionObject3D).get_rid()])
		if not (shot_playing and intro.is_shot_playing()) and not space.intersect_ray(ray).is_empty():
			hits.append("%.2f s" % total)
		last = now
	if not hits.is_empty():
		fail("the camera went through the cover at %s" % ", ".join(hits))
	_cleanup()


## Found in the Overpass Plaza: the Drayman was aiming, and its long aim beam threw the last step off.
func test_an_aim_beam_does_not_pull_the_camera_off_the_enemy() -> void:
	var stage: Dictionary = _stage(&"brute", Vector2i(1280, 720))
	var intro: EnemyIntro = stage["intro"]
	var enemy: Node3D = stage["enemy"]
	var beam := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.1, 0.1, 60.0)
	beam.mesh = box
	enemy.get_node(^"VisualRoot").add_child(beam)
	beam.position = Vector3(10.0, 8.0, -30.0)
	intro.play(&"brute", enemy)
	var t := 0.0
	while not intro.is_card_shown() and t < 12.0:
		intro._process(STEP)
		t += STEP
	for i: int in 40:
		intro._process(STEP)
	var camera: Camera3D = (stage["window"] as SubViewport).get_camera_3d()
	var on: Vector2 = camera.unproject_position(enemy.global_position + Vector3.UP * 1.3)
	if not Rect2(460.0, 80.0, 760.0, 560.0).has_point(on):
		fail("the enemy should stay on the free right side, it is at %s" % on)
	if beam.layers & EntranceLight.LIT_LAYER != 0:
		fail("the aim beam is lit with the body, so it runs bright behind the notes")
	_cleanup()
