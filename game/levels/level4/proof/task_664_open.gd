extends Node3D
## Proof-only (#664): opens the padlocked pocket and the tool pocket so stills can show inside. Not part of the game.
var _frames := 0


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		for pocket_name: String in ["OpenSecret", "ToolSecret"]:
			var pocket: Node = get_tree().root.find_child(pocket_name, true, false)
			if pocket != null:
				pocket.call(&"open")
