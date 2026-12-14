extends RefCounted
## #1953: enemy introductions (first sight within 25 m, once per type and per save, closes by key
## and pad) and the Codex (locked entries stay hidden, weakpoints read from the enemy scenes).

const IntroScene := preload("res://ui/codex/enemy_intro.tscn")
const ScreenScene := preload("res://ui/codex/codex_screen.tscn")
const CodexScript := preload("res://autoload/enemy_codex.gd")
const SettingsScript := preload("res://ui/options/settings.gd")
const SAVE := "user://enemy_codex_test.cfg"
const TYPES: Array[StringName] = [&"jackal_claw", &"jackal_pouncer", &"scrap_kite", &"brute", &"herald"]

var _failed: Array[String] = []
var _spawned: Array[Node] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _add(node: Node) -> Node:
	_tree().root.add_child(node)
	_spawned.append(node)
	return node


func _make_codex(wipe: bool = true) -> Node:
	if wipe:
		DirAccess.remove_absolute(SAVE)
	var codex: Node = CodexScript.new()
	_add(codex)
	codex.set(&"save_path", SAVE)
	codex.call(&"load_from_disk")
	codex.set(&"intros_in_headless", true)
	return codex


func _intro(codex: Node) -> EnemyIntro:
	var intro: EnemyIntro = IntroScene.instantiate() as EnemyIntro
	intro.codex = codex
	_add(intro)
	intro.set_process(false) # tests drive `scan` and `_process` themselves
	return intro


## A stand-in enemy of `id`, `distance` m straight ahead of the camera.
func _enemy(id: StringName, distance: float) -> Node3D:
	var enemy := Node3D.new()
	enemy.scene_file_path = CodexEntries.find(id)["scene"]
	enemy.add_to_group(&"enemy")
	_add(enemy)
	enemy.global_position = Vector3(0.0, -1.0, -distance)
	return enemy


func _camera() -> void:
	var camera := Camera3D.new()
	_add(camera)
	camera.make_current()


func _cleanup() -> void:
	_tree().paused = false
	for node: Node in _spawned:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.free()
	_spawned.clear()
	DirAccess.remove_absolute(SAVE)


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


func _pad() -> InputEventJoypadButton:
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_X
	return pad


func test_within_25m_pauses_once_per_type() -> void:
	var codex: Node = _make_codex()
	_camera()
	var intro: EnemyIntro = _intro(codex)
	var far: Node3D = _enemy(&"jackal_claw", 27.0)
	intro.scan()
	if intro.is_open():
		fail("an enemy 27 m away must not be introduced")
	far.global_position = Vector3(0.0, -1.0, -24.0)
	intro.scan()
	if intro.showing_id() != &"jackal_claw" or not _tree().paused:
		fail("an unmet Claw at 24 m should pause the fight on its card")
	intro.close()
	if _tree().paused:
		fail("closing the card should resume the game")
	intro.scan()
	if intro.is_open():
		fail("the Claw was introduced twice")
	_enemy(&"brute", 10.0)
	intro.scan()
	if intro.showing_id() != &"brute":
		fail("a second type should be introduced after the first")
	_cleanup()


func test_once_per_save_survives_a_reload() -> void:
	var codex: Node = _make_codex()
	codex.call(&"mark_seen", &"herald")
	var again: Node = _make_codex(false)
	if not again.call(&"has_seen", &"herald"):
		fail("a seen enemy should be read back from the save")
	var data: Dictionary = again.call(&"export_data")
	again.call(&"import_data", {"seen": []})
	if again.call(&"has_seen", &"herald"):
		fail("import_data should replace everything")
	again.call(&"import_data", data)
	if not again.call(&"has_seen", &"herald"):
		fail("export_data -> import_data should round trip")
	_camera()
	var intro: EnemyIntro = _intro(again)
	_enemy(&"herald", 8.0)
	intro.scan()
	if intro.is_open():
		fail("an enemy met in this save must not be introduced again")
	_cleanup()


func test_closes_by_key_and_pad_only_after_half_a_second() -> void:
	var codex: Node = _make_codex()
	var intro: EnemyIntro = _intro(codex)
	for event: InputEvent in [_key(), _pad()]:
		intro.show_card(&"jackal_claw")
		intro._process(0.4)
		_tap(event)
		if not intro.is_open():
			fail("%s closed the card before 0.5 s" % event.get_class())
		intro._process(0.2)
		_send(event.duplicate(), true)
		if not intro.is_open():
			fail("the card should close on release, not on press")
		_send(event.duplicate(), false)
		if intro.is_open() or _tree().paused:
			fail("%s did not close the card and resume" % event.get_class())
	_cleanup()


