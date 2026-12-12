extends RefCounted
## Headless tests for the `Telemetry` autoload: JSON lines per Events signal, Rage merging, on/off rules.

const TelemetryScript := preload("res://autoload/telemetry.gd")
const TEST_PATH := "user://telemetry_test.jsonl"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _real() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"Telemetry")


func _lines() -> Array:
	var out: Array = []
	var f := FileAccess.open(TEST_PATH, FileAccess.READ)
	if f == null:
		return out
	while not f.eof_reached():
		var l := f.get_line()
		if l != "":
			out.append(l)
	return out


func _begin() -> Node:
	DirAccess.remove_absolute(TEST_PATH)
	var t := _real()
	if t == null:
		fail("Telemetry autoload missing")
		return null
	t.start(TEST_PATH)
	return t


func test_each_event_writes_a_json_line() -> void:
	var t := _begin()
	if t == null:
		return
	var n := Node.new()
	Events.weapon_mode_changed.emit(&"rifle")
	Events.arena_started.emit(&"l1_a1_test")
	Events.wave_started.emit(&"l1_a1_test", 2)
	Events.hit_landed.emit(n, Vector3.ZERO, Vector3.UP, 12.5, true, false)
	Events.enemy_killed.emit(n, true)
	Events.player_damaged.emit(10.0, 90.0, n)
	Events.rage_changed.emit(10.0)
	Events.rage_activated.emit()
	Events.ammo_changed.emit(&"pistol", 0, 0)
	Events.satchels_changed.emit(2)
	Events.satchels_changed.emit(1)
	Events.player_died.emit()
	Events.arena_cleared.emit(&"l1_a1_test")
	Events.level_completed.emit(&"level_1", 42.0)
	t.stop()
	n.free()
	var seen: Dictionary = {}
	for l: String in _lines():
		var d: Variant = JSON.parse_string(l)
		if not d is Dictionary:
			fail("line is not JSON: " + l)
			continue
		for k: String in ["t", "ev", "level", "arena"]:
			if not d.has(k):
				fail("line missing %s: %s" % [k, l])
		seen[d.get("ev")] = d
	for ev: String in ["hit", "kill", "damage_taken", "rage_gain", "rage_activated", "ammo", "satchel_used", "death", "arena_start", "arena_clear", "wave_start", "level_complete"]:
		if not seen.has(ev):
			fail("no line for " + ev)
	if seen.has("hit") and (seen["hit"].get("damage") != 12.5 or seen["hit"].get("weakpoint") != true or seen["hit"].get("mode") != "rifle"):
		fail("hit fields wrong: %s" % [seen["hit"]])
	if seen.has("kill") and seen["kill"].get("by_weakpoint") != true:
		fail("kill by_weakpoint wrong")
	if seen.has("damage_taken") and seen["damage_taken"].get("amount") != 10.0:
		fail("damage_taken amount wrong")
	if seen.has("wave_start") and (seen["wave_start"].get("wave") != 2 or seen["wave_start"].get("id") != "l1_a1_test"):
		fail("wave_start fields wrong")
	if seen.has("satchel_used") and seen["satchel_used"].get("left") != 1:
		fail("satchel_used wrong")


func test_rage_gains_merge_into_one_line() -> void:
	var t := _begin()
	if t == null:
		return
	Events.rage_changed.emit(5.0)
	Events.rage_changed.emit(8.0)
	Events.rage_changed.emit(6.0)
	Events.rage_changed.emit(11.0)
	t.stop()
	var gains: Array = []
	for l: String in _lines():
		var d: Dictionary = JSON.parse_string(l)
		if d.get("ev") == "rage_gain":
			gains.append(d)
	if gains.size() != 1:
		fail("expected 1 merged rage_gain line, got %d" % gains.size())
	elif absf(float(gains[0].get("amount", 0.0)) - 13.0) > 0.01:
		fail("merged rage amount should be 5+3+5=13, got %s" % [gains[0].get("amount")])


func test_forced_off_writes_nothing() -> void:
	var t := _begin()
	if t == null:
		return
	t.stop()
	DirAccess.remove_absolute(TEST_PATH)
	Events.player_died.emit()
	t.flush()
	if FileAccess.file_exists(TEST_PATH):
		fail("file written while telemetry is off")


func test_on_off_rules() -> void:
	var s := TelemetryScript
	if s.should_enable(false, false, false):
		fail("release build without flag must be off")
	if s.should_enable(true, true, false):
		fail("headless without flag must be off")
	if not s.should_enable(false, true, true) or not s.should_enable(false, false, true):
		fail("--telemetry must turn it on")
	if not s.should_enable(true, false, false):
		fail("debug build must be on")
	var t := _real()
	if t != null and DisplayServer.get_name() == "headless" and not ("--telemetry" in OS.get_cmdline_args()) and t.enabled:
		fail("default in a headless run must be off")


func test_arena_is_empty_after_the_arena_is_cleared() -> void:
	var t := _begin()
	if t == null:
		return
	Events.arena_started.emit(&"l1_a1_test")
	Events.arena_cleared.emit(&"l1_a1_test")
	Events.player_died.emit()
	t.stop()
	for l: String in _lines():
		var d: Dictionary = JSON.parse_string(l)
		if d.get("ev") == "death" and d.get("arena") != "":
			fail("arena should be empty between arenas, got %s" % [d.get("arena")])
		if d.get("ev") == "arena_clear" and d.get("arena") != "l1_a1_test":
			fail("arena_clear line should still carry its arena")
