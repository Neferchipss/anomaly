extends Node3D
## #1577 proof: the real boss hall (`l5_boss_heart.tscn`) with the boss heart mounted at its
## `BossAnchor`, no player. Shot 0: `begin()`, the eye opens for the wake. Shot 1: Phase 3 with all
## four anchors cut, the core set down on the plinth for the finisher. Shot 2: the iris dies, the
## core and the hall go dark.

const HeartScene := preload("res://enemies/boss/boss_heart.tscn")

var _rig: Node
var _hall: Node3D
var _heart: BossController
var _applied: int = -1


func _ready() -> void:
	_rig = get_parent()
	while _rig != null and _rig.name != "ScreenshotRig":
		_rig = _rig.get_parent()
	_hall = load("res://levels/level5/l5_boss_heart.tscn").instantiate()
	add_child(_hall)
	await get_tree().process_frame
	for n: String in ["HUD", "Player"]:
		var node: Node = _hall.get_node_or_null(NodePath(n))
		if node != null:
			if node is CanvasItem or node is CanvasLayer:
				node.set("visible", false)
			else:
				node.queue_free()
	_heart = HeartScene.instantiate()
	_heart.auto_advance = false
	(_hall.call(&"get_boss_anchor") as Node3D).add_child(_heart)


func _physics_process(_delta: float) -> void:
	if _rig == null or _heart == null or not _heart.is_node_ready():
		return
	var index: int = int(_rig.get(&"_shot_index"))
	if index == _applied or index < 0 or index > 2:
		return
	_applied = index
	match index:
		0:
			_heart.begin()
		1:
			_heart.start_phase(3)
			for cable: BossCable in _heart.cables:
				cable.kill_weakpoint()
		2:
			_heart.core.kill_iris()
	print("[boss finale proof] shot %d: hang target %s, eye %s" % [index,
			_heart.core.get(&"_hang_target_m"), _heart.core.get(&"_iris_amount")])
