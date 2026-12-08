extends Node3D
## Proof scene controller for Task #125 (Jackal Claw).
## Area A (x = 0): live pack of 5 Jackal Claws rushing 10 m and fanning into a front half-ring
## around `PlayerAnchor`, with up to 2 triggering live cyan (#36f0ff) swipe tells.
## Area B (x = 45): exact 10 m readability showcase (idle silhouette, Swipe 1 tell, Swipe 2 tell)
## facing +Z toward the 10 m eye-height camera.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const ClawVisualScript := preload("res://enemies/jackal_claw/jackal_claw_visual.gd")
const AttackTokenPoolScript := preload("res://enemies/base/attack_token_pool.gd")

@onready var _player_anchor: Node3D = %PlayerAnchor
@onready var _pack_root: Node3D = %LivePack
@onready var _showcase_root: Node3D = %ShowcaseLineup

var _token_pool: AttackTokenPoolScript
var _showcase_visuals: Array[Dictionary] = []


func _ready() -> void:
	_token_pool = AttackTokenPoolScript.new()
	_token_pool.name = "AttackTokenPool"
	add_child(_token_pool)
	_spawn_live_pack()
	_spawn_showcase_lineup()


func _process(delta: float) -> void:
	for item: Dictionary in _showcase_visuals:
		var visual: ClawVisualScript = item["visual"] as ClawVisualScript
		if visual == null:
			continue
		var swipe_idx: int = int(item["swipe_index"])
		if swipe_idx > 0:
			visual.set_swipe_tell(true, swipe_idx, 0.85)
		visual.update_pose(delta, 0.0)


func _spawn_live_pack() -> void:
	# 5 Jackal Claws spawn clustered 10 m ahead of PlayerAnchor (z = 8 -> spawn z = -2).
	var offsets_x: Array[float] = [-1.4, -0.7, 0.0, 0.7, 1.4]
	for i: int in offsets_x.size():
		var claw: Node3D = ClawScene.instantiate()
		claw.name = "PackClaw_%d" % (i + 1)
		claw.position = Vector3(offsets_x[i], 0.0, -2.0)
		_pack_root.add_child(claw)
		claw.call(&"set_attack_token_pool", _token_pool)
		claw.call(&"set_target", _player_anchor)


func _spawn_showcase_lineup() -> void:
	var configs: Array[Dictionary] = [
		{"name": "ShowcaseIdle", "x": 41.8, "swipe": 0},
		{"name": "ShowcaseSwipe1", "x": 45.0, "swipe": 1},
		{"name": "ShowcaseSwipe2", "x": 48.2, "swipe": 2},
	]
	for cfg: Dictionary in configs:
		var claw: Node3D = ClawScene.instantiate()
		claw.name = String(cfg["name"])
		claw.set("ai_enabled", false)
		claw.position = Vector3(float(cfg["x"]), 0.0, 0.0)
		claw.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		_showcase_root.add_child(claw)
		# Keep showcase Claws completely isolated from Area A's live pack queries.
		claw.remove_from_group(&"jackal_claw")
		var swipe_idx: int = int(cfg["swipe"])
		if swipe_idx > 0:
			claw.call(&"start_parry_tell", INF, swipe_idx - 1)
		var visual: ClawVisualScript = claw.get_node_or_null(^"VisualRoot") as ClawVisualScript
		if visual != null:
			if swipe_idx > 0:
				visual.set_swipe_tell(true, swipe_idx, 0.85)
			visual.update_pose(0.016, 0.0)
			_showcase_visuals.append({"visual": visual, "swipe_index": swipe_idx})
