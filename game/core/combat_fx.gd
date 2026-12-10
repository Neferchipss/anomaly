extends Node3D
## One instance of every combat effect system for the whole running game (#702).
##
## Registered as the `CombatFx` autoload, so every level, arena and the boss stage gets muzzle
## flash, tracers, impact sparks, explosion art, gore, grapple speed lines, the Rage overlay and
## the combat audio with no per-level wiring. The effects are driven only by `Events` signals.
##
## Double-effect guard: a proof or dev scene that instances its own copy of one of these scenes
## wins. While such a local copy is in the tree, this node takes its own matching child out of the
## tree (and puts it back when the local copy leaves). The effect scenes themselves are untouched.

const EFFECT_SCENES: Array[String] = [
	"res://vfx/gunfire/gunfire_vfx.tscn",
	"res://vfx/explosion/explosion_vfx.tscn",
	"res://vfx/gore/gore_vfx.tscn",
	"res://vfx/grapple/grapple_fx.tscn",
	"res://vfx/rage/rage_overlay.tscn",
	"res://audio/combat_audio.tscn",
]

## scene path -> the child this node owns (in the tree, or parked while a local copy exists)
var _owned: Dictionary = {}
## scene path -> number of local (non-CombatFx) copies currently in the tree
var _local_copies: Dictionary = {}


func _ready() -> void:
	for path: String in EFFECT_SCENES:
		var packed := load(path) as PackedScene
		if packed == null:
			push_error("CombatFx: cannot load %s" % path)
			continue
		var node: Node = packed.instantiate()
		_owned[path] = node
		_local_copies[path] = 0
		add_child(node)
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)


## True when this node's own effect child for `scene_path` is currently active.
func is_effect_active(scene_path: String) -> bool:
	var node: Node = _owned.get(scene_path) as Node
	return node != null and node.is_inside_tree()


func _on_node_added(node: Node) -> void:
	var path: String = node.scene_file_path
	if not _owned.has(path) or is_ancestor_of(node) or node.get_parent() == self:
		return
	_local_copies[path] = int(_local_copies[path]) + 1
	node.tree_exited.connect(_on_local_copy_exited.bind(path), CONNECT_ONE_SHOT)
	# park at once (not deferred): a local copy must never share a frame with ours
	_set_active(path)


func _on_local_copy_exited(path: String) -> void:
	_local_copies[path] = maxi(int(_local_copies[path]) - 1, 0)
	_set_active.call_deferred(path)


func _set_active(path: String) -> void:
	var node: Node = _owned[path] as Node
	if node == null or not is_instance_valid(node):
		return
	var want_active: bool = int(_local_copies[path]) == 0
	if want_active and node.get_parent() == null:
		add_child(node)
	elif not want_active and node.get_parent() == self:
		remove_child(node)
