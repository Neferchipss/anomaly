extends Node3D
## Proof capture only (#657): the level-clear card with a private Ledger in one of three states.
@export_enum("nothing", "one_mark", "all_marks") var state: String = "nothing"


func _ready() -> void:
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor.name == &"ScreenshotRig":
			ancestor.process_mode = Node.PROCESS_MODE_ALWAYS
		ancestor = ancestor.get_parent()
	Progress._shared = Progress.new("user://progress_proof.cfg")
	Progress.shared().reset()
	var ledger: Node = load("res://autoload/ledger.gd").new()
	ledger.set(&"autosave", false)
	if state != "nothing":
		var salvage: int = 12 if state == "all_marks" else 10
		for i in salvage:
			ledger.call(&"report_salvage", &"level_1", StringName("s%d" % i))
	if state == "all_marks":
		for i in 3:
			ledger.call(&"report_remnant", &"level_1", StringName("r%d" % i))
		ledger.call(&"report_secret", &"level_1", &"open1", false)
	var screen := load("res://ui/level_clear/level_clear_screen.tscn").instantiate() as LevelClearScreen
	screen.ledger = ledger
	add_child(screen)
	if state != "nothing":
		Events.skill_point_awarded.emit(&"fun:level_1", 1)
	Events.level_completed.emit.call_deferred(&"level_1", 161.4)
	get_tree().create_timer(0.6, true, false, true).timeout.connect(screen.skip_strip)
