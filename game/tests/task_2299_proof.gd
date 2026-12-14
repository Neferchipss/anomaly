extends Node
## #2299 proof: the real Level 2, played from the player's eyes. He walks into the Volley gun, the
## game keeps running, then he fires it once. Frame-counted, so it films the same every time.
## Saves stills at `STILLS` (frames) to `res://proof_out`.

const LEVEL := preload("res://levels/level2/level_2.tscn")
const ProgressScript := preload("res://player/progress.gd")
const SAVE := "user://task_2299_proof.cfg"
const START := Vector3(0.0, 0.3, -18.9)
const WALK_FRAME := 45
const STILLS: Dictionary[int, String] = {40: "before_pickup", 75: "hand", 130: "plate", 190: "after_use",
		206: "rage_full", 250: "codex_gear"}
const CODEX := preload("res://ui/codex/codex_screen.tscn")

var _level: Node
var _player: Node3D
var _frame: int = 0
var _log: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)
	ProgressScript._shared = ProgressScript.new(SAVE)
	_level = LEVEL.instantiate()
	add_child(_level)


func _process(_delta: float) -> void:
	_frame += 1
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
		return
	if _frame == 20:
		_player.global_position = START
		_player.rotation = Vector3.ZERO
	if _frame == WALK_FRAME:
		Input.action_press(&"move_forward")
	if _frame == WALK_FRAME + 20:
		Input.action_release(&"move_forward")
	if _frame == 145:
		Input.action_press(&"mode_volley")
	if _frame == 148:
		Input.action_release(&"mode_volley")
	if _frame == 165:
		Input.action_press(&"fire")
	if _frame == 168:
		Input.action_release(&"fire")
	if _frame == 196:
		Events.rage_changed.emit(Tune.data.rage_max)
	if _frame == 215:
		var codex: CodexScreen = CODEX.instantiate()
		add_child(codex)
		codex.open()
		codex.show_gear(true)
	if STILLS.has(_frame):
		_save(STILLS[_frame])
	if _frame % 10 == 0:
		var pickup: Node3D = _level.get_node_or_null(^"VolleyPickup") as Node3D
		_log.append("f%d pos %s pickup %s scale %.2f paused %s" % [_frame, _player.global_position,
				pickup.global_position if pickup != null else "taken", Engine.time_scale,
				get_tree().paused])
		var file := FileAccess.open("res://proof_out/task-2299-run.txt", FileAccess.WRITE)
		file.store_string("\n".join(_log))


func _save(still: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://proof_out")
	get_viewport().get_texture().get_image().save_png("res://proof_out/task-2299-%s.png" % still)
