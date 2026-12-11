extends Node
## Tuning autoload (`Tune`).
## Loads `res://core/tuning.tres` once and exposes it as `Tune.data` per contract `tuning` (#5).

const TuningScript := preload("res://core/tuning.gd")
const TUNING_PATH := "res://core/tuning.tres"

var data: TuningScript = preload(TUNING_PATH) as TuningScript


func _ready() -> void:
	DisplayServer.window_set_title("Anomaly %s" % GameVersion.get_version())
	if data == null:
		push_error("Tune: failed to load %s; falling back to default Tuning resource." % TUNING_PATH)
		data = TuningScript.new()
