extends Node3D
## Proof driver (#2035) for `tools/shots/task-2035.json`: the rig's camera x picks the panel (1-4),
## y the moment (0 start, 0.5 middle, 1 end). The panel's own `Shot` then takes over the view.

var _rig_camera: Camera3D
var _panel: Node3D
var _key := Vector2(-1, -1)


func _process(_delta: float) -> void:
	if _rig_camera == null:
		_rig_camera = get_viewport().get_camera_3d()
		if _rig_camera == null:
			return
	var key := Vector2(roundf(_rig_camera.position.x), _rig_camera.position.y)
	if key.x < 1.0 or key.x > 4.0:
		return
	if key != _key:
		if key.x != _key.x:
			if _panel != null:
				_panel.free()
			_panel = load("res://ui/cinematic/opening/p%02d.tscn" % int(key.x)).instantiate()
			add_child(_panel)
		_key = key
		(_panel.get_node(^"AnimationPlayer") as AnimationPlayer).stop()
		var length: float = _panel.get(&"length_s")
		_panel.set(&"t", key.y * length - (0.02 if key.y >= 1.0 else 0.0))
	(_panel.get_node(^"Shot") as Camera3D).make_current()
