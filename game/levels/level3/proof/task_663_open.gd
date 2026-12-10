extends Node3D
## Proof-only (#663): opens the padlocked pocket so a still can show inside. Not part of the game.
var _frames := 0


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		var pocket: Node = get_tree().root.find_child("OpenSecret", true, false)
		if pocket != null:
			pocket.call(&"open")
