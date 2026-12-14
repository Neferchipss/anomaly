extends BotRunner
## Plays one shot of the reveal reel in the real arena, for Godot's Movie Maker (task #2077).
## Built on the balance bot: it keeps the bot's aim points and line of sight, and replaces its brain with
## the shot's authored beats and a human-like mouse hand (`reveal_aim.gd`).
##   godot --path game --write-movie <abs>.avi --fixed-fps 60 res://tools/reveal/reveal_director.tscn -- \
##       --shot=<name> [--list=<res path>] [--meta=<abs>.json] [--no-hud] [--no-music] [--probe=<scene>]
## `film.mjs` next to this file runs it for every shot. Guide: `kb/guides/reveal-reel.md`.

const ShotList := preload("res://tools/reveal/shot_list.gd")
const Aim := preload("res://tools/reveal/reveal_aim.gd")
const CameraPath := preload("res://tools/reveal/reveal_path.gd")

const TICK := 1.0 / 60.0
## Ticks the level gets to settle (colliders, spawns landing) before the shot clock starts.
const WARMUP_TICKS := 45
const TAIL_S := 0.2
const GRAPPLE_LEAD_S := 0.4
const PARRY_PRESS_AT_S := 0.06
## HUD parts that are teaching text or notices, not part of the game's picture.
const HUD_NOTICES: Array[String] = [
	"first_use_hints", "lesson_prompt", "tool_get_card", "ledger_toast", "saved_mark", "speedrun_timer", "enemy_counter",
]
## Screens that pause the game or cover it (a fresh profile opens the enemy intro cards): taken out.
const BLOCKERS: Array[String] = [
	"enemy_intro", "item_obtained_screen", "pause_menu", "death_screen", "skill_terminal",
]
## A shot that has not ended after this many frames is stuck: stop instead of filming forever.
const MAX_FRAMES := 60 * 60

var _shot: Dictionary = {}
var _meta_path: String = ""
var _hud_on: bool = true
var _no_music: bool = false
var _probe_scene: String = ""
var _hud: CanvasLayer = null
var _aim := Aim.new()
var _flycam: Camera3D = null
var _spawned: Dictionary = {} # shot enemy id -> Node3D
var _to_spawn: Array = []
var _beats: Array = []
var _tick: int = 0
var _clock_from: int = -1
var _key_target: StringName = &""
var _fire_down: bool = false
var _tap_left: float = 0.0
var _health_floor: float = 30.0
var _wanted := Vector2.ZERO
var _trace: bool = false


func _ready() -> void:
	process_physics_priority = -10
	process_priority = 1000 # after the HUD: what it shows this frame is hidden before the frame is drawn
	var list_path: String = ShotList.DEFAULT_PATH
	var shot_name: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot_name = arg.substr(7)
		elif arg.begins_with("--list="):
			list_path = arg.substr(7)
		elif arg.begins_with("--meta="):
			_meta_path = arg.substr(7)
		elif arg.begins_with("--probe="):
			_probe_scene = arg.substr(8)
		elif arg == "--trace":
			_trace = true
		elif arg == "--no-hud":
			_hud_on = false
		elif arg == "--no-music":
			_no_music = true
	if _probe_scene != "":
		_print_probe()
		return
	_shot = ShotList.find(ShotList.load_shots(list_path), shot_name)
	if _shot.is_empty():
		push_error("[reveal] no shot '%s' in %s" % [shot_name, list_path])
		get_tree().quit(2)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_drop_blocker)
	seed(int(_shot["seed"]))
	_rng.seed = int(_shot["seed"])
	_hud_on = _hud_on and bool(_shot.get("hud", true))
	for key: String in _shot.get("tune", {}) as Dictionary:
		Tune.data.set(key, (_shot["tune"] as Dictionary)[key])
	_build()


