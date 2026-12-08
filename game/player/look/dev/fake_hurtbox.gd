extends StaticBody3D
## Dev and tests only: stands in for `Hurtbox` (contract `damage`) until #68 is on main.

@export var is_weakpoint: bool = false


func hit(amount: float, _source: Node) -> float:
	return amount
