extends RefCounted
## Continue or load on a first run of Level 1, saved after the Windmill Basin: Rage stays unlocked, with its
## saved meter and its HUD bar (#2109). A New Game stays locked until the Basin starts.

const PLAYER := "res://player/player.tscn"
const HUD := "res://ui/hud/hud.tscn"
const ARENA := &"l1_a2_windmill_basin"
const SAVED_RAGE := 72.0

var _failed: Array[String] = []
var _world: Node3D
var _rage: Node
var _bar: Control
var _saved_best: Dictionary


func fail(msg: String) -> void:
	_failed.append(msg)


func test_load_after_the_windmill_basin_keeps_rage() -> void:
	await _setup()
	var slots: Node = (load("res://autoload/save_slots.gd") as GDScript).new() as Node
	slots.call(&"apply_resume", _world, {"level": "res://levels/level1/level_1.tscn",
			"arena": "l1_a3_after_the_basin", "cleared": [String(ARENA)], "checkpoint": {"rage": SAVED_RAGE}})
	await _ticks(2)
	if not _rage.call("is_unlocked"):
		fail("Rage locked after loading past the Windmill Basin")
	if absf(float(_rage.get("meter")) - SAVED_RAGE) > 0.01:
		fail("meter %.1f after load, saved %.1f" % [float(_rage.get("meter")), SAVED_RAGE])
	if not _bar.visible:
		fail("HUD Rage bar hidden after loading past the Windmill Basin")
	slots.free()
	_done()


func test_new_game_stays_locked_until_the_basin_starts() -> void:
	await _setup()
	Events.arena_started.emit(&"l1_a1_dry_cistern")
	Events.arena_cleared.emit(&"l1_a1_dry_cistern")
	if _rage.call("is_unlocked") or _bar.visible:
		fail("New Game: Rage unlocked or its bar shown before the Windmill Basin")
	Events.arena_started.emit(ARENA)
	if not _rage.call("is_unlocked") or not _bar.visible:
		fail("Windmill Basin start did not unlock Rage and show its bar")
	_done()


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var progress := Progress.shared()
	_saved_best = progress._best.duplicate()
	progress._best.erase(&"level_1")
	# clearing an arena must not pay skill points into the test run's save
	Events.arena_cleared.disconnect(Callable(tree.root.get_node(^"Skills"), &"_on_arena_cleared"))
	_world = Node3D.new()
	_world.name = "level_1"
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	var basin: Node3D = (load("res://levels/arena/arena.gd") as GDScript).new() as Node3D
	basin.name = "Basin"
	basin.set(&"arena_id", ARENA)
	basin.position = Vector3(40.0, 0.0, 0.0)
	_world.add_child(basin)
	# the scene is current before the player's Rage reads it in `_ready`
	tree.root.add_child(_world)
	tree.current_scene = _world
	_world.add_child((load(PLAYER) as PackedScene).instantiate())
	_rage = _world.get_node("Player/Rage")
	var hud: Node = (load(HUD) as PackedScene).instantiate()
	_world.add_child(hud)
	await _ticks(4)
	_bar = hud.get_node("%RageBar")


func _done() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	Events.arena_cleared.connect(Callable(tree.root.get_node(^"Skills"), &"_on_arena_cleared"))
	Progress.shared()._best = _saved_best
	tree.current_scene = null
	_world.free()


func _ticks(n: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in range(n):
		await tree.physics_frame