func _build() -> void:
	_world_root = (load(str(_shot["scene"])) as PackedScene).instantiate()
	# the shot spawns its own enemies: the arena must not lock in and send its waves
	for node: Node in _world_root.find_children("*", "Node3D", true, false):
		if node is Arena:
			(node as Arena).trigger_volume_path = NodePath("")
			(node as Arena).waves.clear()
			for child: Node in node.get_children():
				if child is Area3D:
					(child as Area3D).monitoring = false
	add_child(_world_root)
	_discover_scene_nodes_quietly()
	if _player == null:
		push_error("[reveal] no player in %s" % _shot["scene"])
		get_tree().quit(2)
		return
	_hud = _world_root.find_child("HUD", true, false) as CanvasLayer
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_apply_start_state()
	_to_spawn = (_shot.get("enemies", []) as Array).duplicate()
	_beats = []
	for beat: Variant in _shot["player"] as Array:
		_beats.append((beat as Dictionary).duplicate())
	Events.arena_started.emit(StringName(str(_shot["arena"])))


func _drop_blocker(node: Node) -> void:
	var script: Script = node.get_script() as Script
	if script != null and BLOCKERS.has(script.resource_path.get_file().get_basename()):
		node.process_mode = Node.PROCESS_MODE_DISABLED
		node.queue_free()


func _process(_delta: float) -> void:
	if _shot.is_empty():
		return
	_hide_clutter()
	if get_tree().paused:
		push_warning("[reveal] something paused the game at tick %d: unpaused" % _tick)
		get_tree().paused = false
	if Engine.get_process_frames() > MAX_FRAMES:
		push_error("[reveal] shot '%s' did not end by itself" % _shot["name"])
		get_tree().quit(3)


## `_discover_scene_nodes` without the telemetry line it writes.
func _discover_scene_nodes_quietly() -> void:
	_telemetry = BotTelemetryScript.new()
	_discover_scene_nodes()


func _apply_start_state() -> void:
	var start: Dictionary = _shot.get("start", {}) as Dictionary
	if start.has("pos"):
		_player.global_position = CameraPath.vec(start["pos"])
		_player.velocity = Vector3.ZERO
	var angles := Vector2(-rad_to_deg(_player.rotation.y), 0.0)
	if start.has("look"):
		angles = Aim.angles_to(_player.global_position + Vector3(0.0, Tune.data.player_eye_height_m, 0.0),
				CameraPath.vec(start["look"]))
	_player.rotation.y = -deg_to_rad(angles.x)
	_camera.rotation.x = deg_to_rad(angles.y)
	_aim.setup(int(_shot["seed"]), angles)
	_wanted = angles
	_health_floor = float(start.get("health_floor", 30.0))
	var tools: Node = _player.get_node_or_null(^"ToolUnlocks")
	if tools != null:
		(tools as ToolUnlocks).start_with(ToolUnlocks.ALL.duplicate())
	var owned: Dictionary = {}
	for id: Variant in start.get("skills", []) as Array:
		owned[StringName(str(id))] = true
	Skills.set(&"_owned", owned)


## Health, Rage and weapon mode go in after the player's own `_ready` work is done.
func _apply_late_state() -> void:
	var start: Dictionary = _shot.get("start", {}) as Dictionary
	var health: Node = _player.get_node(^"Health")
	health.set(&"health", float(start.get("health", health.call(&"max_health"))))
	Events.player_health_changed.emit(float(health.get(&"health")), float(health.call(&"max_health")))
	var rage: Node = _player.get_node_or_null(^"Rage")
	if rage != null:
		rage.call(&"set_unlocked", true)
		rage.call(&"restore", float(start.get("rage", 0.0)))
	if start.has("satchels"):
		_player.call(&"add_satchels", int(start["satchels"]))
	if start.has("mode") and _gun != null:
		_gun.call(&"switch_mode", StringName(str(start["mode"])))
	if _shot.has("camera") and str((_shot["camera"] as Dictionary).get("type", "")) == "path":
		_flycam = Camera3D.new()
		_flycam.fov = float((_shot["camera"] as Dictionary).get("fov", 75.0))
		add_child(_flycam)
		_flycam.current = true


