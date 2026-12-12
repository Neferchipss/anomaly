extends RefCounted
## Rage is dark in Level 1's Dry Cistern on a first run and switches on at the Windmill Basin (#1073).

const PLAYER := "res://player/player.tscn"
const ARENA := &"l1_a2_windmill_basin"

var _failed: Array[String] = []
var _world: Node3D
var _rage: Node
var _unlock_events: int = 0
var _saved_best: Dictionary


func fail(msg: String) -> void:
	_failed.append(msg)


func test_first_run_starts_locked_and_dead() -> void:
	await _setup(&"level_1", false)
	if _rage.call("is_unlocked"):
		fail("Rage unlocked on a first run of level_1")
	Events.hit_landed.emit(_world, Vector3.ZERO, Vector3.UP, 500.0, true, false)
	_rage.call("register_parry")
	if float(_rage.get("meter")) != 0.0:
		fail("locked Rage gained %.1f" % float(_rage.get("meter")))
	Input.action_press(&"rage")
	await _ticks(2)
	Input.action_release(&"rage")
	if bool(_rage.get("is_active")):
		fail("rage action did something while locked")
	if Skills.is_tool_available(&"rage"):
		fail("Skills says the locked Rage is available")
	_done()


func test_windmill_basin_unlocks_once() -> void:
	await _setup(&"level_1", false)
	Events.arena_started.emit(&"l1_a1_dry_cistern")
	if _rage.call("is_unlocked"):
		fail("Dry Cistern unlocked Rage")
	Events.arena_started.emit(ARENA)
	Events.arena_started.emit(ARENA)
	if not _rage.call("is_unlocked") or _unlock_events != 1:
		fail("Windmill Basin: unlocked=%s, tool_unlocked x%d" % [_rage.call("is_unlocked"), _unlock_events])
	if not Skills.is_tool_available(&"rage"):
		fail("Skills says unlocked Rage is not available")
	Events.hit_landed.emit(_world, Vector3.ZERO, Vector3.UP, 100.0, true, false)
	if float(_rage.get("meter")) <= 0.0:
		fail("unlocked Rage did not gain")
	_done()


func test_completed_level_1_starts_unlocked() -> void:
	await _setup(&"level_1", true)
	if not _rage.call("is_unlocked"):
		fail("Rage locked on a replay of level_1")
	_done()


func test_level_2_starts_unlocked() -> void:
	await _setup(&"level_2", false)
	if not _rage.call("is_unlocked"):
		fail("Rage locked in level_2")
	_done()


func test_dry_cistern_restart_stays_locked_and_basin_restart_stays_unlocked() -> void:
	await _setup(&"level_1", false)
	Events.arena_started.emit(&"l1_a1_dry_cistern")
	_world.get_node("Player").call("apply_damage", 100000.0, null)
	await _ticks(ceili(Tune.data.player_death_delay_s * Engine.physics_ticks_per_second) + 5)
	if _rage.call("is_unlocked"):
		fail("restart in the Dry Cistern unlocked Rage")
	Events.arena_started.emit(ARENA)
	_world.get_node("Player").call("apply_damage", 100000.0, null)
	await _ticks(ceili(Tune.data.player_death_delay_s * Engine.physics_ticks_per_second) + 5)
	if not _rage.call("is_unlocked"):
		fail("restart in the Windmill Basin locked Rage again")
	_done()


func test_hud_hides_the_rage_bar_until_tool_unlocked() -> void:
	await _setup(&"level_1", false)
	var hud: Node = (load("res://ui/hud/hud.tscn") as PackedScene).instantiate()
	_world.add_child(hud)
	await _ticks(3)
	var bar: Control = hud.get_node("%RageBar")
	if bar.visible:
		fail("Rage bar visible while Rage is locked")
	Events.arena_started.emit(ARENA)
	if not bar.visible:
		fail("Rage bar still hidden after the Windmill Basin locks")
	_done()


func _setup(level: StringName, completed: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var progress := Progress.shared()
	_saved_best = progress._best.duplicate()
	progress._best.erase(&"level_1")
	if completed:
		progress._best[&"level_1"] = 100.0
	_world = Node3D.new()
	_world.name = String(level)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	# the scene is current before the player's Rage reads it in `_ready`
	tree.root.add_child(_world)
	tree.current_scene = _world
	_world.add_child((load(PLAYER) as PackedScene).instantiate())
	_rage = _world.get_node("Player/Rage")
	_unlock_events = 0
	Events.tool_unlocked.connect(_on_tool_unlocked)
	await _ticks(4)


func _done() -> void:
	Events.tool_unlocked.disconnect(_on_tool_unlocked)
	Progress.shared()._best = _saved_best
	var tree := Engine.get_main_loop() as SceneTree
	tree.current_scene = null
	_world.free()


func _on_tool_unlocked(tool: StringName) -> void:
	if tool == &"rage":
		_unlock_events += 1


func _ticks(n: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in range(n):
		await tree.physics_frame
