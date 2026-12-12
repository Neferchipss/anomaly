extends RefCounted

const BOT_RUNNER_SCENE := preload("res://tools/bot/bot_runner.tscn")
const BOT_TELEMETRY_SCRIPT := preload("res://tools/bot/bot_telemetry.gd")
const TEST_ARENA_SCENE := "res://levels/test/arena_demo.tscn"

const REQUIRED_FIELDS: Array[String] = [
	"schema_version",
	"run_id",
	"timestamp_utc",
	"scene",
	"arena_id",
	"config",
	"completed",
	"arena_cleared",
	"duration_s",
	"arena_duration_s",
	"waves_started",
	"waves_cleared",
	"wave_clear_times_s",
	"wave_clear_times_list_s",
	"damage_dealt",
	"damage_taken",
	"shots_fired",
	"shots_fired_per_mode",
	"pellets_fired",
	"hits_landed",
	"damage_hits_landed",
	"weakpoint_hits",
	"accuracy",
	"weakpoint_hit_rate",
	"enemies_killed",
	"weakpoint_kills",
	"kills_per_mode",
	"deaths",
	"ammo_used_per_mode",
	"reloads",
	"mode_switches",
	"rage_gained",
	"rage_peak",
	"rage_activations",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_ten_second_bot_run_on_test_arena_produces_complete_telemetry() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var runner: Node3D = BOT_RUNNER_SCENE.instantiate() as Node3D
	runner.call("configure", {
		"scene_path": TEST_ARENA_SCENE,
		"max_duration_s": 10.0,
		"aim_accuracy": 0.70,
		"weakpoint_chance": 0.35,
		"reaction_time_s": 0.20,
		"rng_seed": 17601,
		"run_id": "test_10s_arena_demo",
		"auto_start": false,
		"quit_on_finish": false,
	})
	tree.root.add_child(runner)
	runner.call("start_run")

	var max_ticks: int = int(15.0 * Engine.physics_ticks_per_second)
	var ticks: int = 0
	while not bool(runner.call("is_finished")) and ticks < max_ticks:
		await tree.physics_frame
		ticks += 1

	if not bool(runner.call("is_finished")):
		fail("10 s bot run did not finish within %d physics ticks" % max_ticks)
		_cleanup(tree, runner)
		return

	var out_path: String = String(runner.call("get_last_output_path"))
	if not out_path.begins_with("user://telemetry/") or not out_path.ends_with(".json"):
		fail("unexpected telemetry output path: %s" % out_path)
	if not FileAccess.file_exists(out_path):
		fail("telemetry JSON file was not written at %s" % out_path)
		_cleanup(tree, runner)
		return

	var raw_text: String = FileAccess.get_file_as_string(out_path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		fail("telemetry JSON did not parse as Dictionary: %s" % out_path)
		_cleanup(tree, runner)
		return

	var data: Dictionary = parsed as Dictionary
	for field: String in REQUIRED_FIELDS:
		if not data.has(field):
			fail("telemetry JSON missing required field '%s'" % field)

	if str(data.get("scene", "")) != TEST_ARENA_SCENE:
		fail("expected scene '%s', got '%s'" % [TEST_ARENA_SCENE, str(data.get("scene", ""))])
	if str(data.get("arena_id", "")) != "arena_demo":
		fail("expected arena_id 'arena_demo', got '%s'" % str(data.get("arena_id", "")))

	var duration_s: float = float(data.get("duration_s", 0.0))
	var cleared: bool = bool(data.get("arena_cleared", false))
	if not cleared and duration_s < 9.5:
		fail("expected 10 s run (or early clear), got duration=%.2fs cleared=%s" % [duration_s, str(cleared)])

	if int(data.get("waves_started", 0)) < 1:
		fail("bot did not trigger Wave 1 on arena_demo (waves_started=%d)" % int(data.get("waves_started", 0)))
	if int(data.get("shots_fired", 0)) <= 0:
		fail("bot fired 0 shots during 10 s arena run")
	if float(data.get("damage_dealt", 0.0)) <= 0.0:
		fail("bot dealt 0 damage during 10 s arena run")

	var acc: float = float(data.get("accuracy", -1.0))
	if acc <= 0.0 or acc > 1.0:
		fail("expected accuracy in (0, 1], got %.4f" % acc)

	var wp_rate: float = float(data.get("weakpoint_hit_rate", -1.0))
	if wp_rate < 0.0 or wp_rate > 1.0:
		fail("expected weakpoint_hit_rate in [0, 1], got %.4f" % wp_rate)

	var ammo_dict: Variant = data.get("ammo_used_per_mode", null)
	if not (ammo_dict is Dictionary):
		fail("ammo_used_per_mode is not a Dictionary")
	else:
		var ammo_map: Dictionary = ammo_dict as Dictionary
		var ammo_sum: int = 0
		for mode_key: String in ["pistol", "rifle", "volley"]:
			if not ammo_map.has(mode_key):
				fail("ammo_used_per_mode missing mode '%s'" % mode_key)
			else:
				ammo_sum += int(ammo_map[mode_key])
		if ammo_sum != int(data.get("shots_fired", -1)):
			fail("ammo_used_per_mode sum (%d) != shots_fired (%d)" % [ammo_sum, int(data.get("shots_fired", -1))])

	var cover_points: Array = runner.call("get_cover_points") as Array
	if cover_points.size() < 4:
		fail("expected >= 4 cover points discovered in arena_demo, got %d" % cover_points.size())
	if int(data.get("reloads", 0)) > 10:
		fail("reloads count unexpectedly high (%d) for a 10 s run" % int(data.get("reloads", 0)))

	_cleanup(tree, runner)


func test_telemetry_records_waves_damage_weakpoints_deaths_ammo_and_rage_from_events() -> void:
	var telemetry: RefCounted = BOT_TELEMETRY_SCRIPT.new()
	telemetry.set("run_id", "test_events_telemetry")
	telemetry.set("scene_path", TEST_ARENA_SCENE)
	telemetry.set("config", {"aim_accuracy": 0.6, "weakpoint_chance": 0.35, "reaction_time_s": 0.25})
	telemetry.call("connect_events")

	var dummy_enemy := Node.new()

	telemetry.call("set_elapsed", 1.0)
	Events.arena_started.emit(&"unit_arena")
	Events.wave_started.emit(&"unit_arena", 1)

	# 2 pistol shots: 1 body hit (30), 1 weakpoint hit (75)
	Events.weapon_mode_changed.emit(&"pistol")
	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
	Events.hit_landed.emit(dummy_enemy, Vector3.ZERO, Vector3.UP, 30.0, false, false)
	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
	Events.hit_landed.emit(dummy_enemy, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	Events.enemy_killed.emit(dummy_enemy, true)

	# Switch to rifle: 2 shots (1 hit = 12, 1 wall miss = 0.0)
	Events.weapon_mode_changed.emit(&"rifle")
	Events.weapon_fired.emit(&"rifle", Vector3.ZERO, Vector3.FORWARD)
	Events.hit_landed.emit(dummy_enemy, Vector3.ZERO, Vector3.UP, 12.0, false, false)
	Events.weapon_fired.emit(&"rifle", Vector3.ZERO, Vector3.FORWARD)
	Events.hit_landed.emit(dummy_enemy, Vector3.ZERO, Vector3.UP, 0.0, false, false)

	# Wave 2 starts at t = 4.5 (Wave 1 duration = 3.5 s)
	telemetry.call("set_elapsed", 4.5)
	Events.wave_started.emit(&"unit_arena", 2)

	# Switch to volley: 1 shot (8 pellets, 2 pellets hit for 14 each)
	Events.weapon_mode_changed.emit(&"volley")
	Events.weapon_fired.emit(&"volley", Vector3.ZERO, Vector3.FORWARD)
	Events.hit_landed.emit(dummy_enemy, Vector3.ZERO, Vector3.UP, 14.0, false, false)
	Events.hit_landed.emit(dummy_enemy, Vector3.ZERO, Vector3.UP, 14.0, false, false)
	Events.enemy_killed.emit(dummy_enemy, false)

	# Player damage, death, and Rage gain + drain + gain + activation
	Events.player_damaged.emit(25.0, 75.0, dummy_enemy)
	Events.player_damaged.emit(20.0, 55.0, dummy_enemy)
	Events.player_died.emit()

	Events.rage_changed.emit(15.0)
	Events.rage_changed.emit(35.0)
	Events.rage_changed.emit(20.0) # drain must not add to rage_gained
	Events.rage_changed.emit(50.0) # +30 -> total gained = 15 + 20 + 30 = 65
	Events.rage_activated.emit()

	# Arena cleared at t = 8.5 (Wave 2 duration = 4.0 s, arena duration = 7.5 s)
	telemetry.call("set_elapsed", 8.5)
	Events.arena_cleared.emit(&"unit_arena")

	var write_res: Dictionary = telemetry.call("write_json", "user://telemetry/test_events_telemetry.json", true)
	telemetry.call("disconnect_events")
	dummy_enemy.free()

	if not bool(write_res.get("ok", false)):
		fail("write_json failed for synthetic telemetry test")
		return

	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://telemetry/test_events_telemetry.json"))
	if typeof(parsed) != TYPE_DICTIONARY:
		fail("synthetic telemetry JSON failed to parse")
		return
	var d: Dictionary = parsed as Dictionary

	var wave_times: Dictionary = d.get("wave_clear_times_s", {}) as Dictionary
	if not is_equal_approx(float(wave_times.get("1", -1.0)), 3.5):
		fail("expected wave 1 clear 3.5s, got %s" % str(wave_times.get("1", null)))
	if not is_equal_approx(float(wave_times.get("2", -1.0)), 4.0):
		fail("expected wave 2 clear 4.0s, got %s" % str(wave_times.get("2", null)))
	if not is_equal_approx(float(d.get("arena_duration_s", -1.0)), 7.5):
		fail("expected arena_duration_s 7.5, got %s" % str(d.get("arena_duration_s", null)))
	if not is_equal_approx(float(d.get("damage_dealt", -1.0)), 145.0):
		fail("expected damage_dealt 145.0, got %s" % str(d.get("damage_dealt", null)))
	if not is_equal_approx(float(d.get("damage_taken", -1.0)), 45.0):
		fail("expected damage_taken 45.0, got %s" % str(d.get("damage_taken", null)))
	if int(d.get("deaths", -1)) != 1:
		fail("expected deaths=1, got %d" % int(d.get("deaths", -1)))

	var expected_pellets: int = 2 + 2 + Tune.data.volley_pellets
	var expected_acc: float = 5.0 / float(expected_pellets)
	if absf(float(d.get("accuracy", -1.0)) - expected_acc) > 0.001:
		fail("expected accuracy %.4f, got %.4f" % [expected_acc, float(d.get("accuracy", -1.0))])
	if absf(float(d.get("weakpoint_hit_rate", -1.0)) - 0.2) > 0.001:
		fail("expected weakpoint_hit_rate 0.2, got %.4f" % float(d.get("weakpoint_hit_rate", -1.0)))

	var ammo: Dictionary = d.get("ammo_used_per_mode", {}) as Dictionary
	if int(ammo.get("pistol", -1)) != 2 or int(ammo.get("rifle", -1)) != 2 or int(ammo.get("volley", -1)) != 1:
		fail("unexpected ammo_used_per_mode: %s" % [ammo])

	if not is_equal_approx(float(d.get("rage_gained", -1.0)), 65.0):
		fail("expected rage_gained 65.0, got %s" % str(d.get("rage_gained", null)))
	if not is_equal_approx(float(d.get("rage_peak", -1.0)), 50.0):
		fail("expected rage_peak 50.0, got %s" % str(d.get("rage_peak", null)))
	if int(d.get("rage_activations", -1)) != 1:
		fail("expected rage_activations 1, got %d" % int(d.get("rage_activations", -1)))
	if int(d.get("mode_switches", -1)) != 2:
		fail("expected mode_switches 2, got %d" % int(d.get("mode_switches", -1)))


func test_telemetry_reports_balance_fields_and_fixes_rage_ammo_and_blast_kills() -> void:
	var telemetry: RefCounted = BOT_TELEMETRY_SCRIPT.new()
	telemetry.call("connect_events")
	var enemy := Node.new()

	telemetry.call("set_elapsed", 1.0)
	Events.arena_started.emit(&"bal_arena")
	Events.wave_started.emit(&"bal_arena", 1)
	Events.weapon_mode_changed.emit(&"pistol")
	Events.ammo_changed.emit(&"pistol", 10, 40)
	Events.ammo_changed.emit(&"rifle", 30, 90)
	Events.ammo_changed.emit(&"volley", 4, 12)
	Events.player_damaged.emit(30.0, 70.0, enemy)
	Events.satchels_changed.emit(3)
	Events.satchels_changed.emit(2)
	Events.satchels_changed.emit(1)
	Events.satchels_changed.emit(2) # pickup, not a throw
	Events.parry_succeeded.emit(enemy)
	Events.pickup_collected.emit(&"ammo", 10.0)

	# Normal shot costs ammo; gun kill credits the held mode
	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
	Events.enemy_killed.emit(enemy, false)

	# All modes run dry from t = 2 to t = 5
	telemetry.call("set_elapsed", 2.0)
	Events.ammo_changed.emit(&"pistol", 0, 0)
	Events.ammo_changed.emit(&"rifle", 0, 0)
	Events.ammo_changed.emit(&"volley", 0, 0)
	telemetry.call("set_elapsed", 5.0)
	Events.ammo_changed.emit(&"pistol", 5, 0)

	# Wave 2: Rage on, two Rage shots cost no ammo, Burst kill is "other"
	Events.wave_started.emit(&"bal_arena", 2)
	Events.player_damaged.emit(40.0, 30.0, enemy)
	Events.rage_activated.emit()
	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
	Events.rage_burst.emit(Vector3.ZERO, 5.0)
	Events.enemy_killed.emit(enemy, false)
	Events.rage_ended.emit()
	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)

	var d: Dictionary = telemetry.call("to_dictionary", true)
	telemetry.call("disconnect_events")
	enemy.free()

	var ratios: Dictionary = d.get("min_ammo_ratio_per_mode", {}) as Dictionary
	if not is_equal_approx(float(ratios.get("pistol", -1.0)), 0.0) or not is_equal_approx(float(ratios.get("rifle", -1.0)), 0.0):
		fail("min_ammo_ratio_per_mode should be 0 for pistol and rifle: %s" % [ratios])
	if not is_equal_approx(float(d.get("all_modes_empty_s", -1.0)), 3.0):
		fail("expected all_modes_empty_s 3.0, got %s" % str(d.get("all_modes_empty_s", null)))
	if int(d.get("satchels_thrown", -1)) != 2:
		fail("expected satchels_thrown 2, got %s" % str(d.get("satchels_thrown", null)))
	if int(d.get("parries", -1)) != 1:
		fail("expected parries 1, got %s" % str(d.get("parries", null)))
	var waves: Array = d.get("rage_activation_waves", []) as Array
	if waves.size() != 1 or int(waves[0]) != 2:
		fail("expected rage_activation_waves [2], got %s" % [waves])
	var per_wave: Dictionary = d.get("damage_taken_per_wave", {}) as Dictionary
	if not is_equal_approx(float(per_wave.get("1", -1.0)), 30.0) or not is_equal_approx(float(per_wave.get("2", -1.0)), 40.0):
		fail("expected damage_taken_per_wave {1:30, 2:40}, got %s" % [per_wave])
	var ammo: Dictionary = d.get("ammo_used_per_mode", {}) as Dictionary
	if int(ammo.get("pistol", -1)) != 2:
		fail("Rage shots must not count as ammo used (expected pistol 2), got %s" % [ammo])
	var kills: Dictionary = d.get("kills_per_mode", {}) as Dictionary
	if int(kills.get("pistol", -1)) != 1 or int(kills.get("other", -1)) != 1:
		fail("expected kills pistol 1 / other 1, got %s" % [kills])


func _cleanup(tree: SceneTree, runner: Node3D) -> void:
	runner.call("stop_run", false)
	if runner.get_parent() == tree.root:
		tree.root.remove_child(runner)
	runner.free()
