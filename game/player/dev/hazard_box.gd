extends Area3D
## Dev only: hurts anything inside it that can take damage.

var _until_tick: float = 0.0


func _physics_process(delta: float) -> void:
	var inside: Array[Node3D] = get_overlapping_bodies()
	if inside.is_empty():
		_until_tick = 0.0
		return
	_until_tick -= delta
	if _until_tick > 0.0:
		return
	_until_tick += Tune.data.dev_hazard_tick_s
	for body: Node3D in inside:
		if body.has_method(&"apply_damage"):
			body.call(&"apply_damage", Tune.data.dev_hazard_dps * Tune.data.dev_hazard_tick_s, self)
