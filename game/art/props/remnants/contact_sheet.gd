extends Node3D
## Proof scene for the ten Remnant props (#654): all ten on the floor in two rows under the game's
## comic compositor and a sunset-style key light, so shots show them as the player will see them.
## Visual only. Row z=0 is the "3 m" row; the capture spec puts the camera at standing eye height.

const IDS := ["ration_tag", "boot", "wedding_wire", "work_card", "radio_battery",
		"tin_cup", "spectacles", "key_ring", "spoon", "dog_tag"]
const SPACING := 0.34


func _ready() -> void:
	for i in IDS.size():
		var scene := load("res://art/props/remnants/%s.tscn" % IDS[i]) as PackedScene
		var holder := Node3D.new()
		holder.name = IDS[i].to_pascal_case()
		var col := i % 5
		var row := i / 5
		holder.position = Vector3((col - 2) * SPACING, 0.0, row * 0.4 - 0.2)
		holder.rotation_degrees.y = [0.0, 20.0, 0.0, 8.0, 0.0][col] - row * 12.0
		add_child(holder)
		holder.add_child(scene.instantiate())
