extends Node3D
## Proof stage for #722: a test arena, the real HUD, and a marker standing at -X of the origin.
## It re-emits `Events.player_damaged` every 0.2 s so the capture rig always sees a live wedge.
## Shots put the camera at the origin: looking -Z the marker is on the left, looking +X it is behind.

const ARENA := preload("res://levels/test/test_arena.tscn")
const HUD := preload("res://ui/hud/hud.tscn")

var _marker: Node3D
var _t: float = 0.0


func _ready() -> void:
	add_child(ARENA.instantiate())
	add_child(HUD.instantiate())
	Events.rage_activated.emit()  # Rage border on: the wedge must stay distinct from it
	var mesh := MeshInstance3D.new()
	mesh.mesh = CapsuleMesh.new()
	_marker = mesh
	add_child(_marker)
	_marker.global_position = Vector3(-8.0, 1.0, 0.0)


func _process(delta: float) -> void:
	_t += delta
	if _t >= 0.2:
		_t = 0.0
		Events.player_damaged.emit(30.0, 80.0, _marker)
