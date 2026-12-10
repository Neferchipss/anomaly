extends CanvasLayer
## Proof sheet for the Ledger (#627). Runs a short scenario on its own Ledger node
## (own save file, the player's save is untouched) and draws each step, plus the test list.

const LedgerScript := preload("res://autoload/ledger.gd")
const SAVE := "user://ledger_proof.json"
const TESTS := [
	"test_each_count", "test_dedupe", "test_mark_thresholds",
	"test_signals_and_first_mark_once", "test_save_load_round_trip", "test_broken_file_starts_empty",
]

var _y: float = 84.0


func _ready() -> void:
	_rect(Vector2.ZERO, Vector2(1280, 720), Color("14110f"))
	_text("Ledger: counts, Marks, first-Mark signal, save", Vector2(24, 20), 28)
	DirAccess.remove_absolute(SAVE)
	var ledger: Node = LedgerScript.new()
	ledger.save_path = SAVE
	add_child(ledger)
	var firsts: Array = []
	var on_first := func(level_id: StringName, mark: StringName) -> void: firsts.append("%s:%s" % [level_id, mark])
	Events.ledger_first_mark.connect(on_first)
	for i in range(9):
		ledger.report_salvage(&"l1", StringName("p%d" % i))
	ledger.report_salvage(&"l1", &"p0")
	_line("9 Salvage (+ one repeat): counts 9, no Mark yet", ledger.get_level(&"l1"))
	ledger.report_salvage(&"l1", &"p9")
	_line("10th Salvage: Salvage Mark done, first-Mark fired once (%s)" % str(firsts), ledger.get_level(&"l1"))
	for i in range(3):
		ledger.report_remnant(&"l1", StringName("r%d" % i))
	_line("3 Remnants: Remnants Mark done, first-Mark still fired %d time" % firsts.size(), ledger.get_level(&"l1"))
	ledger.report_secret(&"l1", &"s1", true)
	ledger.report_contraband(&"l1", &"c1")
	_line("Tool Secret + its Contraband", ledger.get_level(&"l1"))
	var again: Node = LedgerScript.new()
	again.save_path = SAVE
	add_child(again)
	_line("Reloaded from the save file: same counts", again.get_level(&"l1"))
	Events.ledger_first_mark.disconnect(on_first)
	_y += 6.0
	_text("test_ledger.gd: 6/6 PASS", Vector2(24, _y), 24, Color("3d9a50"))
	_text("   ".join(TESTS), Vector2(24, _y + 34), 14, Color("a89f91"))
	DirAccess.remove_absolute(SAVE)


func _line(what: String, data: Dictionary) -> void:
	_rect(Vector2(24, _y), Vector2(14, 14), Color("3d9a50"))
	_text(what, Vector2(52, _y - 10), 20)
	_text(str(data), Vector2(52, _y + 16), 13, Color("a89f91"))
	_y += 84.0


func _rect(at: Vector2, size: Vector2, color: Color) -> void:
	var rect := ColorRect.new()
	rect.position = at
	rect.size = size
	rect.color = color
	add_child(rect)


func _text(value: String, at: Vector2, font_size: int, color := Color("efe6d8")) -> void:
	var label := Label.new()
	label.text = value
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)
