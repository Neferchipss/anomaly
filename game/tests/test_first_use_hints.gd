extends RefCounted
## First-use hints (#1290): each of parry, dash, satchel detonate and blast jump shows once per save,
## in the bound button names, never while paused or during the red damage flash.

const HINTS := preload("res://ui/hud/first_use_hints.gd")
const HUD := preload("res://ui/hud/hud.tscn")
const ProgressScript := preload("res://player/progress.gd")
const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const SettingsScript := preload("res://ui/options/settings.gd")
const ReleaseHintScript := preload("res://player/skills/release_hint.gd")
const ChargeScene := preload("res://player/abilities/satchel_charge.tscn")
const TEST_PATH := "user://first_use_hints_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_dash_hint_shows_once_in_the_bound_key_and_survives_save_and_load() -> void:
	_cleanup()
	var hints: HINTS = await _spawn(ProgressScript.new(TEST_PATH))
	if hints.is_showing():
		fail("hint must start hidden")
	Events.rage_activated.emit()
	var key: String = InputGlyphsScript.get_action_label(&"dash")
	if not hints.is_showing() or key == "?" or not hints.current_text().contains(key):
		fail("dash hint must show with key '%s', got '%s'" % [key, hints.current_text()])
	hints.step(2.9)
	if not hints.is_showing():
		fail("hint must still show at 2.9 s")
	hints.step(0.2)
	if hints.is_showing():
		fail("hint must hide after 3 s")
	Events.rage_activated.emit()
	if hints.is_showing():
		fail("a second Rage must not show the dash hint again")
	_despawn(hints)
	var reloaded := ProgressScript.new(TEST_PATH)
	if not reloaded.has_shown_hint(&"dash") or reloaded.has_shown_hint(&"parry"):
		fail("shown flags must survive save and load (dash yes, parry no)")
	var hints2: HINTS = await _spawn(reloaded)
	Events.rage_activated.emit()
	if hints2.is_showing():
		fail("after a reload the dash hint must not show again")
	_despawn(hints2)
	_cleanup()


func test_every_hint_has_a_short_text_for_keyboard_and_pad() -> void:
	_cleanup()
	var hints: HINTS = await _spawn(ProgressScript.new(TEST_PATH))
	for id: StringName in HINTS.IDS:
		for pad: bool in [false, true]:
			hints.set_gamepad(pad)
			var line: String = hints.text_for(id)
			if line == "" or line.contains("?"):
				fail("hint %s (pad=%s) has no real button name: '%s'" % [id, pad, line])
			if line.split(" ").size() > 8:
				fail("hint %s is longer than 8 words: '%s'" % [id, line])
	_despawn(hints)
	_cleanup()


func test_parry_hint_needs_a_live_cyan_tell_within_8_m_in_front() -> void:
	_cleanup()
	var hints: HINTS = await _spawn(ProgressScript.new(TEST_PATH))
	var player := Node3D.new()
	player.add_to_group(&"player")
	_tree().root.add_child(player)
	var enemy := Node3D.new()
	_tree().root.add_child(enemy)
	var attack := ParryableAttack.new()
	enemy.add_child(attack)
	enemy.global_position = Vector3(0, 0, 5)
	if hints.parry_threat_near(player):
		fail("a disarmed attack is no threat")
	attack.arm()
	if hints.parry_threat_near(player):
		fail("an attack behind the player must not count")
	enemy.global_position = Vector3(0, 0, -12)
	if hints.parry_threat_near(player):
		fail("12 m is too far")
	enemy.global_position = Vector3(0, 0, -5)
	if not hints.parry_threat_near(player):
		fail("a live attack 5 m ahead must count")
	await _tree().process_frame
	await _tree().process_frame
	if not hints.is_showing() or hints.current_id() != &"parry":
		fail("the parry hint must show by itself (got '%s')" % hints.current_id())
	if not hints.current_text().contains(InputGlyphsScript.get_action_label(&"parry")):
		fail("parry hint must name the parry button: %s" % hints.current_text())
	hints.step(3.5)
	await _tree().process_frame
	if hints.is_showing():
		fail("the parry hint must not come back while the tell stays up")
	_despawn(hints)
	player.free()
	enemy.free()
	_cleanup()


func test_satchel_and_blast_jump_hints_follow_where_the_charge_sticks() -> void:
	_cleanup()
	var hints: HINTS = await _spawn(ProgressScript.new(TEST_PATH))
	var player := Node3D.new()
	player.add_to_group(&"player")
	var satchel := Node.new()
	satchel.name = "Satchel"
	satchel.set_script(_script("extends Node\nsignal thrown(charge)\n"))
	var abilities := Node.new()
	abilities.name = "Abilities"
	abilities.add_child(satchel)
	player.add_child(abilities)
	_tree().root.add_child(player)
	await _tree().process_frame
	await _tree().process_frame
	# Far throw: the detonate hint.
	var far: Node3D = ChargeScene.instantiate()
	_tree().root.add_child(far)
	satchel.emit_signal(&"thrown", far)
	if hints.is_showing():
		fail("nothing shows before the charge sticks")
	far.call(&"stick_at", Vector3(0, 0, -10), Vector3.UP, null)
	if hints.current_id() != &"satchel":
		fail("a far stuck charge must show the detonate hint, got '%s'" % hints.current_id())
	hints.step(3.5)
	# At the feet: the blast jump hint.
	var near: Node3D = ChargeScene.instantiate()
	_tree().root.add_child(near)
	satchel.emit_signal(&"thrown", near)
	near.call(&"stick_at", Vector3(0, 0, -1), Vector3.UP, null)
	if hints.current_id() != &"blast":
		fail("a charge at the feet must show the blast jump hint, got '%s'" % hints.current_id())
	hints.step(3.5)
	# Both are used up now.
	var again: Node3D = ChargeScene.instantiate()
	_tree().root.add_child(again)
	satchel.emit_signal(&"thrown", again)
	again.call(&"stick_at", Vector3(0, 0, -1), Vector3.UP, null)
	if hints.is_showing():
		fail("neither satchel hint may show twice")
	for node: Node in [far, near, again]:
		node.free()
	_despawn(hints)
	player.free()
	_cleanup()


