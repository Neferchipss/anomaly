extends Node3D
## Proof scene (#476): the Herald proof stage (cabled Claws) plus damage numbers. Every 24 physics
## frames a cabled Claw takes a body hit (grey RESISTED) and a weakpoint hit (amber).

const StageScene := preload("res://enemies/herald/proof/herald_proof.tscn")
const DamageNumbersScene := preload("res://ui/damage_numbers/damage_numbers.tscn")

var _frame: int = 0
var _claw: Node3D


func _ready() -> void:
	add_child(StageScene.instantiate())
	add_child(DamageNumbersScene.instantiate())


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame < 40 or _frame % 60 != 0:
		return
	if _claw == null:
		for n: Node in find_children("*", "Node3D", true, false):
			if &"body_damage_scale" in n and float(n.get(&"body_damage_scale")) < 1.0:
				_claw = n as Node3D
				break
	if _claw == null:
		return
	var base: Vector3 = _claw.global_position
	Events.hit_landed.emit(_claw, base + Vector3(0.0, 1.0, -0.3), Vector3.BACK, 6.0, false, false)
	Events.hit_landed.emit(_claw, base + Vector3(0.0, 1.9, -0.3), Vector3.BACK, 96.0, true, false)
