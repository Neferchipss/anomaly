extends Node
## Proof for #650: the impact-feel proof range with the Options slider set to `feel_percent`
## (the scene `option_proof_0.tscn` sets 0), so the same explosion can be captured at 100 and at 0.

@export_range(0, 100) var feel_percent: int = 100


func _enter_tree() -> void:
	Tune.data.impact_feel_intensity = feel_percent / 100.0