func _physics_process(_delta: float) -> void:
	if _world_root == null or _shot.is_empty():
		return
	_tick += 1
	_keep_alive()
	_hide_clutter()
	if _tick == 2:
		_apply_late_state()
	if _tick >= 2:
		_spawn_due()
	if _tick < WARMUP_TICKS:
		return
	if _clock_from < 0:
		_clock_from = _tick
		_write_meta()
	var t: float = (_tick - _clock_from) * TICK
	if t >= float(_shot["start_s"]) + float(_shot["length_s"]) + TAIL_S:
		_release_all_actions()
		get_tree().quit(0)
		return
	_run_beats(t)
	if _trace:
		_print_trace(t)
	if _flycam != null:
		var at: Dictionary = CameraPath.sample((_shot["camera"] as Dictionary)["keys"] as Array, t)
		_flycam.global_position = at["pos"]
		_flycam.look_at(at["look"])


## `--trace` (works headless): where the player and enemies are and what happens, to author shots without filming.
func _print_trace(t: float) -> void:
	if _clock_from == _tick:
		Events.enemy_killed.connect(func(e: Node, weak: bool) -> void:
			print("[trace] t=%.2f KILL %s weak=%s" % [(_tick - _clock_from) * TICK, e.name, weak]))
		Events.parry_succeeded.connect(func(_a: Node) -> void: print("[trace] t=%.2f PARRY" % ((_tick - _clock_from) * TICK)))
		Events.parry_perfect.connect(func(_a: Node) -> void: print("[trace] t=%.2f PERFECT" % ((_tick - _clock_from) * TICK)))
	if (_tick - _clock_from) % 15 != 0:
		return
	var foes: Array[String] = []
	for id: String in _spawned:
		var enemy: Node3D = _alive(id)
		if enemy != null:
			var hurt: Node = enemy.get_node_or_null(^"Damageable")
			foes.append("%s:%.0f%s%s" % [id, 0.0 if hurt == null else float(hurt.get(&"health")),
					str(enemy.global_position.snapped(Vector3.ONE * 0.1)),
					"" if _has_line_of_sight(_camera.global_position, _get_target_aim_point(enemy, false), enemy) else "(hidden)"])
	print("[trace] t=%.2f pos=%s pitch=%.0f aim=%s hp=%.0f %s" % [t, str(_player.global_position.snapped(Vector3.ONE * 0.1)),
			_aim.angles.y, _key_target, float(_player.get_node(^"Health").get(&"health")), " ".join(foes)])


## The movie is written from the first frame: the trim needs to know where the shot clock started.
func _write_meta() -> void:
	if _meta_path == "":
		return
	var file := FileAccess.open(_meta_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"clock_frame": Engine.get_process_frames(), "fps": 60}))


func _keep_alive() -> void:
	if _no_music: # every tick: the game sets its own bus volumes while a level loads
		AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true)
	if _tick < 3 or _player == null:
		return
	var health: Node = _player.get_node(^"Health")
	if float(health.get(&"health")) < _health_floor:
		health.set(&"health", _health_floor)
		Events.player_health_changed.emit(_health_floor, float(health.call(&"max_health")))


func _hide_clutter() -> void:
	if _hud == null:
		return
	_hud.visible = _hud_on
	for node: Node in _hud.find_children("*", "CanvasItem", true, false):
		var script: Script = node.get_script() as Script
		if script != null and HUD_NOTICES.has(script.resource_path.get_file().get_basename()):
			(node as CanvasItem).visible = false


# ---------------------------------------------------------------- enemies

