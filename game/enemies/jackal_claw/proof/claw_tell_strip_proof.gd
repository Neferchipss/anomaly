extends Node3D
## Proof scene (#2042): the Claw swipe's warning at its three moments, one Claw each, in the Dry
## Cistern: the cue (0.55 s to contact), the shared build-up (last 0.2 s) and contact.

const CisternScene := preload("res://levels/level1/l1_a1_dry_cistern.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")

## Seconds into the swipe's warning; a value past the tell is the strike.
const MOMENTS: Array[float] = [0.1, 0.45, 0.6]
const SPACING_M := 3.0


func _ready() -> void:
	var level: Node = CisternScene.instantiate()
	for node_name: String in ["Player", "HUD"]:
		var node: Node = level.get_node(node_name)
		level.remove_child(node)
		node.free()
	add_child(level)
	var tell_s: float = Tune.data.jackal_claw_swipe_tell_s
	for i: int in MOMENTS.size():
		var claw: Node3D = ClawScene.instantiate()
		claw.set("ai_enabled", false)
		claw.position = Vector3((i - 1) * SPACING_M, 0.05, 2.4)
		claw.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		add_child(claw)
		var visual: Node = claw.get_node(^"VisualRoot")
		var at: float = MOMENTS[i]
		if at < tell_s:
			visual.call(&"set_swipe_tell", true, 1, at / tell_s)
			claw.call(&"start_parry_tell", tell_s, 0)
			# run the real tell to this moment, then hold it there
			var tell: ParryTell = (claw.call(&"get_parry_tells") as Array)[0]
			tell._process(at)
			tell.set_process(false)
		else:
			visual.call(&"set_swipe_strike", true, 1, 0.7)
