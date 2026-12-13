extends Node3D
## Proof capture only (#1655): the real card, ending, HUD toast and Ledger page, fed by private
## Ledger and Progress saves. Spawned into Level 1 by `task-1655.json`; never writes the player's saves.

@export_enum("toast", "card", "ending", "page") var screen: String = "toast"


class ProofSkills:
	extends Node
	var _paid: Dictionary = {}

	func is_tool_available(tool: StringName) -> bool:
		return tool == &"grapple"


func _ready() -> void:
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor.name == &"ScreenshotRig":
			ancestor.process_mode = Node.PROCESS_MODE_ALWAYS
		ancestor = ancestor.get_parent()
	Progress._shared = Progress.new("user://progress_proof_1655.cfg")
	Progress.shared().reset()
	var ledger: Node = load("res://autoload/ledger.gd").new()
	ledger.set(&"autosave", false)
	ledger.set(&"save_path", "user://ledger_proof_1655.json")
	add_child(ledger)
	ledger.call(&"reset")
	match screen:
		"toast":
			_toast(ledger)
		"card":
			_card(ledger)
		"ending":
			_ending(ledger)
		"page":
			_page(ledger)


func _toast(ledger: Node) -> void:
	Settings.shared().set_value(&"story_captions", true)
	Events.player_respawned.emit()
	for node: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if node is LedgerToast:
			(node as LedgerToast).ledger = ledger
	ledger.call(&"report_contraband", &"level_1", &"l1_contraband")


func _card(ledger: Node) -> void:
	for i: int in 10:
		ledger.call(&"report_salvage", &"level_1", StringName("s%d" % i))
	var card := load("res://ui/level_clear/level_clear_screen.tscn").instantiate() as LevelClearScreen
	Events.player_respawned.emit()  # clears the toasts the reports above made
	card.ledger = ledger
	add_child(card)
	Events.skill_point_awarded.emit(&"fun:level_1", 1)
	Events.skill_point_awarded.emit(&"level:level_1", 1)
	Events.skill_point_awarded.emit(&"feat:level_1", 1)
	card.open.call_deferred(&"level_1", 161.4)
	get_tree().create_timer(0.3, true, false, true).timeout.connect(card.skip_strip)


func _ending(ledger: Node) -> void:
	for i: int in 7:
		ledger.call(&"report_salvage", &"level_5", StringName("s%d" % i))
	for i: int in 3:
		ledger.call(&"report_remnant", &"level_5", StringName("r%d" % i))
	ledger.call(&"report_secret", &"level_5", &"l5_open", false)
	var ending := load("res://ui/ending/ending_screen.tscn").instantiate() as EndingScreen
	Events.player_respawned.emit()
	ending.ledger = ledger
	add_child(ending)
	Events.skill_point_awarded.emit(&"boss_clear", 4)
	Events.skill_point_awarded.emit(&"level:level_5", 1)
	Events.skill_point_awarded.emit(&"feat:level_5", 1)
	ending.open.call_deferred(312.4)


func _page(ledger: Node) -> void:
	ledger.call(&"report_secret", &"level_1", &"l1_tool", true)
	var skills := ProofSkills.new()
	add_child(skills)
	var layer := CanvasLayer.new()
	layer.layer = 30
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var page: Control = load("res://ui/ledger/ledger_page.tscn").instantiate()
	page.set(&"ledger", ledger)
	page.set(&"skills", skills)
	layer.add_child(page)
	page.call(&"open", &"level_1", "Abandoned Outskirts")