func _spawn_due() -> void:
	var now: float = 0.0 if _clock_from < 0 else (_tick - _clock_from) * TICK
	for entry: Variant in _to_spawn.duplicate():
		var spec: Dictionary = entry as Dictionary
		var at: float = float(spec.get("at", 0.0))
		if at > now or (at > 0.0 and _clock_from < 0):
			continue
		_to_spawn.erase(entry)
		var enemy := (load(ShotList.enemy_path(str(spec["type"]))) as PackedScene).instantiate() as Node3D
		var parent: Node = _enemies_container if _enemies_container != null else _world_root
		parent.add_child(enemy)
		var pos: Vector3 = CameraPath.vec(spec["pos"])
		if not bool(spec.get("flying", false)):
			pos = _floor_at(pos)
		enemy.global_position = pos
		var to: Vector3 = _player.global_position - pos
		enemy.rotation.y = atan2(-to.x, -to.z)
		if enemy.has_method(&"set_target"):
			enemy.call(&"set_target", _player)
		if spec.has("ai"):
			enemy.set(&"ai_enabled", bool(spec["ai"]))
		var damageable: Node = enemy.get_node_or_null(^"Damageable")
		if spec.has("health") and damageable != null:
			damageable.set(&"health", float(spec["health"]))
		_spawned[str(spec.get("id", ""))] = enemy


func _floor_at(pos: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 2.0, 0.0), pos - Vector3(0.0, 30.0, 0.0))
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return pos if hit.is_empty() else (hit["position"] as Vector3) + Vector3(0.0, 0.05, 0.0)


func _alive(id: String) -> Node3D:
	var node: Variant = _spawned.get(id)
	if node == null or not is_instance_valid(node):
		return null
	var enemy := node as Node3D
	if enemy is BossArm:
		return null if (enemy as BossArm).is_destroyed() else enemy
	if enemy.has_method(&"is_dead") and bool(enemy.call(&"is_dead")):
		return null
	if bool(enemy.get(&"is_dead")):
		return null
	return enemy


## The first living enemy of `who`, or (without `who`) the nearest one in sight.
func _pick_enemy(beat: Dictionary) -> Node3D:
	for id: Variant in beat.get("who", []) as Array:
		var wanted: Node3D = _alive(str(id))
		if wanted != null:
			return wanted
	if beat.has("who"):
		return null
	var eye: Vector3 = _camera.global_position
	var best: Node3D = null
	var best_d: float = INF
	for id: String in _spawned:
		var enemy: Node3D = _alive(id)
		if enemy == null:
			continue
		var d: float = eye.distance_to(enemy.global_position)
		if d < best_d and _has_line_of_sight(eye, _get_target_aim_point(enemy, false), enemy):
			best = enemy
			best_d = d
	return best


# ---------------------------------------------------------------- beats

