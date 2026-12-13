extends RefCounted
## The real Player runs up and down the Level 2 ramps in the assembled level (#1947).
## The Derrick's four `RampZ_*` are fixed by the orchestrator's stuck-enemy work, not here.

const LEVEL := preload("res://levels/level2/level_2.tscn")

## [name, low end, high end] in world space: the two ends of each ramp's walking surface.
const RAMPS: Array = [
	["Derrick RampX_NW", Vector3(-7.0, 0.0, -8.5), Vector3(-12.5, 2.4, -8.5)],
	["Derrick RampX_NE", Vector3(7.0, 0.0, -8.5), Vector3(12.5, 2.4, -8.5)],
	["Derrick RampX_SW", Vector3(-7.0, 0.0, 8.5), Vector3(-12.5, 2.4, 8.5)],
	["Derrick RampX_SE", Vector3(7.0, 0.0, 8.5), Vector3(12.5, 2.4, 8.5)],
	["Bazaar AlleyRamp_W", Vector3(-5.0, -4.5, -52.2), Vector3(-11.4, 0.0, -52.4)],
	["Bazaar AlleyRamp_E", Vector3(5.0, -4.5, -52.2), Vector3(11.4, 0.0, -52.4)],
	["Plaza WestLowerRamp", Vector3(-11.8, -9.27, -90.21), Vector3(-19.08, -6.02, -95.5)],
	["Plaza EastLowerRamp", Vector3(11.8, -9.27, -90.21), Vector3(19.08, -6.02, -95.5)],
	["Plaza WestUpperRamp", Vector3(-20.0, -6.02, -97.9), Vector3(-20.0, -2.77, -103.9)],
	["Plaza EastUpperRamp", Vector3(20.0, -6.02, -97.9), Vector3(20.0, -2.77, -103.9)],
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n: int) -> void:
	for _i: int in n:
		await _tree().physics_frame


## Holds forward from `from` toward `to`; true when the player gets within 0.6 m (flat) of `to` at its height.
func _run(player: Player, from: Vector3, to: Vector3) -> bool:
	var dir := Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()
	player.velocity = Vector3.ZERO
	player.global_position = from + Vector3.UP * 0.15
	player.global_rotation = Vector3(0.0, atan2(-dir.x, -dir.z), 0.0)
	await _frames(8)
	Input.action_press(&"move_forward")
	var frames: int = 0
	while frames < 180 and Vector2(to.x - player.global_position.x, to.z - player.global_position.z).dot(Vector2(dir.x, dir.z)) > 0.3:
		await _tree().physics_frame
		frames += 1
	Input.action_release(&"move_forward")
	var p: Vector3 = player.global_position
	return Vector2(p.x - to.x, p.z - to.z).length() < 1.2 and absf(p.y - to.y) < 0.7


func test_player_walks_up_and_down_every_ramp() -> void:
	var level: Node3D = LEVEL.instantiate()
	_tree().root.add_child(level)
	await _frames(4)
	var player: Player = level.get_node("Player") as Player
	for ramp: Array in RAMPS:
		var low: Vector3 = ramp[1]
		var high: Vector3 = ramp[2]
		var flat := Vector3(high.x - low.x, 0.0, high.z - low.z).normalized()
		var foot: Vector3 = low - flat * 0.8
		var head: Vector3 = high + flat * 0.6
		if not await _run(player, foot, head):
			fail("%s: walking up from %s stopped at %s, want %s" % [ramp[0], foot, player.global_position, head])
		if not await _run(player, head, foot):
			fail("%s: walking down from %s stopped at %s, want %s" % [ramp[0], head, player.global_position, foot])
	Input.action_release(&"move_forward")
	level.get_parent().remove_child(level)
	level.free()
