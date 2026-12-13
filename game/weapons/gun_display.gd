extends Node3D
## The gun on show, for menus and cards (#2028): set `mode` to pistol, rifle or volley.
## Forward is -Z and the gun is centred on the node, at the model's own size (about 0.85 m long).

const GunParts := preload("res://weapons/multi_f/gun_parts.gd")

@export_enum("pistol", "rifle", "volley") var mode: String = "pistol":
	set(value):
		mode = value
		if _parts != null:
			_parts.show_mode(StringName(mode))

var _parts: GunParts


func _ready() -> void:
	# the model is loaded by now: children are ready before their parent
	_parts = GunParts.new($Model)
	_parts.show_mode(StringName(mode))