func test_waits_out_parry_tell_grapple_and_death() -> void:
	var codex: Node = _make_codex()
	_camera()
	var intro: EnemyIntro = _intro(codex)
	_enemy(&"scrap_kite", 12.0)
	var events: Node = _tree().root.get_node(^"Events")

	var attack := Node.new()
	attack.add_to_group(ParryableAttack.GROUP)
	_add(attack)
	intro.scan()
	if intro.is_open():
		fail("introduced during a parry tell")
	attack.remove_from_group(ParryableAttack.GROUP)

	events.emit_signal(&"grapple_started", null)
	intro.scan()
	if intro.is_open():
		fail("introduced during a grapple")
	events.emit_signal(&"grapple_ended")

	events.emit_signal(&"player_died")
	intro.scan()
	if intro.is_open():
		fail("introduced during a death")
	events.emit_signal(&"player_respawned")

	intro.scan()
	if intro.showing_id() != &"scrap_kite":
		fail("the card should come once the danger is over")
	_cleanup()


func test_option_off_records_without_pausing() -> void:
	var codex: Node = _make_codex()
	_camera()
	var intro: EnemyIntro = _intro(codex)
	var settings: SettingsScript = SettingsScript.shared()
	settings.set_value(&"enemy_intros", false)
	_enemy(&"jackal_pouncer", 12.0)
	intro.scan()
	if intro.is_open() or _tree().paused:
		fail("introductions are off but the card opened")
	if not codex.call(&"has_seen", &"jackal_pouncer"):
		fail("a met enemy should still reach the Codex with introductions off")
	settings.set_value(&"enemy_intros", true)
	_cleanup()


func test_weakpoints_come_from_the_enemy_scenes() -> void:
	var view := EnemyModelView.new()
	_add(view)
	for entry: Dictionary in CodexEntries.ENTRIES:
		view.show_entry(entry)
		var expected: Array = entry["weakpoints"].keys()
		var found: Array = view.weakpoint_ids.duplicate()
		expected.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
		found.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
		if found != expected:
			fail("%s: model weakpoints %s, data words %s" % [entry["id"], found, expected])
		if view.model == null or view.model.find_children("*", "MeshInstance3D", true, false).is_empty():
			fail("%s has no model to turn" % entry["id"])
	if not _tree().get_nodes_in_group(&"enemy").is_empty():
		fail("the Codex model must not count as an enemy")
	_cleanup()


func test_codex_locked_entries_stay_hidden() -> void:
	var codex: Node = _make_codex()
	codex.call(&"mark_seen", TYPES[0])
	var screen: CodexScreen = ScreenScene.instantiate() as CodexScreen
	screen.codex = codex
	_add(screen)
	screen.open()
	var name_label: Label = screen.get_node("%NameLabel")
	var health: DotNumber = screen.get_node("%HealthNumber")
	if name_label.text != "JACKAL CLAW" or health.value != 60 or not health.is_visible_in_tree():
		fail("a met enemy should show its name and health, got '%s' / %d" % [name_label.text, health.value])
	screen.select(&"brute")
	for label_name: String in ["NameLabel", "LineLabel", "VoiceLabel", "WeakHeading", "WeakLine",
			"ParryHeading", "ParryLine"]:
		var label: Label = screen.get_node("%" + label_name) as Label
		if label.is_visible_in_tree() and (label.text.contains("BRUTE") or label.text.contains("drum")
				or label.text.contains("BACKHAND") or label.text.contains("horse")):
			fail("locked entry leaks text in %s: %s" % [label_name, label.text])
	if (screen.get_node("%HealthRow") as Control).is_visible_in_tree():
		fail("a locked entry must not show its health")
	if name_label.text != "???":
		fail("a locked entry should be named ???")
	var list: Node = screen.get_node("%List")
	var row: MetalPlate = list.get_node("brute") as MetalPlate
	if row.text.strip_edges() != "NOT MET YET" or row.kind != "shut":
		fail("a locked row should be a shut plate reading NOT MET YET, got %s '%s'" % [row.kind, row.text])
	var view: EnemyModelView = screen.model_view()
	for node: Node in view.model.find_children("*", "MeshInstance3D", true, false):
		var mat := (node as MeshInstance3D).material_override as StandardMaterial3D
		if mat == null or mat.albedo_color != EnemyModelView.UNMET:
			fail("locked model should be a plain silhouette: %s" % node.name)
			break
	for node: Node in view.viewport.get_children():
		if node is Label3D and (node as Label3D).visible:
			fail("a locked entry must not show its weakpoint")
	screen.close()
	if screen.is_open():
		fail("close() should hide the Codex")
	_cleanup()


func test_in_the_hud_pause_menu_and_title_screen() -> void:
	for path: String in ["res://ui/hud/hud.tscn", "res://ui/menu/main_menu.tscn", "res://ui/pause/pause_menu.tscn"]:
		var node: Node = (load(path) as PackedScene).instantiate()
		_add(node)
		await _tree().process_frame
		if path.ends_with("hud.tscn") and node.get_node_or_null(^"EnemyIntro") == null:
			fail("the HUD has no EnemyIntro")
		var button: Button = node.find_child("CodexButton", true, false) as Button
		var screen: CodexScreen = node.find_child("CodexScreen", true, false) as CodexScreen
		if button == null or screen == null:
			fail("%s has no CODEX button and page" % path)
		else:
			button.pressed.emit()
			if not screen.is_open():
				fail("%s: CODEX did not open the page" % path)
			screen.close()
		_tree().paused = false
		_cleanup()
