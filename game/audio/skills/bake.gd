extends SceneTree
## Rewrites the four skill-tree WAVs from the synth:
## `godot --headless --path game --script res://audio/skills/bake.gd`

const Synth := preload("res://audio/skills/skill_ui_sfx_synth.gd")


func _initialize() -> void:
	var report: Dictionary = Synth.bake_all()
	for id: StringName in report:
		var r: Dictionary = report[id]
		print("%s %s %s" % [r["path"], error_string(r["error"]), r["stats"]])
	quit()