func _run_beats(t: float) -> void:
	for action: StringName in [&"grapple", &"jump", &"rage", &"parry", &"satchel", &"dash",
			&"mode_pistol", &"mode_rifle", &"mode_volley"]:
		Input.action_release(action)
	var move := Vector2.ZERO # x: strafe right, y: forward
	var move_world := Vector3.ZERO
	var aim_beat: Dictionary = {}
	var aim_from: float = -INF
	var fire_beat: Dictionary = {}
	for beat: Dictionary in _beats:
		var kind: String = beat["do"]
		var at: float = float(beat.get("t", 0.0))
		var lead: float = GRAPPLE_LEAD_S if kind == "grapple" else 0.0
		if t < at - lead or bool(beat.get("done", false)):
			continue
		var live: bool = t < at + float(beat.get("for", 0.0))
		match kind:
			"move":
				if live and beat.has("to"):
					var to: Vector3 = CameraPath.vec(beat["to"]) - _player.global_position
					to.y = 0.0
					if to.length() > 0.6:
						move_world = to.normalized()
				elif live:
					move += Vector2(float((beat["dir"] as Array)[0]), float((beat["dir"] as Array)[1]))
			"strafe":
				if live:
					var period: float = float(beat.get("period", 1.8))
					move.x += float(beat.get("amp", 1.0)) * sin(TAU * (t - at) / period)
			"jump", "rage", "satchel", "dash":
				Input.action_press(StringName(kind))
				beat["done"] = true
			"mode":
				Input.action_press(StringName("mode_%s" % beat["mode"]))
				beat["done"] = true
			"aim", "engage", "parry":
				if live and at - lead >= aim_from:
					aim_beat = beat
					aim_from = at - lead
				if live and kind == "engage":
					fire_beat = beat
			"grapple":
				aim_beat = beat
				aim_from = INF
			"boss_begin":
				_begin_boss()
				if beat.has("joint_health"):
					for arm: BossArm in _boss_stage().get_heart().arms:
						arm.get_node(^"Rig/Joint/JointDamageable").set(&"health", float(beat["joint_health"]))
				beat["done"] = true
			"boss_slam":
				_boss_slam(int(beat.get("arm", -1)))
				beat["done"] = true
			"stop":
				move = Vector2.ZERO
				move_world = Vector3.ZERO
	_steer_aim(aim_beat, t)
	_steer_feet(move, move_world)
	_fire(fire_beat, aim_beat)


func _steer_aim(beat: Dictionary, t: float) -> void:
	var eye: Vector3 = _camera.global_position
	var key: StringName = _key_target
	var point := Vector3.INF
	var kind: String = str(beat.get("do", ""))
	if kind == "grapple":
		var hook := _world_root.find_child(str(beat["hook"]), true, false) as Node3D
		point = hook.global_position
		key = StringName(str(beat["hook"]))
	elif beat.has("at"):
		point = CameraPath.vec(beat["at"])
		key = StringName("point%s" % str(beat["at"]))
	elif kind == "engage" or kind == "parry" or beat.has("who"):
		var enemy: Node3D = _pick_enemy(beat)
		if enemy != null:
			var weak: bool = str(beat.get("part", "body")) == "weak"
			point = _get_target_aim_point(enemy, weak)
			# `node`: a named hitbox (the Brute's feed drum), where "the weak point" would pick another
			var named := enemy.find_child(str(beat.get("node", "")), true, false) as Node3D if beat.has("node") else null
			if named != null:
				point = _shape_centre(named)
			# lead: where it will be when the shot leaves
			var velocity: Variant = enemy.get(&"velocity")
			if velocity is Vector3:
				point += (velocity as Vector3) * TICK * 2.0
			key = StringName("e%d" % enemy.get_instance_id())
			if kind == "parry":
				_try_parry(beat, enemy, t)
	if point != Vector3.INF:
		_wanted = Aim.angles_to(eye, point)
	else:
		# nothing to look at: watch where the body is going, never the floor or a wall behind
		var v: Vector3 = _player.velocity
		if _shot.has("gaze"):
			_wanted = Aim.angles_to(eye, CameraPath.vec(_shot["gaze"]))
			_wanted.y = clampf(_wanted.y, -12.0, 12.0) # walking past the gaze point must not turn the eyes to the sky
			key = &"gaze"
		elif Vector2(v.x, v.z).length() > 4.0:
			_wanted = Vector2(rad_to_deg(-atan2(-v.x, -v.z)), -4.0)
			key = &"travel"
	_key_target = key
	var turn: Vector2 = _aim.step(_wanted, key, TICK)
	_player.call(&"look", turn)
	if kind == "grapple" and t >= float(beat["t"]) and (_aim.error_deg() < 5.0 or t >= float(beat["t"]) + 0.3):
		Input.action_press(&"grapple")
		beat["done"] = true


