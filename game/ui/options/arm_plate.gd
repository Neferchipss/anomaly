extends MetalPlate
## A plate that can be "armed" (press again to confirm): dark metal with `armed_ink` text until
## disarmed. A plain `MetalPlate` rewrites its own font colour, so it cannot hold one from outside.

## Alpha 0 = not armed.
var armed_ink := Color(0, 0, 0, 0):
	set(v):
		armed_ink = v
		_sync()


func _sync() -> void:
	super._sync()
	if armed_ink.a == 0.0:
		return
	if _art.kind != &"powered":
		_art.kind = &"powered"
	if get_theme_color(&"font_color") != armed_ink:
		for key: StringName in TEXT_KEYS:
			add_theme_color_override(key, armed_ink)
