extends Node3D
## #1604 proof: the real boss hall (`l5_boss_heart.tscn`) with the boss heart mounted at its
## `BossAnchor` the way the stage mounts it, no player, the fight started (Phase 1). The two
## near cables are retired so they fall: they lie on the hall floor, with the Core's base on the plinth.

const HeartScene := preload("res://enemies/boss/boss_heart.tscn")

var _hall: Node3D
var _heart: BossController
var _started: bool = false


func _ready() -> void:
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
	if _started or _heart == null or not _heart.is_node_ready():
		return
	_started = true
	_heart.begin()
	for c: BossCable in _heart.cables:
		if c.position.z > 0.0:
			c.retire()
	var cable: BossCable = _heart.cables[0]
	print("[boss floor proof] core base %.2f, cable floor %.2f, anchor %.2f" % [
			_heart.core.global_position.y, cable.floor_y, cable.anchor.global_position.y])
