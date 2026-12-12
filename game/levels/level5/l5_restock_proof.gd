extends Node3D
## Proof driver for #1123. Not shipped. Two copies of the boss stage 200 m apart, each with
## GalleryStation_0 emptied: the left one (no fight) stays empty, the right one (fight active)
## gets `boss_weakpoint_destroyed` and puts a pickup back out.

const STAGE_SCENE := preload("res://levels/level5/l5_boss_heart.tscn")


func _ready() -> void:
	var before := _make_stage(Vector3.ZERO)
	var after := _make_stage(Vector3(200.0, 0.0, 0.0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	for st: BossHeartStage in [before, after]:
		var station: SupplyStation = st.get_supply_stations()[0]
		var p: Node3D = station.get_pickup()
		p.emit_signal(&"collected", 1.0)
		p.free()
	after.begin_fight(null)
	after.set_process(false)
	await get_tree().physics_frame
	Events.boss_weakpoint_destroyed.emit(&"joint_0", 3)


func _make_stage(at: Vector3) -> BossHeartStage:
	var stage := STAGE_SCENE.instantiate() as BossHeartStage
	stage.position = at
	add_child(stage)
	for n: String in ["Player", "HUD"]:
		var node: Node = stage.get_node_or_null(n)
		if node != null:
			stage.remove_child(node)
			node.free()
	return stage
