extends "res://tools/screenshot_rig.gd"
## #2158: the screenshot rig, kept running while the level pauses itself (a long walk hits pause screens), with
## the frame rate printed per shot so a stall shows where it happened.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	super()
	# the pause menu opens when the capture window loses focus and would cover every later picture
	for n: Node in find_children("*", "CanvasLayer", true, false):
		if is_instance_valid(n) and n is PauseMenu:
			n.free()


func _setup_shot(shot: Dictionary) -> void:
	super(shot)
	if shot.has("phase"):
		var hall: Node = _target_root.get_node("BossHall")
		if int(shot["phase"]) == 1:
			hall.begin_fight()
		hall.start_phase(int(shot["phase"]))


func _capture_shot(shot: Dictionary) -> void:
	super(shot)
	if get_tree().paused:
		print("[walk_rig] tree was paused at %s" % shot.get("name", ""))
		get_tree().paused = false
