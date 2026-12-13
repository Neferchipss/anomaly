extends RefCounted
## #2033: the Codex and the Ledger in the Deadpump look. The callout lines stay on the enemy's body
## part (weak point, parry tell) while the model turns; the scientist's lines are word for word; an
## unmet enemy shows no callouts; the Brute's parry callout sits where its real tell does; both pages
## fit 1280x720, 1920x1080 and 2560x1080 with nothing off screen, overlapping or cut short.

const ScreenScene := preload("res://ui/codex/codex_screen.tscn")
const LedgerScene := preload("res://ui/ledger/ledger_page.tscn")
const FAKE_PATH := "user://test_codex_deadpump_fake_enemy.tscn"
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1080)]
## The story council's lines, as posted on #2033.
const VOICE: Dictionary = {
	&"jackal_claw": "The masks were so we wouldn't recognise them. Some of them are staff now.",
	&"jackal_pouncer": "One bottle got him walking. Somebody upstairs asked what two would do.",
	&"scrap_kite": "We never tested on birds. They ate what we threw out.",
	&"brute": "Half man, half horse, one drum between them. Only one half complained.",
	&"herald": "Used to run the morning briefing. Still likes everyone connected. Break it first.",
	&"boss_heart": "Nobody ever found what it was pumping for.",
}

var _failed: Array[String] = []
var _spawned: Array[Node] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _ticks(count: int) -> void:
	for i: int in range(count):
		await _tree().process_frame


func _keep(node: Node) -> Node:
	_spawned.append(node)
	return node


func _cleanup() -> void:
	for node: Node in _spawned:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.free()
	_spawned.clear()
	DirAccess.remove_absolute(FAKE_PATH)


func _viewport(size: Vector2i) -> SubViewport:
	var sub := SubViewport.new()
	sub.size = size
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_tree().root.add_child(sub)
	_keep(sub)
	return sub


## A Codex stand-in that has met every id in `met`.
func _codex(met: Array) -> Node:
	var script := GDScript.new()
	script.source_code = "extends Node\nvar met: Array = []\nfunc has_seen(id: StringName) -> bool:\n\treturn met.has(id)\n"
	script.reload()
	var node := Node.new()
	node.set_script(script)
	node.set(&"met", met)
	return _keep(node)


## A small enemy with a weakpoint up front and a parry tell on one side, saved to FAKE_PATH so
## `EnemyModelView.show_entry` loads it like a real enemy scene (no art needed).
func _fake_entry() -> Dictionary:
	var weak_script := GDScript.new()
	weak_script.source_code = "extends Node3D\nvar weakpoint_id: StringName = &\"core\"\nvar is_weakpoint: bool = true\n"
	weak_script.reload()
	var root := Node3D.new()
	root.name = "FakeEnemy"
	var body := MeshInstance3D.new()
	body.name = "Body"
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 2.0, 1.0)
	body.mesh = box
	body.position = Vector3(0.0, 1.0, 0.0)
	root.add_child(body)
	body.owner = root
	var weak := Node3D.new()
	weak.name = "Core"
	weak.set_script(weak_script)
	weak.position = Vector3(0.0, 1.6, -0.5)
	root.add_child(weak)
	weak.owner = root
	var tell := Node3D.new()
	tell.name = "ParryTell"
	tell.position = Vector3(0.5, 0.8, 0.0)
	root.add_child(tell)
	tell.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	ResourceSaver.save(packed, FAKE_PATH)
	return {
		"id": &"fake", "name": "FAKE", "intro": false, "scene": FAKE_PATH, "health": &"jackal_claw_max_health",
		"line": "A test enemy.", "weakpoints": {&"core": "The core"}, "beat": "",
		"weak_note": ["SHOOT THE CORE", "Its weak point"], "parry_note": ["PARRY THE ARM", "It flashes cyan"],
		"parry": {"node": &"ParryTell"}, "voice_line": "A test line.",
	}


func test_voice_lines_are_word_for_word() -> void:
	for entry: Dictionary in CodexEntries.ENTRIES:
		var want: String = VOICE.get(entry["id"], "")
		if want == "":
			fail("no story council line for %s" % entry["id"])
		elif entry.get("voice_line", "") != want:
			fail("%s voice line differs: '%s'" % [entry["id"], entry.get("voice_line", "")])


func test_every_entry_has_its_callout_notes() -> void:
	for entry: Dictionary in CodexEntries.ENTRIES:
		var weak: Array = entry.get("weak_note", [])
		if weak.size() != 2 or str(weak[0]).is_empty() or str(weak[1]).is_empty():
			fail("%s needs a weak point heading and line" % entry["id"])
		var parry: Array = entry.get("parry_note", [])
		var spec: Dictionary = entry.get("parry", {})
		if parry.is_empty() != spec.is_empty():
			fail("%s: a parry note needs a parry place and the other way round" % entry["id"])


