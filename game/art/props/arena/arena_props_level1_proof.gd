extends Node3D
## Proof scene for #861: the real Level 1 arena (Dry Cistern) with the modelled BlastShutter closed, open and with the
## kit gate-arch frame, and a SpawnChute held mid-tell. Capture with game/tools/shots/task-861.json.

const ARENA_SCENE := preload("res://levels/level1/l1_a1_dry_cistern.tscn")
const SHUTTER_SCENE := preload("res://levels/props/blast_shutter.tscn")
const CHUTE_SCENE := preload("res://levels/props/spawn_chute.tscn")
const COMPOSITOR_PATH := "res://shaders/comic/comic_compositor.tres"

var _chute: Node3D
var _timer: float = 0.0


func _ready() -> void:
	var arena: Node = ARENA_SCENE.instantiate()
	add_child(arena)
	for n: String in ["Player", "HUD"]:
		var node: Node = arena.get_node_or_null(n)
		if node != null:
			node.queue_free()
	# Shutters stand in the arena's north end, in front of the archway.
	var closed: Node3D = SHUTTER_SCENE.instantiate()
	closed.name = "ShutterClosed"
	closed.position = Vector3(-3.0, 0.0, 1.5)
	add_child(closed)
	var opened: Node3D = SHUTTER_SCENE.instantiate()
	opened.name = "ShutterOpen"
	opened.position = Vector3(0.0, 0.0, 1.5)
	add_child(opened)
	var kit: Node3D = SHUTTER_SCENE.instantiate()
	kit.name = "ShutterKit"
	kit.set("frame_kit", true)
	kit.position = Vector3(3.0, 0.0, 1.5)
	add_child(kit)
	opened.call(&"unlock", true)
	# A chute at the east wall, mouth facing into the arena, held mid-tell.
	_chute = CHUTE_SCENE.instantiate()
	_chute.name = "ChuteMidTell"
	_chute.position = Vector3(11.5, 0.0, 3.0)
	_chute.rotation_degrees.y = 90.0
	add_child(_chute)
	var env: WorldEnvironment = _find_env(arena)
	if env != null and DisplayServer.get_name() != "headless":
		var comp: Resource = load(COMPOSITOR_PATH)
		if comp is Compositor:
			env.compositor = comp as Compositor


func _find_env(n: Node) -> WorldEnvironment:
	if n is WorldEnvironment:
		return n as WorldEnvironment
	for c: Node in n.get_children():
		var r: WorldEnvironment = _find_env(c)
		if r != null:
			return r
	return null


func _physics_process(delta: float) -> void:
	_timer += delta
	if _chute != null and _timer >= 0.25:
		_timer = 0.0
		_chute.call(&"trigger_tell_preview", false)
