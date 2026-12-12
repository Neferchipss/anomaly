extends RefCounted
## A four-minute fight (240 simulated s) in the biggest arena and in the boss hall must not leak (#1394).
## The bot fires every mode, throws satchels and uses Rage; this test adds parries, respawns the
## waves when the arena clears, and keeps the boss hall fed with fodder and phases. Every 30 s it
## samples the node count, object count and orphan count and prints the top node classes.

const BOT_RUNNER_SCENE := preload("res://tools/bot/bot_runner.tscn")
const SOAK_S := 240.0
const SAMPLE_EVERY_S := 30.0
const WARMUP_S := 60.0
## 0.133 s of game time per physics tick, played 16x faster than the wall clock.
const TICKS_PER_SECOND := 120
const TIME_SCALE := 16.0
## Boss hall fodder wave + phase change period; divides the sample period so every sample lands at
## the same point of the wave cycle (live fodder would otherwise swing the count by hundreds).
const WAVE_EVERY_S := 10.0
const MAX_LIVE_FODDER := 8
const MAX_NODE_GROWTH := 0.15
const MAX_ORPHAN_GROWTH := 20
const TOP_CLASSES := 6

var _failed: Array[String] = []
var _clear_hook: Callable = Callable()


func fail(msg: String) -> void:
	_failed.append(msg)


func test_killing_yard_four_minute_fight_stays_flat() -> void:
	await _soak("res://levels/level4/l4_a2_killing_yard.tscn", false)


func test_boss_hall_four_minute_fight_stays_flat() -> void:
	await _soak("res://levels/level5/l5_boss_heart.tscn", true)


func _soak(scene_path: String, boss_hall: bool) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var label: String = scene_path.get_file().get_basename()
	var runner: Node3D = BOT_RUNNER_SCENE.instantiate() as Node3D
	runner.call("configure", {
		"scene_path": scene_path,
		"max_duration_s": SOAK_S + 5.0,
		"aim_accuracy": 0.7,
		"weakpoint_chance": 0.35,
		"reaction_time_s": 0.2,
		"rng_seed": 1394,
		"run_id": "soak_" + label,
		"auto_start": false,
		"quit_on_finish": false,
	})
	var old_tps: int = Engine.physics_ticks_per_second
	var old_scale: float = Engine.time_scale
	Engine.physics_ticks_per_second = TICKS_PER_SECOND
	Engine.time_scale = TIME_SCALE
	tree.root.add_child(runner)
	runner.call("start_run")
	var arena: Node = runner.call("get_arena") as Node
	var player: Node3D = runner.call("get_player") as Node3D
	var stage: Node = null
	if boss_hall:
		stage = runner.get("_world_root") as Node
		stage.call("begin_fight", player)
	elif arena != null:
		# Respawn the waves whenever the arena clears, so the fight never ends.
		_clear_hook = _on_cleared.bind(runner, arena, player)
		Events.arena_cleared.connect(_clear_hook)
	else:
		fail("%s: no arena found" % label)

	var started_ms: int = Time.get_ticks_msec()
	var ticks: int = 0
	var step: float = TIME_SCALE / float(TICKS_PER_SECOND)
	var max_ticks: int = int((SOAK_S + 2.0) / step)
	var samples: Dictionary = {}
	var next_sample: float = SAMPLE_EVERY_S
	var parry_down: bool = false
	var next_wave_s: float = 5.0
	while ticks < max_ticks:
		await tree.physics_frame
		ticks += 1
		var t: float = float(ticks) * step
		if parry_down:
			Input.action_release(&"parry")
			parry_down = false
		elif ticks % 50 == 0:
			Input.action_press(&"parry")
			parry_down = true
		if boss_hall and stage != null and t >= next_wave_s:
			next_wave_s += WAVE_EVERY_S
			# Keep the live fodder steady: a bot that falls behind (slow CI) is load, not a leak.
			# start_phase() sends its own fodder too, so both are gated by the same live count.
			var live: Node = stage.get("_enemies") as Node
			var live_n: int = live.get_child_count() if live != null else 0
			if live_n < MAX_LIVE_FODDER:
				stage.call("spawn_wave", 4)
				var cycle: int = int(t / WAVE_EVERY_S) % 3
				stage.call("start_phase", 1 + cycle)
				if cycle == 2:
					stage.call("drop_refill")
		if t >= next_sample:
			next_sample += SAMPLE_EVERY_S
			samples[int(round(t))] = _sample(tree, label, t)
		if not bool(runner.call("is_running")):
			break
	var real_s: float = float(Time.get_ticks_msec() - started_ms) / 1000.0
	Input.action_release(&"parry")
	_cleanup(tree, runner)
	Engine.physics_ticks_per_second = old_tps
	Engine.time_scale = old_scale

	print("[soak] %s: %d ticks simulated in %.1f s real" % [label, ticks, real_s])
	var warm: Dictionary = samples.get(int(WARMUP_S), {}) as Dictionary
	var last: Dictionary = samples.get(int(SOAK_S), {}) as Dictionary
	if warm.is_empty() or last.is_empty():
		fail("%s: missing the 60 s or 240 s sample (run ended early at tick %d)" % [label, ticks])
		return
	# Live enemies (rigs, hit boxes, bottles) come and go with the wave phase, so the 60 s and
	# 240 s samples can land on a big or a small wave. Debris, decals, audio players and bursts
	# are not enemies, so they stay in the count and a real leak still shows.
	var nodes_warm: int = int(warm["settled"])
	var nodes_end: int = int(last["settled"])
	var limit: int = int(ceil(float(nodes_warm) * (1.0 + MAX_NODE_GROWTH)))
	print("[soak] %s: settled node growth %.1f%% (%d -> %d, limit %d%%)" % [
		label, 100.0 * float(nodes_end - nodes_warm) / float(maxi(nodes_warm, 1)), nodes_warm, nodes_end, int(MAX_NODE_GROWTH * 100.0)])
	if nodes_end > limit:
		fail("%s: node count grew from %d (60 s) to %d (240 s), limit %d" % [label, nodes_warm, nodes_end, limit])
	var orphan_growth: int = int(last["orphans"]) - int(warm["orphans"])
	if orphan_growth > MAX_ORPHAN_GROWTH:
		fail("%s: orphan nodes grew by %d (limit %d)" % [label, orphan_growth, MAX_ORPHAN_GROWTH])


