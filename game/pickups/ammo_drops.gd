extends "res://pickups/health_drops.gd"
## D-002: a pistol weakpoint kill leaves an ammo pickup for whichever of the rifle or volley gun is
## emptier (child of `Player`, next to `HealthDrops`; shares its floor search and clear-on-death).
## Rifle and volley kills, and body kills, drop none; a locked volley gun never gets one.
## With Scavenger (D-005) the drop is bigger, starts where the enemy died and flies to the player.

const RIFLE_PICKUP := preload("res://pickups/ammo_rifle_pickup.tscn")
const VOLLEY_PICKUP := preload("res://pickups/ammo_volley_pickup.tscn")


func _on_enemy_killed(enemy: Node, by_weakpoint: bool) -> void:
	var body := enemy as Node3D
	if not by_weakpoint or body == null:
		return
	var gun: Node = get_parent().get_node_or_null(^"Camera/MultiF")
	if gun == null or gun.call(&"current_mode") != &"pistol":
		return
	var mode: StringName = _emptier_mode(gun)
	if mode == &"":
		return
	_drop_ammo.call_deferred(body.global_position, mode, Skills.owns(&"scavenger"))


## `&"rifle"` or `&"volley"`: the unlocked, finite mode with the lower reserve fraction (tie: rifle);
## `&""` when every such mode is full.
func _emptier_mode(gun: Node) -> StringName:
	var best: StringName = &""
	var best_fraction: float = 1.0
	var modes: Array[StringName] = [&"rifle"]
	if ToolUnlocks.allows(gun, &"volley"):
		modes.append(&"volley")
	for mode: StringName in modes:
		var cap: int = gun.call(&"reserve_max", mode)
		var held: int = gun.call(&"reserve", mode)
		if cap <= 0 or held < 0 or held >= cap:
			continue # infinite or full: nothing to refill
		var fraction: float = float(held) / float(cap)
		if fraction < best_fraction:
			best = mode
			best_fraction = fraction
	return best


func _drop_ammo(from: Vector3, mode: StringName, flies: bool) -> void:
	# a flying drop needs no floor to rest on: a kill over a pit still pays
	var at: Variant = from if flies else _floor_below(from)
	if at == null:
		return
	var volley: bool = mode == &"volley"
	var pickup: Node3D = (VOLLEY_PICKUP if volley else RIFLE_PICKUP).instantiate()
	var field: StringName = &"ammo_drop_volley_shells" if volley else &"ammo_drop_rifle_rounds"
	if flies:
		field = &"skill_scavenger_volley_shells" if volley else &"skill_scavenger_rifle_rounds"
		pickup.set(&"fly_to", get_parent())
	pickup.set(&"amount_field", field)
	pickup.position = at
	add_child(pickup)
