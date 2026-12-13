extends RefCounted
## #655: the level select's one-line Ledger card and the main menu's global line.
## Uses a fake Ledger (only `get_level()`), so no save file is touched.

const RowScript := preload("res://ui/menu/level_row_button.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


class FakeLedger:
	extends RefCounted
	var levels: Dictionary = {}

	func get_level(level_id: StringName) -> Dictionary:
		return levels.get(level_id, {})


func _data(salvage: int, remnants: int, secrets: int, contraband: int, marks: Dictionary) -> Dictionary:
	return {
		"salvage": salvage, "salvage_total": 12,
		"remnants": remnants, "remnants_total": 5,
		"secrets": secrets, "secrets_total": 2,
		"contraband": contraband,
		"marks": marks,
		"mark_done": not marks.is_empty(),
	}


func test_card_renders_exact_line() -> void:
	var d := _data(7, 3, 1, 0, {"remnants": true})
	var want := "Salvage 7/12 · Remnants 3/5 ✓ · Secrets 1/2 · Contraband ▢ · ● Point"
	var got: String = RowScript.format_card(d)
	if got != want:
		fail("card line: want '%s', got '%s'" % [want, got])


func test_unvisited_level_shows_zeros() -> void:
	var got: String = RowScript.format_card({})
	var want := "Salvage 0/12 · Remnants 0/5 · Secrets 0/2 · Contraband ▢ · ○ Point"
	if got != want:
		fail("unvisited card: want '%s', got '%s'" % [want, got])


func test_point_pip_off_then_on() -> void:
	var off: String = RowScript.format_card(_data(0, 0, 0, 0, {}))
	if not off.ends_with("○ Point"):
		fail("pip should be off with no Mark, got '%s'" % off)
	var on: String = RowScript.format_card(_data(10, 0, 0, 0, {"salvage": true}))
	if not on.ends_with("● Point"):
		fail("pip should be lit after a Mark, got '%s'" % on)
	if not on.contains("Salvage 10/12 ✓"):
		fail("done Mark should get a tick, got '%s'" % on)


func test_contraband_box_fills() -> void:
	var got: String = RowScript.format_card(_data(0, 0, 0, 1, {}))
	if not got.contains("Contraband ■"):
		fail("owned Contraband should show ■, got '%s'" % got)


func test_global_line_sums_every_level() -> void:
	var ledger := FakeLedger.new()
	ledger.levels[&"level_1"] = _data(0, 3, 0, 1, {})
	ledger.levels[&"level_2"] = _data(0, 1, 0, 1, {})
	ledger.levels[&"level_3"] = _data(0, 0, 0, 0, {})
	var want := "Remnants 4/13 · Contraband 2/7" # Level 1 holds 5 Remnants, Level 2 3, Level 3 5 (#1517, #1927)
	var got: String = RowScript.format_global(ledger)
	if got != want:
		fail("global line: want '%s', got '%s'" % [want, got])
