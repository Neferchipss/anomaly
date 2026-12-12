extends RefCounted

const CARD := preload("res://ui/hud/boss_title_card.tscn")
const HUD := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn(size: Vector2) -> BossTitleCard:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var holder := Control.new()
	holder.size = size
	tree.root.add_child(holder)
	var card: BossTitleCard = CARD.instantiate()
	holder.add_child(card)
	await tree.process_frame
	card.size = size
	return card


func _despawn(card: BossTitleCard) -> void:
	card.get_parent().queue_free()


func test_shows_on_boss_started_and_hides_after_2_s() -> void:
	var card: BossTitleCard = await _spawn(Vector2(1280, 720))
	if card.is_showing():
		fail("hidden at start")
	if card.title_text() != "THE HEART OF THE WRECK":
		fail("title text wrong: %s" % card.title_text())
	Events.boss_started.emit([4, 3, 4] as Array[int])
	if not card.is_showing():
		fail("visible right after boss_started")
	card.step(1.9)
	if not card.is_showing():
		fail("still visible at 1.9 s")
	card.step(0.2)
	if card.is_showing():
		fail("hidden 2.0 s after boss_started")
	Events.boss_started.emit([4, 3, 4] as Array[int])
	if card.is_showing():
		fail("a second boss_started in the same fight must not show it again")
	Events.boss_defeated.emit()
	_despawn(card)


func test_rect_outside_centre_third_at_720p_and_1440p() -> void:
	for size: Vector2 in [Vector2(1280, 720), Vector2(2560, 1440)]:
		var card: BossTitleCard = await _spawn(size)
		Events.boss_started.emit([4, 3, 4] as Array[int])
		card.step(0.5) # slam finished
		await (Engine.get_main_loop() as SceneTree).process_frame
		var centre := Rect2(size / 3.0, size / 3.0)
		var r: Rect2 = card.panel_rect()
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			fail("%s: card has no size" % size)
		if r.intersects(centre):
			fail("%s: card %s overlaps the centre third %s" % [size, r, centre])
		if r.end.y > size.y / 3.0:
			fail("%s: card %s must sit in the upper third" % [size, r])
		Events.boss_defeated.emit()
		_despawn(card)


func test_hud_has_card_hidden() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hud: Node = HUD.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	var card: BossTitleCard = hud.get_node("%BossTitleCard")
	if card.is_showing():
		fail("HUD card hidden at start")
	hud.queue_free()
