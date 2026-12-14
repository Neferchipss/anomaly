extends Node
## #2118: plays one stretch of the game so Godot's movie writer can record it for `scripts/audio/measure_loudness.sh`.
## `godot --path game --write-movie out.avi --fixed-fps 30 res://audio/dev/loudness_rig.tscn -- --seg=fight`
## Every user volume is at its default (0 dB), whatever this machine's settings file says.

const SECONDS := 30.0
const ARENA := "res://levels/level2/l2_a1_crusher_pit.tscn"
const BOSS_STAGE := "res://levels/boss/boss_stage.tscn"
const STRESS_ENEMIES: Array[String] = [
	"res://enemies/jackal_claw/jackal_claw.tscn", "res://enemies/brute/brute.tscn",
]

var _seg := "title"
var _t := 0.0
var _bot: BotRunner
var _done_once := false
var _node: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seg="):
			_seg = arg.substr(6)
	_start.call_deferred()


func _start() -> void:
	match _seg:
		"title":
			_add("res://ui/menu/main_menu.tscn")
		"opening":
			OpeningRun.replay(get_tree())
		"flyover":
			var level := _add("res://levels/level1/level_1.tscn")
			await get_tree().process_frame
			var flyover := Flyover.new()
			level.add_child(flyover)
			flyover.begin(level as Node3D)
		"quiet":
			_add("res://levels/level2/level_2.tscn")
		"fight", "rage", "death":
			_bot = _new_bot(BotRunner.new())
			_bot.scene_path = ARENA
		"stress":
			_node = _add("res://levels/test/arena_demo.tscn")
			await get_tree().create_timer(0.5).timeout
			_spawn_stress()
		"boss1", "boss3":
			var boss: BotRunner = preload("res://tools/bot/boss_bot.gd").new()
			boss.hall_scene = BOSS_STAGE
			_bot = _new_bot(boss)
		"clear":
			_add("res://levels/level1/level_1.tscn")
		"closing":
			var stage := _add(BOSS_STAGE)
			await get_tree().create_timer(1.0).timeout
			get_tree().paused = true
			stage.call(&"play_closing", "")
		"credits":
			var credits := _add("res://ui/menu/credits_screen.tscn") as CreditsScreen
			credits.open()
			_node = credits


func _new_bot(bot: BotRunner) -> BotRunner:
	bot.auto_start = true
	bot.quit_on_finish = false
	bot.max_duration_s = SECONDS + 10.0
	bot.rng_seed = 2118
	# the death screen must still pause the world under this always-running rig
	bot.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(bot)
	return bot


func _add(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	add_child(node)
	return node


func _player() -> Node3D:
	if _bot != null:
		return _bot.get_player()
	return find_child("Player", true, false) as Node3D


func _spawn_stress() -> void:
	var player := _player()
	if player == null:
		push_error("[loudness_rig] no player")
		return
	for i: int in 8:
		var enemy := (load(STRESS_ENEMIES[i % 2]) as PackedScene).instantiate() as Node3D
		_node.add_child(enemy)
		var angle := deg_to_rad(-70.0 + 20.0 * i)
		enemy.global_position = player.global_position + (-player.global_basis.z).rotated(Vector3.UP, angle) * 9.0


func _process(delta: float) -> void:
	_t += delta
	for bus: StringName in [&"Master", &"Music", &"SFX", &"UI"]:
		var i := AudioServer.get_bus_index(bus)
		if i != -1:
			AudioServer.set_bus_volume_db(i, 0.0)
	match _seg:
		"rage":
			var rage: Node = _player().get_node_or_null(^"Rage") if _player() != null else null
			if rage != null and _t > 2.0 and not rage.is_active:
				rage.meter = Tune.data.rage_max
				rage.try_activate()
		"stress":
			var player := _player()
			if player != null and _t > 1.0:
				player.get_node(^"Health").set(&"current", 100.0)
				Input.action_press(&"mode_volley")
				if int(_t * 4.0) % 2 == 0:
					Input.action_press(&"fire")
				else:
					Input.action_release(&"fire")
		"boss3":
			if _t > 3.0 and not _done_once and _bot.get_player() != null:
				_done_once = true
				_bot.call(&"_restore_stage_phase", 3)
		"death":
			var health: Node = _player().get_node_or_null(^"Health") if _player() != null else null
			if health != null and _t > 6.0 and not _done_once:
				_done_once = true
				health.call(&"apply_damage", 100000.0, self)
		"clear":
			var screen := find_child("LevelClearScreen", true, false) as LevelClearScreen
			if screen != null and _t > 1.0 and not _done_once:
				_done_once = true
				screen.open(&"level_1", 312.0)
		"credits":
			(_node as CreditsScreen).scroll_by(1.0)
	if _t >= SECONDS:
		get_tree().quit()
