extends RefCounted
## #1834: the HUD's separate overlays (story captions, Ledger notes, pick-up card, parry burst,
## skill-point prompt) hide under the pause menu, the death screen and an end card, whose backdrops
## are translucent, and come back afterwards.

const HUD := preload("res://ui/hud/hud.tscn")
const DEATH := preload("res://ui/death/death_screen.tscn")
const LEVEL_CLEAR := preload("res://ui/level_clear/level_clear_screen.tscn")
const OVERLAYS: Array[String] = [
	"StoryCaptions", "LedgerToast", "ToolGetCard", "ParryFeedback", "SkillPointPrompt",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_pause_menu_hides_the_overlays() -> void:
	var ctx: Dictionary = await _spawn()
	var hud: Node = ctx["hud"]
	var pause := hud.get_node(^"PauseMenu") as PauseMenu
	_expect(hud, true, "before pausing")
	pause.set_paused(true)
	await _frames(2)
	if not pause.is_menu_open():
		fail("pause menu did not open")
	_expect(hud, false, "pause menu open")
	if not pause.visible:
		fail("the pause menu itself must stay visible")
	pause.set_paused(false)
	await _frames(2)
	_expect(hud, true, "after resuming")
	await _despawn(ctx)


func test_death_screen_hides_the_overlays() -> void:
	var ctx: Dictionary = await _spawn()
	var hud: Node = ctx["hud"]
	var death: DeathScreen = ctx["death"]
	Events.player_died.emit()
	await _frames(2)
	if not death.is_open():
		fail("death screen did not open")
	_expect(hud, false, "death screen open")
	Events.player_respawned.emit()
	await _frames(2)
	_expect(hud, true, "after respawning")
	await _despawn(ctx)


func test_end_card_hides_the_overlays() -> void:
	var ctx: Dictionary = await _spawn()
	var hud: Node = ctx["hud"]
	var card: LevelClearScreen = ctx["card"]
	card.open(&"level_1", 60.0)
	await _frames(2)
	if not card.is_open() or not card.is_in_group(&"end_card"):
		fail("level clear card did not open as an end card")
	_expect(hud, false, "end card open")
	card.allow_scene_change = false
	card.go_to_main_menu()
	await _frames(2)
	_expect(hud, true, "after the end card closed")
	await _despawn(ctx)


func _expect(hud: Node, shown: bool, when: String) -> void:
	for overlay: String in OVERLAYS:
		var node: CanvasLayer = _overlay(hud, overlay)
		if node == null:
			fail("%s: HUD has no %s layer" % [when, overlay])
		elif node.visible != shown:
			fail("%s: %s is %s" % [when, overlay, "hidden" if shown else "still visible"])


func _overlay(hud: Node, overlay: String) -> CanvasLayer:
	if overlay != "SkillPointPrompt":
		return hud.get_node_or_null(NodePath(overlay)) as CanvasLayer
	# added unnamed by the HUD, so find it by type
	for child: Node in hud.get_children():
		if child is SkillPointPrompt:
			return child as CanvasLayer
	return null


## Screens go in first: the HUD looks for end cards one frame after it is ready.
func _spawn() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var death: Node = DEATH.instantiate()
	var card: Node = LEVEL_CLEAR.instantiate()
	var hud: Node = HUD.instantiate()
	tree.root.add_child(death)
	tree.root.add_child(card)
	tree.root.add_child(hud)
	await _frames(3)
	return {"hud": hud, "death": death, "card": card}


func _despawn(ctx: Dictionary) -> void:
	(Engine.get_main_loop() as SceneTree).paused = false
	for node: Node in ctx.values():
		node.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for i: int in range(count):
		await (Engine.get_main_loop() as SceneTree).process_frame