## Swings so the strike lands inside the parry window: the claw's tell is about to end.
func _try_parry(beat: Dictionary, enemy: Node3D, t: float) -> void:
	var due: bool = enemy.has_method(&"is_cyan_tell_active") and bool(enemy.call(&"is_cyan_tell_active")) \
			and float(enemy.get(&"_state_timer")) <= PARRY_PRESS_AT_S
	if due or t >= float(beat["t"]) + float(beat.get("for", 0.0)) - TICK:
		Input.action_press(&"parry")
		beat["done"] = true


func _steer_feet(move: Vector2, world: Vector3) -> void:
	if world != Vector3.ZERO:
		var local: Vector3 = Basis(Vector3.UP, -_player.rotation.y) * world
		move += Vector2(local.x, -local.z)
	move = move.limit_length(1.0)
	_apply_axis_actions(&"move_right", &"move_left", move.x)
	_apply_axis_actions(&"move_forward", &"move_back", move.y)


## Clicks only with the crosshair on the target, as a player does.
func _fire(beat: Dictionary, aim_beat: Dictionary) -> void:
	_tap_left = maxf(0.0, _tap_left - TICK)
	var down: bool = false
	if not beat.is_empty() and beat == aim_beat and bool(beat.get("fire", true)) and _gun != null:
		var enemy: Node3D = _pick_enemy(beat)
		if enemy != null and not _aim.is_flicking():
			var d: float = _camera.global_position.distance_to(enemy.global_position)
			var on_target: float = maxf(rad_to_deg(atan2(float(beat.get("spread_m", 0.3)), d)), 0.8)
			down = _aim.error_deg() <= on_target
	var automatic: bool = _gun != null and _gun.call(&"current_mode") == &"rifle"
	if down and not automatic:
		down = _tap_left <= 0.0 and not _fire_down
		if down:
			_tap_left = float(beat.get("tap_s", 0.16))
	if down:
		Input.action_press(&"fire")
	else:
		Input.action_release(&"fire")
	_fire_down = down


# ---------------------------------------------------------------- boss

func _boss_stage() -> BossHeartStage:
	if _world_root is BossHeartStage:
		return _world_root as BossHeartStage
	var found: Array[Node] = _world_root.find_children("*", "Node3D", true, false)
	for node: Node in found:
		if node is BossHeartStage:
			return node as BossHeartStage
	return null


func _begin_boss() -> void:
	_boss_stage().begin_fight(_player)
	# the arms can be shot at like enemies: "who": ["arm0"], "node": "JointHurtbox"
	var arms: Array = _boss_stage().get_heart().arms
	for i: int in arms.size():
		_spawned["arm%d" % i] = arms[i]


## `arm` -1: the arm whose mount is nearest the player.
func _boss_slam(arm: int) -> void:
	var heart: BossController = _boss_stage().get_heart()
	var chosen: BossArm = null
	if arm >= 0:
		chosen = heart.arms[arm]
	else:
		for candidate: BossArm in heart.arms:
			if chosen == null or candidate.global_position.distance_to(_player.global_position) \
					< chosen.global_position.distance_to(_player.global_position):
				chosen = candidate
	chosen.set_target(_player)
	chosen.set_active(true)
	if not chosen.attack(&"slam"):
		push_warning("[reveal] the arm could not slam")


# ---------------------------------------------------------------- authoring aid

## Prints what a shot author needs to know about a scene: hooks, markers, floor, player start.
func _print_probe() -> void:
	var root: Node = (load(_probe_scene) as PackedScene).instantiate()
	add_child(root)
	for node: Node in root.find_children("*", "Node3D", true, false):
		var n := node as Node3D
		if n.is_in_group(&"grapple_point") or node is Marker3D or node is Arena or node.name == "Player" \
				or str(node.name).begins_with("TriggerVolume") or str(node.name) == "FightTrigger":
			print("[probe] %s %s yaw=%.0f" % [root.get_path_to(node), str(n.global_position.snapped(Vector3.ONE * 0.1)),
					rad_to_deg(n.global_rotation.y)])
	get_tree().quit(0)