func test_brute_parry_callout_sits_on_its_real_tell() -> void:
	var brute: Script = load("res://enemies/brute/brute.gd")
	var visual: Script = load("res://enemies/brute/brute_visual.gd")
	var want: Vector3 = brute.get_script_constant_map()["MUZZLE_LOCAL"] \
			- visual.get_script_constant_map()["ARM_PIVOT"] + Vector3(0.0, 0.0, 0.8)
	var spec: Dictionary = CodexEntries.find(&"brute")["parry"]
	if not (spec.get("offset", Vector3.ZERO) as Vector3).is_equal_approx(want):
		fail("Brute parry offset %s, its BarrelParryTell sits at %s" % [spec.get("offset"), want])


func test_callouts_stay_on_the_body_while_the_model_turns() -> void:
	var sub: SubViewport = _viewport(Vector2i(1280, 720))
	var screen: CodexScreen = ScreenScene.instantiate() as CodexScreen
	screen.codex = _codex([&"fake"])
	screen.entries = [_fake_entry()]
	sub.add_child(screen)
	screen.open()
	await _ticks(3)
	var view: EnemyModelView = screen.model_view()
	var slot: Rect2 = (screen.get_node("%ViewSlot") as Control).get_global_rect()
	var callouts: Control = screen.get_node("%Callouts") as Control
	var before: Dictionary = screen.callout_ends()
	for turn: int in range(3):
		var ends: Dictionary = screen.callout_ends()
		if not ends.has("weak") or not ends.has("parry"):
			fail("turn %d: both callouts should show on a met enemy, got %s" % [turn, ends.keys()])
			break
		var tell: Node3D = view.model.find_child("ParryTell", true, false) as Node3D
		var core: Node3D = view.model.find_child("Core", true, false) as Node3D
		for pair: Array in [["parry", tell], ["weak", core]]:
			var want: Vector2 = callouts.get_global_transform().affine_inverse() \
					* (view.get_global_transform() * view.project((pair[1] as Node3D).global_position))
			if (ends[pair[0]] as Vector2).distance_to(want) > 1.0:
				fail("turn %d: %s callout ends at %s, the body part is at %s" % [turn, pair[0], ends[pair[0]], want])
			var global: Vector2 = callouts.get_global_transform() * (ends[pair[0]] as Vector2)
			if not slot.grow(1.0).has_point(global):
				fail("turn %d: %s callout end %s is outside the model view %s" % [turn, pair[0], global, slot])
		view.turn(0.5, 0.1)
		await _ticks(1)
	var after: Dictionary = screen.callout_ends()
	if before.has("parry") and after.has("parry") and (before["parry"] as Vector2).distance_to(after["parry"]) < 4.0:
		fail("turning the model should move the parry callout with it")
	var starts: Dictionary = screen.callout_starts()
	for key: String in ["weak", "parry"]:
		var note: Control = screen.get_node("%WeakNote" if key == "weak" else "%ParryNote") as Control
		var start: Vector2 = callouts.get_global_transform() * (starts.get(key, Vector2.ZERO) as Vector2)
		if not note.get_global_rect().grow(1.0).has_point(start):
			fail("the %s line should start on its note" % key)
	screen.close()
	_cleanup()


func test_unmet_enemy_has_no_callouts_or_notes() -> void:
	var sub: SubViewport = _viewport(Vector2i(1280, 720))
	var screen: CodexScreen = ScreenScene.instantiate() as CodexScreen
	screen.codex = _codex([])
	screen.entries = [_fake_entry()]
	sub.add_child(screen)
	screen.open()
	await _ticks(2)
	if not screen.callout_ends().is_empty():
		fail("an unmet enemy must not point at its weak point or tell")
	for note_name: String in ["WeakNote", "ParryNote", "VoiceLabel", "HealthRow"]:
		if (screen.get_node("%" + note_name) as Control).is_visible_in_tree():
			fail("an unmet enemy must not show %s" % note_name)
	var row: MetalPlate = screen.get_node("%List").get_child(0) as MetalPlate
	if row.text != "NOT MET YET" or row.kind != "shut":
		fail("an unmet row should be a shut plate reading NOT MET YET")
	screen.close()
	_cleanup()


