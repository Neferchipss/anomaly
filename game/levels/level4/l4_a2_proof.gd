extends Node3D
## Proof + frame-budget driver for Level 4 Arena 2 (Task #450). Not shipped in the game.
## Run through the screenshot rig (`game/tools/shots/task-450.json`):
##   1. frame ~40: overview with the east bunker shut ("before"),
##   2. frame `open_bunker_at_frame`: both bunker shutters snap open (the Wave 3 state),
##   3. frame ~180: overview after the expansion,
##   4. frame `start_fight_at_frame`: the player drops in, Waves 1-2 are cleared, Wave 3 (Brute, Herald,
##      Kites, Pouncers, Claws) is left alive while `measure_frames` render frames are timed.
## The result is written to `res://proof_out/l4_a2_bench.txt` (git-ignored) and printed.

const YARD_SCENE := preload("res://levels/level4/l4_a2_killing_yard.tscn")
const RESULT_PATH := "res://proof_out/l4_a2_bench.txt"

@export var open_bunker_at_frame: int = 60
@export var start_fight_at_frame: int = 200
@export var measure_frames: int = 900

var _yard: Node3D = null
var _player: Node3D = null
var _frame: int = 0
var _fight: bool = false
var _wave: int = 0
var _measuring: bool = false
var _times: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_yard = YARD_SCENE.instantiate() as Node3D
	add_child(_yard)
	_player = _yard.get_node("Player") as Node3D
	Events.wave_started.connect(_on_wave_started)


func _on_wave_started(_arena_id: StringName, wave: int) -> void:
	_wave = wave
	if wave == 3:
		_measuring = true


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == open_bunker_at_frame:
		_yard.call("open_bunker", true)
	if _frame == start_fight_at_frame:
		_fight = true
		_player.global_position = (_yard.get_node("Arena/TriggerVolume") as Node3D).global_position
	if not _fight:
		return
	var health: Node = _player.get_node_or_null(^"Health")
	if health != null and health.has_method(&"heal"):
		health.call(&"heal", 9999.0)
	if _wave < 3:
		for e: Node in _yard.get_node("Arena/Enemies").get_children():
			var dmg: Node = e.get_node_or_null(^"Damageable")
			if dmg != null and not e.is_queued_for_deletion():
				dmg.call(&"apply_damage", 5000.0, _player, false)


func _process(delta: float) -> void:
	if not _measuring:
		return
	_times.append(delta)
	if _times.size() >= measure_frames:
		_measuring = false
		_report()


func _report() -> void:
	var sorted: Array = Array(_times)
	sorted.sort()
	var total: float = 0.0
	for t: float in _times:
		total += t
	var avg_fps: float = float(_times.size()) / total
	var worst_1pct: float = 0.0
	var n_worst: int = maxi(1, int(float(sorted.size()) * 0.01))
	for i: int in range(n_worst):
		worst_1pct += float(sorted[sorted.size() - 1 - i])
	var low_fps: float = 1.0 / (worst_1pct / float(n_worst))
	var alive: int = 0
	for e: Node in _yard.get_node("Arena/Enemies").get_children():
		if not e.is_queued_for_deletion():
			alive += 1
	var slow: PackedStringArray = PackedStringArray()
	for i: int in range(_times.size()):
		if _times[i] > 1.0 / 55.0:
			slow.append("%d:%.0fms" % [i, _times[i] * 1000.0])
	print("slow frames (>18 ms): ", ", ".join(slow))
	# Steady state: skip the first 5 frames (one-off spawn instancing hitch of the Brute/Herald/Kites).
	var steady: Array = Array(_times.slice(5))
	steady.sort()
	var steady_total: float = 0.0
	for t: float in steady:
		steady_total += t
	var steady_n_worst: int = maxi(1, int(float(steady.size()) * 0.01))
	var steady_worst: float = 0.0
	for i: int in range(steady_n_worst):
		steady_worst += float(steady[steady.size() - 1 - i])
	print("STEADY (after first 5 frames): avg %.1f fps, 1%% low %.1f fps, worst frame %.1f ms" % [
			float(steady.size()) / steady_total, 1.0 / (steady_worst / float(steady_n_worst)), float(steady[steady.size() - 1]) * 1000.0])
	var line: String = "L4A2 Wave 3 bench: %d frames, avg %.1f fps, 1%% low %.1f fps, worst frame %.1f ms, %d enemies alive, window %s, GPU %s" % [
			_times.size(), avg_fps, low_fps, float(sorted[sorted.size() - 1]) * 1000.0, alive,
			str(get_window().size), RenderingServer.get_video_adapter_name()]
	print(line)
	var f := FileAccess.open(RESULT_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(line + "\n" + "slow frames (>18 ms): " + ", ".join(slow) + "\n"
				+ "steady (frames 5+): avg %.1f fps, 1%% low %.1f fps, worst %.1f ms\n" % [
				float(steady.size()) / steady_total, 1.0 / (steady_worst / float(steady_n_worst)), float(steady[steady.size() - 1]) * 1000.0])
		f.close()
