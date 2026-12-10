extends Node3D
## Proof capture only: Level 1 with the speedrun timer switched on and one arena split showing.


func _init() -> void:
	# Before the HUD is ready. A proof run must never write to the player's own settings.
	Settings._shared = Settings.new("user://settings_proof.cfg")
	Settings.shared().set_value(&"speedrun_timer_enabled", true)


func _ready() -> void:
	_clear_a1.call_deferred()


func _clear_a1() -> void:
	# Give the clock a believable time, then record a split.
	var timer := get_tree().get_first_node_in_group(&"speedrun_timer") as SpeedrunTimer
	if timer != null:
		timer.elapsed_s = 72.4
	Events.arena_cleared.emit(&"l1_a1_dry_cistern")
