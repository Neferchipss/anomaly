extends Control
## Proof scene for #535: plays a short run through the feats and lists the pause-screen lines.

const FeatScript := preload("res://player/feats/feat_tracker.gd")


func _ready() -> void:
	var tracker: Node = FeatScript.new()
	tracker.set(&"save_path", "user://feats_demo.cfg")
	tracker.set(&"skills", Node.new())
	add_child(tracker)
	tracker.set(&"level_id", &"level_2")
	for i: int in 3:
		Events.parry_succeeded.emit(null)
	tracker.set(&"level_id", &"level_1")
	for i: int in 5:
		Events.enemy_killed.emit(null, i < 3)
	Events.level_completed.emit(&"level_1", 90.0)
	var label := Label.new()
	label.add_theme_font_size_override(&"font_size", 28)
	label.position = Vector2(60, 60)
	var text: String = "Feats (a skill point each)\n\n"
	for id: StringName in [&"level_1", &"level_2", &"level_3", &"level_4", &"level_5"]:
		var st: Dictionary = tracker.call(&"status", id)
		text += "%s  %s: %s\n" % ["[x]" if st["done"] else "[ ]", String(id).replace("_", " ").capitalize(), st["text"]]
	label.text = text
	add_child(label)