func test_no_hint_while_paused_and_none_starts_during_the_damage_flash() -> void:
	_cleanup()
	var hints: HINTS = await _spawn(ProgressScript.new(TEST_PATH))
	_tree().paused = true
	var shown: bool = hints.try_show(&"dash")
	_tree().paused = false
	if shown or hints.is_showing():
		fail("no hint may appear while the game is paused")
	if hints.progress.has_shown_hint(&"dash"):
		fail("a hint blocked by pause must not be marked shown")
	var fx := Node.new()
	fx.set_script(_script("extends Node\nvar on := true\nfunc is_damage_flashing() -> bool:\n\treturn on\n"))
	hints.flash_source = fx
	if hints.try_show(&"dash") or hints.is_showing():
		fail("no hint may start during the red damage flash")
	fx.set("on", false)
	hints.step(0.1)
	if hints.current_id() != &"dash":
		fail("the waiting hint must show once the flash ends, got '%s'" % hints.current_id())
	fx.free()
	_despawn(hints)
	_cleanup()


func test_damaged_save_means_none_shown() -> void:
	_cleanup()
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string("[hints]\nshown=garbage{{{\n")
	file.close()
	var save := ProgressScript.new(TEST_PATH)
	for id: StringName in HINTS.IDS:
		if save.has_shown_hint(id):
			fail("a damaged save must load as none shown (%s)" % id)
	_cleanup()


func test_hud_has_the_hint_line() -> void:
	var hud: Node = HUD.instantiate()
	_tree().root.add_child(hud)
	await _tree().process_frame
	var found: Array[Node] = hud.find_children("*", "Label", true, false).filter(
		func(n: Node) -> bool: return n is HINTS)
	if found.size() != 1:
		fail("HUD must hold exactly one FirstUseHints line, found %d" % found.size())
	hud.get_parent().remove_child(hud)
	hud.free()


## The dash hint fires on Rage activation, the same moment the Rage badge appears, so the two must
## not overlap on screen (#1600).
func test_dash_hint_clears_the_rage_bar_and_its_prompt_slot() -> void:
	_cleanup()
	var hud: Node = HUD.instantiate()
	_tree().root.add_child(hud)
	await _tree().process_frame
	var hints: HINTS = hud.find_children("*", "Label", true, false).filter(
		func(n: Node) -> bool: return n is HINTS)[0] as HINTS
	hints.progress = ProgressScript.new(TEST_PATH)
	Events.rage_activated.emit()
	await _tree().process_frame
	var rage := hud.get_node_or_null("%RageBar") as Control
	if not hints.is_showing():
		fail("the dash hint must show on Rage activation")
	elif rage == null:
		fail("HUD has no Rage bar")
	elif hints.get_global_rect().intersects(rage.get_global_rect()):
		fail("dash hint %s overlaps the Rage bar %s" % [hints.get_global_rect(), rage.get_global_rect()])
	hud.get_parent().remove_child(hud)
	hud.free()
	_cleanup()


func test_tutorial_prompts_off_shows_no_hint_and_marks_none_shown() -> void:
	_cleanup()
	var settings: SettingsScript = SettingsScript.shared()
	var was: Variant = settings.get_value(&"lessons")
	var save := ProgressScript.new(TEST_PATH)
	var hints: HINTS = await _spawn(save)
	var root := Control.new()
	_tree().root.add_child(root)
	var release: HINTS = ReleaseHintScript.new()
	release.progress = save
	root.add_child(release)
	await _tree().process_frame
	settings.set_value(&"lessons", false)
	if hints.try_show(&"parry") or hints.is_showing():
		fail("tutorial prompts off, but the parry hint started")
	Events.rage_activated.emit()
	if hints.is_showing():
		fail("tutorial prompts off, but Rage showed the dash hint")
	if release.try_show(&"release") or release.is_showing():
		fail("tutorial prompts off, but the release hint started")
	for id: StringName in [&"parry", &"dash", &"release"]:
		if save.has_shown_hint(id):
			fail("tutorial prompts off marked the %s hint shown" % id)
	settings.set_value(&"lessons", true)
	if not hints.try_show(&"parry"):
		fail("tutorial prompts back on, but the parry hint did not show")
	hints.step(3.1)
	if not release.try_show(&"release"):
		fail("tutorial prompts back on, but the release hint did not show")
	settings.set_value(&"lessons", was)
	_despawn(root)
	_despawn(hints)
	_cleanup()


func _script(source: String) -> GDScript:
	var script := GDScript.new()
	script.source_code = source
	script.reload()
	return script


func _spawn(save: ProgressScript) -> HINTS:
	var hints: HINTS = HINTS.new()
	hints.progress = save
	_tree().root.add_child(hints)
	await _tree().process_frame
	return hints


func _despawn(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _cleanup() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)
