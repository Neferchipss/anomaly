extends Node3D
## Proof scene (#341): four Claws held mid-swipe in the Dry Cistern. Left to right: Swipe 1
## wind-up with the cyan parry glint, two strikes, and one taking a mask hit.

const CisternScene := preload("res://levels/level1/l1_a1_dry_cistern.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")

## x position, swipe index, strike progress (< 0 = wind-up), parry glint, mask hit.
const LINEUP: Array = [
	[-2.5, 1, -1.0, true, false],
	[-0.85, 1, 0.72, false, false],
	[0.85, 2, 0.72, false, false],
	[2.5, 2, -1.0, false, true],
]

var _mask_hit_visual: Node


func _ready() -> void:
	var level: Node = CisternScene.instantiate()
	for node_name: String in ["Player", "HUD"]:
		var node: Node = level.get_node(node_name)
		level.remove_child(node)
		node.free()
	add_child(level)

	for entry: Array in LINEUP:
		var claw: Node3D = ClawScene.instantiate()
		claw.set("ai_enabled", false)
		claw.position = Vector3(entry[0], 0.05, 3.4 if absf(entry[0]) > 2.0 else 1.8)
		claw.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		add_child(claw)
		var visual: Node = claw.get_node(^"VisualRoot")
		var swipe: int = entry[1]
		var progress: float = entry[2]
		if progress < 0.0:
			visual.call(&"set_swipe_tell", true, swipe, 0.85)
		else:
			visual.call(&"set_swipe_strike", true, swipe, progress)
		if entry[3]:
			claw.call(&"start_parry_tell", INF, swipe - 1)
		if entry[4]:
			claw.get_node(^"MaskHitbox").call(&"hit", 8.0, null)
			_mask_hit_visual = visual

	# A fifth one in front, just killed through the mask.
	var killed: Node3D = ClawScene.instantiate()
	killed.set("ai_enabled", false)
	killed.set("auto_cleanup_on_death", false)
	killed.position = Vector3(0.0, 0.05, 4.6)
	killed.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	add_child(killed)
	killed.get_node(^"MaskHitbox").call(&"hit", 60.0, null)


func _process(_delta: float) -> void:
	if _mask_hit_visual != null:
		_mask_hit_visual.call(&"trigger_hit_flash", true)
