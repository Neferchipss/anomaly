extends Node3D
## Proof scene (#1015): the real boss hall with its four rigged siphon cables frozen at different moments:
## 0 idle sway, 1 the cyan lash tell, 2 the whip, 3 the anchor shot out (snapped, hanging dead).
## Time is stepped by hand so the stills are the same every run.

const HALL := preload("res://levels/level5/l5_boss_heart.tscn")


func _ready() -> void:
	var hall: Node = HALL.instantiate()
	add_child(hall)
	for n: String in ["Player", "HUD"]:
		var node: Node = hall.get_node_or_null(n)
		if node != null:
			hall.remove_child(node)
			node.free()
	var boss: Node3D = load("res://enemies/boss/boss_heart.tscn").instantiate()
	hall.add_child(boss)
	await get_tree().process_frame
	boss.set_process(false)
	boss.set_physics_process(false)
	var cables: Array[BossCable] = []
	_collect(hall, cables)
	cables.sort_custom(func(a: BossCable, b: BossCable) -> bool: return String(a.name) < String(b.name))
	for cable: BossCable in cables:
		cable.set_process(false)
		cable.reset()
		print("CABLE %s at %s" % [cable.name, cable.global_position])
	cables[1].lash(null)
	cables[2].lash(null)
	cables[3].kill_weakpoint()
	var swing: float = Tune.data.boss_cable_lash_swing_s
	var whip: float = Tune.data.boss_cable_lash_whip_s
	_step(cables[0], 1.3)
	_step(cables[1], 0.4)
	_step(cables[2], 0.5 + swing + 0.5 * whip)
	_step(cables[3], 3.5)


func _step(cable: BossCable, seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		cable.advance(1.0 / 60.0)
		t += 1.0 / 60.0


func _collect(node: Node, out: Array[BossCable]) -> void:
	if node is BossCable:
		out.append(node)
	for child: Node in node.get_children():
		_collect(child, out)
