extends Node3D
## Proof-only (#1124): kills the Heart in the real Level 5 and lets the silence run until THE END card opens.
var _frames := 0


func _ready() -> void:
	# The ending pauses the tree; keep the screenshot rig ticking so it can take the shot.
	var screen: Node = get_node("EndingScreen")
	screen.connect(&"opened", func() -> void:
		for n: Node in get_tree().root.get_children():
			n.process_mode = Node.PROCESS_MODE_ALWAYS)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 30:
		Events.boss_defeated.emit()
