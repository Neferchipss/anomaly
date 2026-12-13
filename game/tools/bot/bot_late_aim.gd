extends Node
## Runs between the bodies' movement and the bot's gun each physics tick, so `BotRunner` can
## aim at where the target is when the shot is cast.


func _physics_process(_delta: float) -> void:
	get_parent().call("apply_late_aim")
