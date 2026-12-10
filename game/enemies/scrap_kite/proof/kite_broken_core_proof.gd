extends Node3D
## Proof stage for #853: the real Hanging Derrick with a Scrap Kite just after its lift core
## breaks (ruptured canister showing, crash pose), plus an intact Kite beside it for comparison.

const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const LevelScene := preload("res://levels/level2/l2_a2_hanging_derrick.tscn")

var _posed: Array[ScrapKite] = []


func _ready() -> void:
	add_child(LevelScene.instantiate())
	_stage(Vector3(-1.0, 3.2, 3.0), 160.0, false)
	_stage(Vector3(2.4, 3.2, 3.0), 200.0, true)


func _process(delta: float) -> void:
	for kite: ScrapKite in _posed:
		kite.get_visual().update_pose(delta, 0.0)


func _stage(at: Vector3, yaw_deg: float, broken: bool) -> void:
	var kite: ScrapKite = KiteScene.instantiate()
	kite.ai_enabled = false
	kite.position = at
	kite.rotation_degrees.y = yaw_deg
	add_child(kite)
	kite.set_physics_process(false)
	_posed.append(kite)
	if broken:
		var visual: ScrapKiteVisual = kite.get_visual()
		visual.set_pose(ScrapKiteVisual.Pose.TUMBLE)
		visual.burst_core()
