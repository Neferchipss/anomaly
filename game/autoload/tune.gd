extends Node
## Tuning autoload (`Tune`).
## Loads `res://core/tuning.tres` once and exposes it as `Tune.data` per contract `tuning` (#5).

const TUNING_PATH := "res://core/tuning.tres"

var data: Tuning = preload(TUNING_PATH) as Tuning


func _ready() -> void:
	if data == null:
		push_error("Tune: failed to load %s; falling back to default Tuning resource." % TUNING_PATH)
		data = Tuning.new()