func _on_cleared(_id: StringName, runner: Node, arena: Node, player: Node3D) -> void:
	# The bot ends its run on the first clear: undo that, then restart the arena from IDLE.
	var telemetry: Object = runner.get("_telemetry") as Object
	if telemetry != null:
		telemetry.set("_arena_cleared", false)
	_restart_arena.call_deferred(arena, player)


func _restart_arena(arena: Node, player: Node3D) -> void:
	if not is_instance_valid(arena):
		return
	arena.set("_state", 0)
	arena.call("start_arena", player)


func _sample(tree: SceneTree, label: String, t: float) -> Dictionary:
	var counts: Dictionary = {}
	_count_classes(tree.root, counts)
	var s: Dictionary = {
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"settled": _count_settled(tree.root),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
	}
	var keys: Array = counts.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(counts[a]) > int(counts[b]))
	var top: PackedStringArray = PackedStringArray()
	for i: int in range(mini(TOP_CLASSES, keys.size())):
		top.append("%s=%d" % [keys[i], counts[keys[i]]])
	print("[soak] %s t=%3ds settled=%d nodes=%d objects=%d orphans=%d top: %s" % [
		label, int(round(t)), s["settled"], s["nodes"], s["objects"], s["orphans"], ", ".join(top)])
	return s


func _count_settled(node: Node) -> int:
	if node.is_in_group(&"enemy") or node.is_in_group(&"enemies"):
		return 0
	var n: int = 1
	for c: Node in node.get_children():
		n += _count_settled(c)
	return n


func _count_classes(node: Node, counts: Dictionary) -> void:
	var cls: String = node.get_class()
	counts[cls] = int(counts.get(cls, 0)) + 1
	for c: Node in node.get_children():
		_count_classes(c, counts)


func _cleanup(tree: SceneTree, runner: Node3D) -> void:
	if _clear_hook.is_valid() and Events.arena_cleared.is_connected(_clear_hook):
		Events.arena_cleared.disconnect(_clear_hook)
	_clear_hook = Callable()
	runner.call("stop_run", false)
	if runner.get_parent() == tree.root:
		tree.root.remove_child(runner)
	runner.free()
