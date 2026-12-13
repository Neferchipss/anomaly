extends RefCounted
## #1398: the real HUD carries every element DESIGN.md lists (Rage bar, 4x25 health, ammo panel,
## satchel count, grapple prompt, Rage-ready prompt, damage numbers) in real levels, and the
## title screen has none of it. Pause and death cards open above the HUD layer and hide its parts
## while open (their backdrops are translucent).

const HUD_SCRIPT := "res://ui/hud/hud.gd"
const SCENES: Dictionary = {
	"level_1": "res://levels/level1/level_1.tscn",
	"level_3": "res://levels/level3/level_3.tscn",
	"boss_hall": "res://levels/level5/level_5.tscn",
}
const HUD_PARTS: Array[String] = [
	"RageBar", "HealthPanel", "AmmoPanel", "SatchelCounter", "GrapplePrompt", "DamageNumbers",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level_1_hud() -> void:
	await _check_level("level_1")


func test_level_3_hud() -> void:
	await _check_level("level_3")


func test_boss_hall_hud() -> void:
	await _check_level("boss_hall")


func test_title_screen_has_no_hud_elements() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var menu: Node = (load("res://ui/menu/main_menu.tscn") as PackedScene).instantiate()
	tree.root.add_child(menu)
	await _ticks(tree, 3)
	if _first(menu, _is_hud) != null:
		fail("title screen contains the HUD")
	for part: String in HUD_PARTS:
		if menu.find_child(part, true, false) != null:
			fail("title screen contains HUD part %s" % part)
	menu.queue_free()
	await _ticks(tree, 2)


func test_pause_and_death_cards_sit_above_the_hud() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = (load(SCENES["level_1"]) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await _ticks(tree, 6)
	var hud := _first(scene, _is_hud) as CanvasLayer
	var pause := _first(scene, func(n: Node) -> bool: return n is PauseMenu) as CanvasLayer
	var death := _first(scene, func(n: Node) -> bool: return n is DeathScreen) as CanvasLayer
	if hud == null or pause == null or death == null:
		fail("level_1 lacks HUD / PauseMenu / DeathScreen")
	else:
		if pause.layer <= hud.layer:
			fail("pause menu layer %d is not above the HUD layer %d" % [pause.layer, hud.layer])
		if death.layer <= hud.layer:
			fail("death screen layer %d is not above the HUD layer %d" % [death.layer, hud.layer])
	scene.queue_free()
	await _ticks(tree, 2)


## The pause and death backdrops are translucent, so the HUD parts must be hidden under them,
## not just drawn below them, and come back when the menu closes.
func test_pause_menu_hides_the_hud_parts() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = (load(SCENES["level_1"]) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await _ticks(tree, 6)
	var hud := _first(scene, _is_hud)
	var pause := _first(scene, func(n: Node) -> bool: return n is PauseMenu) as PauseMenu
	if hud == null or pause == null:
		fail("level_1 lacks HUD / PauseMenu")
	else:
		_expect_parts_shown(hud, true, "before pausing")
		pause.set_paused(true)
		await _frames(tree, 2)
		if not pause.is_menu_open():
			fail("pause menu did not open")
		_expect_parts_shown(hud, false, "pause menu open")
		pause.set_paused(false)
		await _frames(tree, 2)
		_expect_parts_shown(hud, true, "after resuming")
	tree.paused = false
	scene.queue_free()
	await _ticks(tree, 2)


func test_death_screen_hides_the_hud_parts() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = (load(SCENES["level_1"]) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await _ticks(tree, 6)
	var hud := _first(scene, _is_hud)
	var death := _first(scene, func(n: Node) -> bool: return n is DeathScreen) as DeathScreen
	if hud == null or death == null:
		fail("level_1 lacks HUD / DeathScreen")
	else:
		_expect_parts_shown(hud, true, "before dying")
		Events.player_died.emit()
		await _frames(tree, 2)
		if not death.is_open():
			fail("death screen did not open")
		_expect_parts_shown(hud, false, "death screen open")
		Events.player_respawned.emit()
		await _frames(tree, 2)
		if death.is_open():
			fail("death screen did not close on respawn")
		_expect_parts_shown(hud, true, "after respawning")
	tree.paused = false
	scene.queue_free()
	await _ticks(tree, 2)


## #1600: the Level Clear card's backdrop is translucent, so the HUD root must hide under it.
func test_level_clear_card_hides_the_hud() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = (load(SCENES["level_1"]) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await _ticks(tree, 6)
	var hud := _first(scene, _is_hud) as CanvasLayer
	if hud == null:
		fail("level_1 lacks HUD")
	else:
		var root := hud.get_node_or_null("%Root") as CanvasItem
		Events.level_completed.emit(&"level_1", 60.0)
		await _frames(tree, 3)
		if root == null:
			fail("HUD has no Root")
		elif root.visible:
			fail("HUD root is still visible under the Level Clear card")
		# Closing the card brings the HUD back (no scene change in the test).
		var card := _first(scene, func(n: Node) -> bool: return n is LevelClearScreen) as LevelClearScreen
		if card == null:
			fail("level_1 lacks a LevelClearScreen")
		elif root != null:
			card.allow_scene_change = false
			card.go_to_main_menu()
			await _frames(tree, 2)
			if not root.visible:
				fail("HUD root did not come back when the Level Clear card closed")
	tree.paused = false
	scene.queue_free()
	await _ticks(tree, 2)


func _expect_parts_shown(hud: Node, shown: bool, when: String) -> void:
	for part: String in HUD_PARTS:
		var node: Node = hud.get_node_or_null(("%" + part) if part != "DamageNumbers" else part)
		if node == null:
			fail("%s: no HUD part %s" % [when, part])
			continue
		if node is CanvasLayer:
			if (node as CanvasLayer).visible != shown:
				fail("%s: HUD part %s is %s" % [when, part, "hidden" if shown else "still visible"])
		elif shown:
			# A part may hide itself (no grapple target, no satchels); only the HUD above it must show.
			var parent := node.get_parent() as CanvasItem
			if parent != null and not parent.is_visible_in_tree():
				fail("%s: HUD part %s is hidden by the HUD" % [when, part])
		elif (node as CanvasItem).is_visible_in_tree():
			fail("%s: HUD part %s is still visible" % [when, part])


func _check_level(key: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = (load(SCENES[key]) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await _ticks(tree, 6)
	var hud := _first(scene, _is_hud)
	if hud == null:
		fail("%s: no HUD" % key)
		scene.queue_free()
		await _ticks(tree, 2)
		return

	# Rage bar: 4 segments, and the ready prompt shows when Rage fills.
	var rage: Node = hud.get_node_or_null("%RageBar")
	if rage == null:
		fail("%s: no Rage bar" % key)
	else:
		if rage.call(&"get_segment_fills").size() != 4:
			fail("%s: Rage bar does not have 4 segments" % key)
		Events.rage_changed.emit(100.0)
		await _ticks(tree, 2)
		if not bool(rage.call(&"is_ready_prompt_visible")):
			fail("%s: Rage-ready prompt not shown at 100 Rage" % key)
		Events.rage_changed.emit(0.0)

	# Health: 4 segments of 25.
	var health: Node = hud.get_node_or_null("%HealthPanel")
	if health == null:
		fail("%s: no health panel" % key)
	else:
		Events.player_health_changed.emit(100.0, 100.0)
		if health.call(&"get_segment_fills").size() != 4:
			fail("%s: health panel does not have 4 segments" % key)
		if not is_equal_approx(float(health.call(&"get_max_health")) / 4.0, 25.0):
			fail("%s: health segments are not 25 each" % key)

	# Ammo panel: held mode and a count.
	Events.weapon_mode_changed.emit(&"pistol")
	Events.ammo_changed.emit(&"pistol", 7, 21)
	await _ticks(tree, 1)
	var mode: Label = hud.get_node_or_null("%ModeLabel")
	var mag: Label = hud.get_node_or_null("%MagLabel")
	if mode == null or mag == null:
		fail("%s: no ammo panel labels" % key)
	else:
		if mode.text.strip_edges() == "":
			fail("%s: ammo panel shows no mode" % key)
		if mag.text.strip_edges() != "7":
			fail("%s: ammo panel count is '%s', expected 7" % [key, mag.text])

	# Satchel counter and grapple prompt exist and work.
	var satchel: Node = hud.get_node_or_null("%SatchelCounter")
	if satchel == null:
		fail("%s: no satchel counter" % key)
	else:
		var unlocks := scene.find_child("ToolUnlocks", true, false) as ToolUnlocks
		if unlocks != null:
			unlocks.unlock(ToolUnlocks.SATCHEL)
		Events.satchels_changed.emit(2)
		if not (satchel as Control).visible or int(satchel.call(&"get_count")) != 2:
			fail("%s: satchel counter does not show 2" % key)
	var prompt: Node = hud.get_node_or_null("%GrapplePrompt")
	if prompt == null:
		fail("%s: no grapple prompt" % key)
	else:
		var point := Node3D.new()
		Events.grapple_target_changed.emit(point)
		if not (prompt as Control).visible:
			fail("%s: grapple prompt hidden with a target" % key)
		Events.grapple_target_changed.emit(null)
		point.free()

	# Damage-number layer.
	if hud.get_node_or_null("DamageNumbers") == null:
		fail("%s: no damage-number layer" % key)

	scene.queue_free()
	await _ticks(tree, 2)


func _is_hud(n: Node) -> bool:
	var script := n.get_script() as Script
	return script != null and script.resource_path == HUD_SCRIPT


func _first(root: Node, pred: Callable) -> Node:
	if pred.call(root):
		return root
	for child: Node in root.get_children():
		var found: Node = _first(child, pred)
		if found != null:
			return found
	return null


## Waits on process frames, which keep coming while the tree is paused.
func _frames(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.process_frame


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame
