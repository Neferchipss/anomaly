extends Node3D
## Proof stage for #746: a test arena, the real HUD, and a marker "attacker" ahead on the left.
## It re-emits `Events.parry_succeeded` every frame so the capture rig always sees the flash
## (which really lasts 2 frames) and a fresh CLANG! word. A mag refill is announced first for +FULL.

const ARENA := preload("res://levels/test/test_arena.tscn")
const HUD := preload("res://ui/hud/hud.tscn")

var _marker: Node3D


func _ready() -> void:
	add_child(ARENA.instantiate())
	add_child(HUD.instantiate())
	var mesh := MeshInstance3D.new()
	mesh.mesh = CapsuleMesh.new()
	_marker = mesh
	add_child(_marker)
	_marker.global_position = Vector3(-2.0, 1.0, -8.0)
	Events.ammo_changed.emit(&"rifle", 3, 90)


func _process(_delta: float) -> void:
	Events.ammo_changed.emit(&"rifle", 3, 90)
	Events.ammo_changed.emit(&"rifle", 30, 63)
	Events.parry_succeeded.emit(_marker)
