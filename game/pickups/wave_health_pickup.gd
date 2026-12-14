extends "res://pickups/health_pickup.gd"
## Arena health that comes back with each wave of its own arena (#2294). Taken, it only hides; the next
## `wave_started` or a restart brings it back.

var _arena: Node = null


func _ready() -> void:
	super._ready()
	var at: Node = get_parent()
	while at != null and _arena == null:
		_arena = at.get_node_or_null(^"Arena")
		at = at.get_parent()
	Events.wave_started.connect(_on_wave_started)


## Never by timer: only a new wave or a restart.
func respawn_delay_s() -> float:
	return INF


func _on_wave_started(arena_id: StringName, _wave: int) -> void:
	if _arena != null and arena_id == _arena.call(&"resolved_arena_id"):
		restore_now()
