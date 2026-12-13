extends Node3D
## Proof scene (#566): the real boss hall in Phase 3 with one telegraphed pendulum swing. The two
## cables on the threatened side groan taut for 1.5 s, then the core sweeps past a 1.8 m stand-in at
## head height. Camera on the side wall, so the whole arc reads.

const HALL := preload("res://levels/level5/l5_boss_heart.tscn")

var _heart: BossController
var _caption: Label


func _ready() -> void:
	Tune.data.boss_swing_first_s = 2.6
	var hall: Node3D = HALL.instantiate()
	hall.set(&"phase_waves", [])
	hall.set(&"late_wave_phase3", null)
	hall.set(&"fodder_scene", null)
	add_child(hall)
	# The player's own camera and HUD would hide the rig's.
	for n: String in ["Player", "HUD"]:
		var node: Node = hall.get_node_or_null(n)
		if node != null:
			hall.remove_child(node)
			node.free()
	_heart = hall.call(&"get_heart")
	_heart.start_phase(3)

	# a player-sized stand-in on the threatened side (-Z), for the head height
	var figure := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.height = 1.8
	capsule.radius = 0.35
	figure.mesh = capsule
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.95, 0.9)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	figure.material_override = mat
	figure.position = Vector3(3.0, 0.9, -10.0)
	add_child(figure)

	var camera := Camera3D.new()
	camera.fov = 70.0
	add_child(camera)
	camera.look_at_from_position(Vector3(19.0, 4.5, -3.0), Vector3(0.0, 4.5, -7.0))
	camera.make_current()

	var layer := CanvasLayer.new()
	add_child(layer)
	_caption = Label.new()
	_caption.position = Vector2(24, 20)
	_caption.add_theme_font_size_override(&"font_size", 34)
	_caption.add_theme_constant_override(&"outline_size", 8)
	_caption.add_theme_color_override(&"font_outline_color", Color.BLACK)
	layer.add_child(_caption)


func _process(_delta: float) -> void:
	if _heart.core.is_swing_telegraphing():
		_caption.text = "TELL: cables go taut and groan (1.5 s)"
	elif _heart.core.is_swinging():
		_caption.text = "SWING: at head height"
	else:
		_caption.text = ""
