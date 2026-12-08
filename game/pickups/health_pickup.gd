extends Area3D
## Walk over to heal. Left in place while the player is at full health.

## For a HUD or sound that cares which pickup it was; health itself arrives on `Events.player_health_changed`.
signal collected(amount: float)

## Name of the `Tuning` field holding how much this heals.
@export var amount_field: StringName = &"health_small_heal"


func _physics_process(_delta: float) -> void:
	# polled, so someone standing on it takes it as soon as they are hurt
	for body: Node3D in get_overlapping_bodies():
		var health: Node = body.get_node_or_null(^"Health")
		var amount: float = Tune.data.get(amount_field)
		if health != null and health.has_method(&"heal") and health.call(&"heal", amount):
			collected.emit(amount)
			set_physics_process(false)
			queue_free()
			return
