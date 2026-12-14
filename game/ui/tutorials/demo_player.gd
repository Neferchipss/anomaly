class_name DemoPlayer
extends Control
## Plays one looping live demo in its own `SubViewport`. API: `play(demo_id)` / `stop()`.
## One demo runs at a time, at most 60 fps, silent, walled off by `demo_sandbox.gd`.

const MouseOwnerScript := preload("res://ui/mouse/mouse_owner.gd")
const Catalog := preload("res://ui/tutorials/demo_catalog.gd")
const StageScript := preload("res://ui/tutorials/demo_stage.gd")
const SandboxScript := preload("res://ui/tutorials/demo_sandbox.gd")
const LOOP_S := 5.0
const MAX_FPS := 60.0
## Far from any level, so distance and group searches never meet one.
const STAGE_ORIGIN := Vector3(0.0, 0.0, 4000.0)

static var _playing: DemoPlayer

var demo_id: StringName = &""
var loops: int = 0

var _sandbox := SandboxScript.new()
var _stage: Node3D
var _since_render: float = 0.0

@onready var _viewport: SubViewport = %Viewport
@onready var _screen: TextureRect = %Screen


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_screen.texture = _viewport.get_texture()
	_screen.visible = false
	set_process(false)
	set_physics_process(false)


func _exit_tree() -> void:
	stop()


## Stops whichever demo is running: it holds the skill picks a screen is about to read.
static func stop_active() -> void:
	if _playing != null and is_instance_valid(_playing):
		_playing.stop()


## Starts `id`'s loop, stopping whatever demo was running. False for an unknown id.
func play(id: StringName) -> bool:
	stop()
	var demo: Dictionary = Catalog.demo(id)
	if demo.is_empty():
		return false
	stop_active()
	_playing = self
	demo_id = id
	loops = 0
	_sandbox.begin(get_tree())
	get_tree().node_added.connect(_on_node_added)
	_build(demo)
	_screen.visible = true
	set_process(true)
	set_physics_process(true)
	return true


func stop() -> void:
	if not _sandbox.active:
		return
	get_tree().node_added.disconnect(_on_node_added)
	_clear()
	_sandbox.end()
	if _playing == self:
		_playing = null
	demo_id = &""
	_screen.visible = false
	set_process(false)
	set_physics_process(false)


func is_playing() -> bool:
	return _sandbox.active


func stage() -> Node3D:
	return _stage


func _build(demo: Dictionary) -> void:
	_sandbox.set_skills(demo.get("skills", []))
	_stage = Node3D.new()
	_stage.set_script(StageScript)
	_stage.position = STAGE_ORIGIN
	_stage.call(&"setup", demo)
	# the player captures the mouse as it spawns; the menu keeps its cursor
	_viewport.add_child(_stage)
	MouseOwnerScript.refresh()


func _clear() -> void:
	# effects that were moved into the viewport go with the stage
	for child: Node in _viewport.get_children():
		_viewport.remove_child(child)
		child.free()
	_stage = null


func _physics_process(_delta: float) -> void:
	if _stage != null and float(_stage.get(&"elapsed")) >= LOOP_S:
		SandboxScript.release_actions()
		_clear()
		loops += 1
		_build(Catalog.demo(demo_id))


func _process(delta: float) -> void:
	_since_render += delta
	if _since_render >= 1.0 / MAX_FPS - 0.001:
		_since_render = 0.0
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Effects spawn under the current scene or the root; bring them into the demo's world.
func _on_node_added(node: Node) -> void:
	var tree: SceneTree = get_tree()
	var parent: Node = node.get_parent()
	if node is Node3D and node != tree.current_scene \
			and (parent == tree.root or parent == tree.current_scene):
		_adopt.call_deferred(node.get_instance_id())


func _adopt(id: int) -> void:
	var node := instance_from_id(id) as Node
	if node != null and node.is_inside_tree() and _stage != null:
		node.reparent(_viewport)
