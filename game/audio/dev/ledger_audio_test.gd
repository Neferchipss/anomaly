class_name LedgerAudioTest
extends Control
## Audition scene for the Ledger sounds (#660, recorded takes since #890). Lists each sound with its takes
## and drives the real `Events` signals on keys 1-5:
## 1 remnant, 2 salvage (rate limited), 3 secret, 4 contraband, 5 Mark completed.

const WorldSfx := preload("res://audio/sfx/world_sfx.gd")
const LedgerAudioScene := preload("res://audio/ledger_audio.tscn")

const INK := Color("#141012")
const PAPER := Color("#f4ecdf")

var _audio: Node
var _status: String = "[1] remnant  [2] salvage  [3] secret  [4] contraband  [5] Mark"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_audio = LedgerAudioScene.instantiate()
	add_child(_audio)
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	var ev: Node = get_node("/root/Events")
	match (event as InputEventKey).keycode:
		KEY_1: ev.ledger_item_found.emit(&"level_1", &"remnant", &"r1")
		KEY_2: ev.ledger_item_found.emit(&"level_1", &"salvage", &"s1")
		KEY_3: ev.ledger_item_found.emit(&"level_1", &"secret", &"x1")
		KEY_4: ev.ledger_item_found.emit(&"level_1", &"contraband", &"c1")
		KEY_5: ev.ledger_mark_completed.emit(&"level_1", &"remnants")
	_status = "last: %s" % String(_audio.last_sound)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(24, 34), "Ledger sounds: recorded takes", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PAPER)
	var y: float = 80.0
	for id: StringName in LedgerAudio.TAKE_IDS:
		var lengths: Array = WorldSfx.takes(LedgerAudio.TAKE_IDS[id]).map(
				func(s: AudioStream) -> String: return "%.2f s" % s.get_length())
		draw_string(font, Vector2(24, y), "%s: %s" % [String(id), ", ".join(lengths)], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER)
		y += 30.0
	draw_string(font, Vector2(24, size.y - 14), _status, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
