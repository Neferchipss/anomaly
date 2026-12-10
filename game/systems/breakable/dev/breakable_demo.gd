extends Node3D
## #628 proof: a marked crate, drum and lamp, with an enemy dummy beside the drum. After 60 physics
## ticks they break as if shot (source = the player), so the drops and the burst show in the next still.

const BreakableScript := preload("res://systems/breakable/breakable.gd")
const DUMMY := preload("res://weapons/dev/target_dummy.tscn")
const BREAK_TICK := 60

var _ticks: int = 0
var _props: Array[Node] = []
var _player: Node


func _ready() -> void:
	_player = $Player
	var gun: Node = _player.get_node("Camera/MultiF")
	var snapshot: Dictionary = gun.call(&"ammo_snapshot")
	snapshot[&"rifle"] = Vector2i(snapshot[&"rifle"].x, 0)
	gun.call(&"restore_ammo", snapshot)
	_add("crate", Vector3(-3.0, 0.0, -2.0))
	_add("drum", Vector3(0.0, 0.0, -2.0))
	_add("lamp", Vector3(3.0, 2.4, -2.0))
	var dummy: Node3D = DUMMY.instantiate()
	dummy.position = Vector3(0.9, 0.0, -2.6)
	add_child(dummy)


func _add(kind: String, at: Vector3) -> void:
	var prop: Node3D = BreakableScript.new()
	prop.set(&"kind", kind)
	prop.set(&"level_id", &"level_1")
	prop.name = kind
	prop.position = at
	add_child(prop)
	_props.append(prop)


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if _ticks == BREAK_TICK:
		for prop: Node in _props:
			prop.call(&"apply_damage", 10.0, _player)
