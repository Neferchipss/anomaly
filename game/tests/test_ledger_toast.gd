extends RefCounted
## Ledger toast (#834): counts, caption, first-Mark flash, held during fights, option, stack limit.

const TOAST := preload("res://ui/hud/ledger_toast.tscn")
const L1 := &"level_1"

var _failed: Array[String] = []


class FakeLedger:
	extends Node
	var data: Dictionary = {"salvage": 0, "salvage_total": 12, "remnants": 0, "remnants_total": 5,
		"secrets": 0, "secrets_total": 2, "marks": {"salvage": false, "remnants": false, "secret": false}}

	func get_level(_id: StringName) -> Dictionary:
		return data


## Stands in for `StoryCaptions`: `is_showing()` is all the toast reads.
class FakeCaptions:
	extends Node
	var showing: bool = false

	func is_showing() -> bool:
		return showing


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _spawn() -> Dictionary:
	Settings.shared().set_value(&"story_captions", true)
	var fake := FakeLedger.new()
	var toast: LedgerToast = TOAST.instantiate()
	toast.ledger = fake
	toast.catalog = {
		&"r_cap": {"name": "Ration tag", "caption": "He saved the last tin."},
		&"r_bare": {"name": "Boot", "caption": ""},
	}
	_tree().root.add_child(fake)
	_tree().root.add_child(toast)
	await _tree().process_frame
	return {"toast": toast, "ledger": fake}


func _despawn(ctx: Dictionary) -> void:
	ctx["toast"].queue_free()
	ctx["ledger"].queue_free()
	Settings.shared().set_value(&"story_captions", true)
	Events.player_respawned.emit()


func test_remnant_shows_count_name_and_caption() -> void:
	var ctx: Dictionary = await _spawn()
	var toast: LedgerToast = ctx["toast"]
	ctx["ledger"].data["remnants"] = 2
	Events.ledger_item_found.emit(L1, &"remnant", &"r_cap")
	var titles: Array[String] = toast.shown_titles()
	if titles.size() != 1 or titles[0] != "REMNANT 2/5 — Ration tag":
		fail("remnant title wrong: %s" % [titles])
	if toast.shown_captions() != ["He saved the last tin."]:
		fail("remnant caption missing: %s" % [toast.shown_captions()])
	Events.ledger_item_found.emit(L1, &"remnant", &"r_bare")
	if toast.shown_captions().size() != 2 or toast.shown_captions()[1] != "":
		fail("an empty caption must show the name only")
	toast.step(2.6)
	if not toast.shown_titles().is_empty():
		fail("toasts must expire after 2.5 s")
	_despawn(ctx)


func test_salvage_and_secret_show_count() -> void:
	var ctx: Dictionary = await _spawn()
	var toast: LedgerToast = ctx["toast"]
	ctx["ledger"].data["salvage"] = 7
	Events.ledger_item_found.emit(L1, &"salvage", &"crate")
	ctx["ledger"].data["secrets"] = 1
	Events.ledger_item_found.emit(L1, &"secret", &"vent")
	if toast.shown_titles() != ["SALVAGE 7/12", "SECRET 1/2"]:
		fail("salvage/secret titles wrong: %s" % [toast.shown_titles()])
	_despawn(ctx)


func test_first_mark_flashes_and_later_marks_do_not() -> void:
	var ctx: Dictionary = await _spawn()
	var toast: LedgerToast = ctx["toast"]
	var data: Dictionary = ctx["ledger"].data
	data["salvage"] = 10
	Events.ledger_item_found.emit(L1, &"salvage", &"p10")
	data["marks"]["salvage"] = true
	Events.ledger_mark_completed.emit(L1, &"salvage")
	if toast.shown_titles() != ["MARK! +1 POINT"]:
		fail("first Mark must read MARK! +1 POINT, got %s" % [toast.shown_titles()])
	toast.step(3.0)
	data["marks"]["remnants"] = true
	Events.ledger_mark_completed.emit(L1, &"remnants")
	if not toast.shown_titles().is_empty():
		fail("a second Mark pays no point and must not flash")
	_despawn(ctx)


func test_held_during_arena_until_cleared() -> void:
	var ctx: Dictionary = await _spawn()
	var toast: LedgerToast = ctx["toast"]
	Events.arena_started.emit(&"a1")
	ctx["ledger"].data["salvage"] = 1
	Events.ledger_item_found.emit(L1, &"salvage", &"p1")
	if not toast.shown_titles().is_empty() or toast.queued_count() != 1:
		fail("toast must wait for the fight (shown %s, queued %d)" % [toast.shown_titles(), toast.queued_count()])
	Events.arena_cleared.emit(&"a1")
	if toast.shown_titles() != ["SALVAGE 1/12"]:
		fail("toast must appear when the arena is cleared")
	_despawn(ctx)


func test_respawn_drops_stale_queue() -> void:
	var ctx: Dictionary = await _spawn()
	var toast: LedgerToast = ctx["toast"]
	Events.arena_started.emit(&"a1")
	Events.ledger_item_found.emit(L1, &"salvage", &"p1")
	Events.player_respawned.emit()
	if toast.queued_count() != 0 or not toast.shown_titles().is_empty():
		fail("respawn must drop stale toasts")
	# #1550: the arena restarts its fight without a new `arena_started`; the hold stays (#834).
	Events.ledger_item_found.emit(L1, &"salvage", &"p2")
	if not toast.shown_titles().is_empty() or toast.queued_count() != 1:
		fail("a find after a mid-fight respawn must wait for the fight (shown %s, queued %d)" % [toast.shown_titles(), toast.queued_count()])
	Events.arena_cleared.emit(&"a1")
	if toast.shown_titles().size() != 1:
		fail("the held find must show when the arena is cleared")
	_despawn(ctx)


