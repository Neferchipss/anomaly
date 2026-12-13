extends Node3D
## Proof scene for #631: a crate, drum, lamp and jar break one after another (every 0.9 s), each
## with its sound and comic word. The clip has no sound; the length/peak table is in
## `kb/references/smash-feel.md`.

const BreakableScript := preload("res://systems/breakable/breakable.gd")
const KINDS: Array[String] = ["crate", "drum", "lamp", "jar"]
const STEP_S := 0.9

var _props: Array[Node] = []
var _clock: float = -0.4
var _next: int = 0


func _ready() -> void:
	for i: int in KINDS.size():
		var prop: StaticBody3D = BreakableScript.new()
		prop.set(&"kind", KINDS[i])
		prop.set(&"marked", false)
		prop.name = KINDS[i]
		prop.position = Vector3(-3.6 + 2.4 * i, 1.6 if KINDS[i] == "lamp" else 0.0, -6.0)
		add_child(prop)
		_props.append(prop)


func _process(delta: float) -> void:
	_clock += delta
	if _clock >= STEP_S * _next and _next < _props.size():
		_props[_next].call(&"apply_damage", 5.0, null)
		_next += 1
