extends Node3D
## One shot of the opening film where the machine stands up (#2196). The AnimationPlayer's `shot` animation
## runs on ready (`play_on_ready`). `heart` (0-1) is the glow of the machine's heart: the wreck model is held
## dead, and this value is the only thing that lights it.

@export_range(0.0, 1.0, 0.01) var heart: float = 0.0:
	set(value):
		heart = value
		_apply_heart()
@export var wreck_path: NodePath = ^"Machine/Wreck"
@export var play_on_ready: bool = true
## Hides the black cables of the wreck model (they would whip about over the dunes when it falls).
@export var hide_cables: bool = false

var _wreck: Node = null


func _ready() -> void:
	_wreck = get_node_or_null(wreck_path)
	if _wreck != null and _wreck.has_method("set_alive"):
		_wreck.call("set_alive", false)
	_apply_heart()
	if hide_cables and _wreck != null:
		_hide_cables(_wreck)
	var player := get_node_or_null("AnimationPlayer") as AnimationPlayer
	if play_on_ready and player != null and player.has_animation("shot"):
		player.play("shot")


func _hide_cables(node: Node) -> void:
	var mesh_node := node as MeshInstance3D
	if mesh_node != null and mesh_node.mesh != null:
		var clear := StandardMaterial3D.new()
		clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		clear.albedo_color = Color(0, 0, 0, 0)
		for i: int in mesh_node.mesh.get_surface_count():
			var source: Material = mesh_node.mesh.surface_get_material(i)
			if source != null and source.resource_name == "wreck_cable":
				mesh_node.set_surface_override_material(i, clear)
	for child: Node in node.get_children():
		_hide_cables(child)


func _apply_heart() -> void:
	if _wreck != null and _wreck.has_method("_show_glow"):
		_wreck.call("_show_glow", heart)