## #1550: outside a fight a respawn holds nothing.
func test_respawn_outside_a_fight_shows_the_next_find_at_once() -> void:
	var ctx: Dictionary = await _spawn()
	var toast: LedgerToast = ctx["toast"]
	toast.captions = FakeCaptions.new()
	Events.player_respawned.emit()
	Events.ledger_item_found.emit(L1, &"salvage", &"p1")
	if toast.shown_titles().size() != 1:
		fail("a find after a respawn outside a fight must show at once (shown %s)" % [toast.shown_titles()])
	toast.captions.free()
	_despawn(ctx)


## #1550: the toast and the story caption share the top-left corner; a caption holds the toast.
func test_story_caption_holds_toasts_until_it_ends() -> void:
	var ctx: Dictionary = await _spawn()
	var toast: LedgerToast = ctx["toast"]
	var fake := FakeCaptions.new()
	fake.showing = true
	toast.captions = fake
	ctx["ledger"].data["salvage"] = 1
	Events.ledger_item_found.emit(L1, &"salvage", &"p1")
	if not toast.shown_titles().is_empty() or toast.queued_count() != 1:
		fail("a find during a caption must wait (shown %s, queued %d)" % [toast.shown_titles(), toast.queued_count()])
	toast.step(0.1)
	if not toast.shown_titles().is_empty():
		fail("the toast must keep waiting while the caption shows")
	fake.showing = false
	toast.step(0.1)
	if toast.shown_titles() != ["SALVAGE 1/12"]:
		fail("the held toast must show once the caption ends, shown %s" % [toast.shown_titles()])
	fake.free()
	_despawn(ctx)


## #1550: a hold can never outlive the fight: the boss going down or the level ending lifts it.
func test_boss_defeated_and_level_completed_end_a_fight_hold() -> void:
	for ending: String in ["boss_defeated", "level_completed"]:
		var ctx: Dictionary = await _spawn()
		var toast: LedgerToast = ctx["toast"]
		toast.captions = FakeCaptions.new()
		Events.arena_started.emit(&"l5_boss_heart")
		Events.ledger_item_found.emit(L1, &"salvage", &"p1")
		if ending == "boss_defeated":
			Events.boss_defeated.emit()
		else:
			Events.level_completed.emit(&"level_5", 1.0)
		if toast.is_held() or toast.shown_titles().size() != 1:
			fail("%s must end the hold and show the find (shown %s)" % [ending, toast.shown_titles()])
		toast.captions.free()
		_despawn(ctx)


func test_reduce_flashing_holds_the_mark_toast_steady() -> void:
	# #1599: the first-Mark blink is a 5 Hz strobe; Reduce flashing skips it, and off it still blinks
	var prev: Variant = Settings.shared().get_value(&"reduce_flashing")
	for reduce: bool in [true, false]:
		Settings.shared().set_value(&"reduce_flashing", reduce)
		var ctx: Dictionary = await _spawn()
		var toast: LedgerToast = ctx["toast"]
		var data: Dictionary = ctx["ledger"].data
		data["marks"]["salvage"] = true
		Events.ledger_mark_completed.emit(L1, &"salvage")
		var stack: Node = toast.get_node(^"%Stack")
		var panel: CanvasItem = stack.get_child(stack.get_child_count() - 1) as CanvasItem
		var changed: bool = false
		for _i: int in 12:
			await _tree().process_frame
			if not panel.modulate.is_equal_approx(Color.WHITE):
				changed = true
		if reduce and changed:
			fail("with Reduce flashing on, the Mark toast must not blink")
		if not reduce and not changed:
			fail("with Reduce flashing off, the Mark toast should still blink")
		_despawn(ctx)
		await _tree().process_frame
	Settings.shared().set_value(&"reduce_flashing", prev)


func test_option_off_shows_nothing() -> void:
	var ctx: Dictionary = await _spawn()
	var toast: LedgerToast = ctx["toast"]
	Settings.shared().set_value(&"story_captions", false)
	Events.ledger_item_found.emit(L1, &"salvage", &"p1")
	if not toast.shown_titles().is_empty() or toast.queued_count() != 0:
		fail("story_captions off must silence the toast")
	_despawn(ctx)


func test_third_toast_queues() -> void:
	var ctx: Dictionary = await _spawn()
	var toast: LedgerToast = ctx["toast"]
	for i: int in 3:
		ctx["ledger"].data["salvage"] = i + 1
		Events.ledger_item_found.emit(L1, &"salvage", StringName("p%d" % i))
	if toast.shown_titles().size() != 2 or toast.queued_count() != 1:
		fail("max 2 stacked, third queues (shown %d, queued %d)" % [toast.shown_titles().size(), toast.queued_count()])
	toast.step(2.6)
	if toast.shown_titles() != ["SALVAGE 3/12"]:
		fail("queued toast must show when a slot frees: %s" % [toast.shown_titles()])
	_despawn(ctx)
