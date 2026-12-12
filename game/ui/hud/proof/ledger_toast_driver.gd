extends Node3D
## Proof driver for #834: gives the HUD's LedgerToast a private fake Ledger (never the real save)
## and a sample caption, then fires a Remnant find or the first Mark.

@export var show_mark: bool = false


class FakeLedger:
	extends Node
	var data: Dictionary = {"salvage": 10, "salvage_total": 12, "remnants": 2, "remnants_total": 5,
		"secrets": 0, "secrets_total": 2, "marks": {"salvage": false, "remnants": false, "secret": false}}

	func get_level(_id: StringName) -> Dictionary:
		return data


func _ready() -> void:
	var fake := FakeLedger.new()
	add_child(fake)
	for node: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if node is LedgerToast:
			var toast: LedgerToast = node
			toast.ledger = fake
			toast.catalog = {&"l1_boot": {"name": "Left boot", "caption": "He walked out of it. Nobody saw where."}}
	Settings.shared().set_value(&"story_captions", true)
	Events.player_respawned.emit()  # clears a toast left by the previous shot
	if show_mark:
		Events.ledger_item_found.emit(&"level_1", &"salvage", &"proof_crate")
		fake.data["marks"]["salvage"] = true
		Events.ledger_mark_completed.emit(&"level_1", &"salvage")
	else:
		Events.ledger_item_found.emit(&"level_1", &"remnant", &"l1_boot")
