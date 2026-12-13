extends Node3D
## #2028 proof: `gun_display.tscn` three times, side on: pistol, rifle, volley from top to bottom.


func _ready() -> void:
	var y: float = 0.36
	for mode: String in ["pistol", "rifle", "volley"]:
		var display: Node3D = (load("res://weapons/gun_display.tscn") as PackedScene).instantiate()
		display.set("mode", mode)
		display.position.y = y
		display.rotation.y = PI * 0.5
		add_child(display)
		var label := Label3D.new()
		label.text = mode.to_upper()
		label.font_size = 40
		label.pixel_size = 0.0012
		label.position = Vector3(-0.72, y, 0.0)
		add_child(label)
		y -= 0.36
