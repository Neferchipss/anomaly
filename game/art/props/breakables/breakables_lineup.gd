extends Node3D
## Lineup (#629): five props intact in the back row, the broken versions in front, plus the bare rivet mark.
## Also used by breakables_level1_still.tscn to drop the same set onto the Level 1 floor.

const PROP := preload("res://art/props/breakables/breakable_prop.gd")
const KINDS := ["crate", "drum", "lamp", "jar", "junk"]

@export var spacing: float = 1.9
@export var origin: Vector3 = Vector3.ZERO
@export var lamp_height: float = 2.2


func _ready() -> void:
	for i: int in KINDS.size():
		var x := (i - (KINDS.size() - 1) * 0.5) * spacing
		for row: int in 2:
			var p: Node3D = PROP.new()
			p.kind = KINDS[i]
			p.broken = row == 1
			var y := lamp_height if KINDS[i] == "lamp" else 0.0
			p.position = origin + Vector3(x + (0.5 if row == 1 else 0.0), y, 1.5 if row == 1 else -0.6)
			add_child(p)
	var mark: Node3D = PROP.new()
	mark.kind = "rivet_mark"
	mark.position = origin + Vector3(0, 0.45, 3.0)
	add_child(mark)