func test_focused_row_is_the_one_glow() -> void:
	var sub: SubViewport = _viewport(Vector2i(1280, 720))
	var screen: CodexScreen = ScreenScene.instantiate() as CodexScreen
	screen.codex = _codex([&"jackal_claw", &"scrap_kite"])
	sub.add_child(screen)
	screen.open()
	await _ticks(2)
	var glowing: Array[String] = []
	for node: Node in screen.find_children("*", "", true, false):
		if node.has_method(&"is_glowing") and bool(node.call(&"is_glowing")):
			glowing.append(String(node.name))
		elif node is PlateLabel and bool(node.get(&"glow")):
			glowing.append(String(node.name))
	if glowing != ["jackal_claw"]:
		fail("only the focused row should glow, got %s" % [glowing])
	screen.close()
	_cleanup()


## Every real entry's words (the longest name, notes and lines) on the stand-in model, so the
## layout is checked without the enemies' art.
func test_codex_fits_every_window() -> void:
	_fake_entry()
	var met: Array = []
	var entries: Array[Dictionary] = []
	for real: Dictionary in CodexEntries.ENTRIES:
		var entry: Dictionary = real.duplicate()
		entry["scene"] = FAKE_PATH
		if not (real.get("parry", {}) as Dictionary).is_empty():
			entry["parry"] = {"node": &"ParryTell"}
		entries.append(entry)
		met.append(entry["id"])
	for size: Vector2i in SIZES:
		var sub: SubViewport = _viewport(size)
		var screen: CodexScreen = ScreenScene.instantiate() as CodexScreen
		screen.codex = _codex(met)
		screen.entries = entries
		sub.add_child(screen)
		screen.open()
		for entry: Dictionary in entries:
			screen.select(entry["id"])
			await _ticks(2)
			_check_codex(screen, size, String(entry["id"]))
		screen.close()
		_cleanup()


func _check_codex(screen: CodexScreen, size: Vector2i, shown: String) -> void:
	var view := Rect2(Vector2.ZERO, Vector2(size))
	var columns: Array[Control] = []
	for node_name: String in ["Title", "BackButton", "NameLabel", "WeakNote", "ParryNote", "Info"]:
		var control: Control = screen.get_node("%" + node_name) as Control
		if control.is_visible_in_tree():
			columns.append(control)
	for row: Node in screen.get_node("%List").get_children():
		columns.append(row as Control)
	for control: Control in columns:
		var rect: Rect2 = control.get_global_rect()
		if not view.encloses(rect.grow(-0.5)):
			fail("%s on %s: %s %s is off screen" % [size, shown, control.name, rect])
	for i: int in range(columns.size()):
		for j: int in range(i + 1, columns.size()):
			if columns[i].get_global_rect().grow(-0.5).intersects(columns[j].get_global_rect().grow(-0.5)):
				fail("%s on %s: %s overlaps %s" % [size, shown, columns[i].name, columns[j].name])
	for node: Node in screen.find_children("*", "Label", true, false):
		_check_text(node as Label, size, shown)
	for node: Node in screen.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree() and button.get_combined_minimum_size().x > button.size.x + 0.5:
			fail("%s on %s: %s text needs %s, has %s" % [size, shown, button.name, button.get_combined_minimum_size(), button.size])


func _check_text(label: Label, size: Vector2i, shown: String) -> void:
	if not label.is_visible_in_tree() or label.text == "":
		return
	var need: Vector2 = label.get_combined_minimum_size()
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF and need.x > label.size.x + 0.5:
		fail("%s on %s: '%s' is cut short (needs %s, has %s)" % [size, shown, label.text, need, label.size])
	if need.y > label.size.y + 0.5:
		fail("%s on %s: '%s' is cut short in height (needs %s, has %s)" % [size, shown, label.text, need, label.size])
	# A label scaled with the screen must still sit on screen.
	if not Rect2(Vector2.ZERO, Vector2(size)).encloses(label.get_global_rect().grow(-0.5)):
		fail("%s on %s: '%s' is off screen" % [size, shown, label.text])


func test_ledger_fits_every_window() -> void:
	for size: Vector2i in SIZES:
		var sub: SubViewport = _viewport(size)
		var page: Control = LedgerScene.instantiate() as Control
		sub.add_child(page)
		page.call(&"open", &"level_1", "Level 1")
		await _ticks(3)
		for node: Node in page.find_children("*", "Label", true, false):
			_check_text(node as Label, size, "ledger")
		var back: Control = page.find_child("CloseButton", true, false) as Control
		if not (back is MetalPlate):
			fail("the Ledger's BACK should be a kit plate")
		elif not Rect2(Vector2.ZERO, Vector2(size)).encloses(back.get_global_rect()):
			fail("%s: the Ledger's BACK is off screen" % size)
		var title: Node = page.find_child("TitleLabel", true, false)
		if not (title is PlateLabel):
			fail("the Ledger's title should be an enamel kit plate")
		_cleanup()
