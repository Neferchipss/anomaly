extends Node3D
## Dev showcase for the four skill-tree effects (#526) in `test_arena.tscn` with the comic compositor.
##
## Live triggers (also used, frozen at a chosen frame, by `screenshot_rig.tscn`):
##   - `parry`  : Deadeye pierce through 3 stand-ins, frozen at 0.09 s
##   - `jump`   : Deadeye streak 1 / 2 / 3 glints side by side, frozen at 0.1 s
##   - `dash`   : Domino ripple (r = 3 m) around a stand-in pack, frozen at 0.2 s
##   - `rage`   : Comet shockwave (r = 4 m) frozen at 0.16 s
##   - `mode_rifle`: Second Round glint at a gun stand-in, frozen at 0.1 s
##   - `mode_pistol`: all of them live at 1x speed; `mode_volley`: same at 25% slow-motion
##   - `reload` : clear

const COMIC_COMPOSITOR := preload("res://shaders/comic/comic_compositor.tres")
const DEADEYE_STREAK := preload("res://vfx/skills/deadeye_streak.tscn")
const DEADEYE_PIERCE := preload("res://vfx/skills/deadeye_pierce.tscn")
const DOMINO_RIPPLE := preload("res://vfx/skills/domino_ripple.tscn")
const COMET_SHOCKWAVE := preload("res://vfx/skills/comet_shockwave.tscn")
const SECOND_ROUND_GLINT := preload("res://vfx/skills/second_round_glint.tscn")

const STAND_IN_COLOR := Color("#793d3d")

var _prev_state: Dictionary = {}
var _spawned: Array[Node] = []
var _title: String = "SKILL VFX — [1] all live  [3] all at 25%"

@onready var _hud_label: Label = %Readout


func _ready() -> void:
	var env_node: Node = get_node_or_null("TestArena/WorldEnvironment")
	if env_node is WorldEnvironment:
		(env_node as WorldEnvironment).compositor = COMIC_COMPOSITOR
	_hud_label.text = _title
	_add_stand_ins()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _physics_process(_delta: float) -> void:
	if _just(&"reload"):
		_clear()
	if _just(&"mode_pistol"):
		Engine.time_scale = 1.0
		_play_all(false)
	if _just(&"mode_volley"):
		Engine.time_scale = 0.25
		_play_all(true)
	if _just(&"parry"):
		_clear()
		_pierce()
		_freeze(0.09)
		_say("DEADEYE PIERCE — lance through 3 enemies (t = 0.09 s)")
	if _just(&"jump"):
		_clear()
		for i: int in range(3):
			var fx: Node3D = _spawn(DEADEYE_STREAK, Vector3(-0.6 + 0.6 * float(i), 1.7, 3.0))
			fx.call("show_streak", i + 1)
		_freeze(0.1)
		_say("DEADEYE STREAK 1 / 2 / 3 — third pip is the armed flash (t = 0.1 s)")
	if _just(&"dash"):
		_clear()
		_domino()
		_freeze(0.2)
		_say("DOMINO RIPPLE — r = 3 m around the dead fodder (t = 0.2 s)")
	if _just(&"rage"):
		_clear()
		_comet()
		_freeze(0.16)
		_say("COMET SHOCKWAVE — r = 4 m ground slam (t = 0.16 s)")
	if _just(&"mode_rifle"):
		_clear()
		_second_round()
		_freeze(0.1)
		_say("SECOND ROUND — hot reload glint at the gun (t = 0.1 s)")


func _just(action: StringName) -> bool:
	var now: bool = Input.is_action_pressed(action)
	var prev: bool = bool(_prev_state.get(action, false))
	_prev_state[action] = now
	return now and not prev


func _say(text: String) -> void:
	_title = text
	_hud_label.text = text


func _spawn(scene: PackedScene, at: Vector3) -> Node3D:
	var fx: Node3D = scene.instantiate() as Node3D
	add_child(fx)
	fx.position = at
	_spawned.append(fx)
	return fx


func _clear() -> void:
	Engine.time_scale = 1.0
	for fx: Node in _spawned:
		if is_instance_valid(fx):
			fx.queue_free()
	_spawned.clear()


func _freeze(at_s: float) -> void:
	for fx: Node in _spawned:
		if is_instance_valid(fx):
			fx.call("step", at_s)
			fx.set_process(false)

func _pierce() -> void:
	var fx: Node3D = _spawn(DEADEYE_PIERCE, Vector3.ZERO)
	fx.call("play", Vector3(0.6, 1.5, 6.0), Vector3(-0.3, 1.7, -14.0))


func _domino() -> void:
	var fx: Node3D = _spawn(DOMINO_RIPPLE, Vector3.ZERO)
	fx.call("play", Vector3(0.0, 0.0, 0.0), 3.0)


func _comet() -> void:
	var fx: Node3D = _spawn(COMET_SHOCKWAVE, Vector3.ZERO)
	fx.call("play", Vector3(0.0, 0.0, 0.0), 4.0)


func _second_round() -> void:
	var fx: Node3D = _spawn(SECOND_ROUND_GLINT, Vector3(0.0, 1.7, 4.0))
	fx.call("play")


func _play_all(_slow: bool) -> void:
	_clear()
	Engine.time_scale = 0.25 if _slow else 1.0
	_pierce()
	_domino()
	_comet()
	_second_round()
	_say("ALL EFFECTS LIVE%s" % (" — 25% SLOW-MOTION" if _slow else ""))


func _add_stand_ins() -> void:
	# Three fodder-sized capsules along the pierce line and two near the ripple, for scale.
	var spots: Array[Vector3] = [
		Vector3(0.45, 0.9, 1.0), Vector3(0.2, 0.9, -3.0), Vector3(-0.05, 0.9, -7.0),
		Vector3(1.6, 0.9, 0.8), Vector3(-1.9, 0.9, -0.6),
	]
	for p: Vector3 in spots:
		var mi := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.height = 1.8
		cap.radius = 0.4
		mi.mesh = cap
		var mat := StandardMaterial3D.new()
		mat.albedo_color = STAND_IN_COLOR
		mi.material_override = mat
		mi.position = p
		add_child(mi)
