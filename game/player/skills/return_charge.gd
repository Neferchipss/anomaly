extends Node
## Return Charge (D-005 A §3, #531): a weakpoint kill before landing from a blast jump gives a satchel
## back, at most once per `skill_return_charge_limit_s` shared with the parry satchel drop
## (`SatchelRefundLimit`). Asks `Skills.owns(&"return_charge")` at the moment of the kill.

const LimitScript := preload("res://player/skills/satchel_refund_limit.gd")

## A satchel came back (`WorldSfx` sounds it).
signal satchel_returned()


func _ready() -> void:
	Events.enemy_killed.connect(_on_enemy_killed)


func _on_enemy_killed(_enemy: Node, by_weakpoint: bool) -> void:
	var player := get_parent() as Player
	if not by_weakpoint or player == null or not player.blasted_this_flight():
		return
	if not Skills.owns(&"return_charge"):
		return
	if player.get_node(^"Abilities/Satchel").call(&"get_satchel_count") >= Tune.data.satchel_max:
		return  # nothing to give back: don't burn the limit
	if LimitScript.try_claim():
		player.add_satchels(1)
		satchel_returned.emit()
