class_name ToyProp
extends StaticBody3D
## An unmarked "toy" (D-006 proposal C): pays nothing, drops nothing, never counts toward Salvage. A hit
## knocks its visual flat on its back; a moment later it creaks upright again. That is the whole joke.
## Shots reach it through `apply_damage`, like a `Breakable`. The visual is the child node `Visual`.

signal knocked()

const FALL_S := 0.18
const LIE_S := 1.6
const RISE_S := 1.1

@export var hit_size: Vector3 = Vector3(1.6, 1.8, 0.3)

var is_down: bool = false


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = hit_size
	shape.shape = box
	shape.position.y = hit_size.y * 0.5
	add_child(shape)


func apply_damage(amount: float, _source: Node, _is_weakpoint := false) -> float:
	if is_down or amount <= 0.0:
		return 0.0
	var visual := get_node_or_null(^"Visual") as Node3D
	if visual == null:
		return 0.0
	is_down = true
	knocked.emit()
	var tween: Tween = create_tween()
	# falls away from the walker (they look toward -Z), pivoting on its foot
	tween.tween_property(visual, "rotation:x", -PI * 0.47, FALL_S).set_ease(Tween.EASE_IN)
	tween.tween_interval(LIE_S)
	tween.tween_property(visual, "rotation:x", 0.0, RISE_S).set_trans(Tween.TRANS_BACK)
	tween.tween_callback(func() -> void: is_down = false)
	return amount
