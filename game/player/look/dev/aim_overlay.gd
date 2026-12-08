extends Control
## Dev only: draws the aim assist cone, the pull target and the current state over the player's view.
## Add it under a CanvasLayer and set `look` to `Player/Look` and `camera` to `Player/Camera`.

const ControllerLookScript := preload("res://player/look/controller_look.gd")
const AimAssistScript := preload("res://player/look/aim_assist.gd")
const IDLE := Color(0.95, 0.95, 0.95)
const SLOW := Color(0.212, 0.941, 1.0)
const PULL := Color(0.616, 1.0, 0.29)
const OUTLINE := Color(0.078, 0.063, 0.071)
const FONT_SIZE := 26

var look: ControllerLookScript
var camera: Camera3D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if look == null or camera == null:
		return
	var assist: AimAssistScript = look.get_node("AimAssist")
	var centre: Vector2 = size * 0.5
	var radius: float = centre.y * tan(deg_to_rad(Tune.data.aim_assist_cone_deg)) \
			/ tan(deg_to_rad(camera.fov * 0.5))
	var ring: Color = SLOW if assist.over_target else IDLE
	if look.using_gamepad:
		draw_arc(centre, radius, 0.0, TAU, 64, OUTLINE, 6.0, true)
		draw_arc(centre, radius, 0.0, TAU, 64, ring, 3.0, true)
	draw_circle(centre, 5.0, OUTLINE)
	draw_circle(centre, 3.0, ring)
	if assist.target != null:
		var at: Vector2 = camera.unproject_position(AimAssistScript.aim_point(assist.target))
		draw_line(centre, at, PULL, 3.0, true)
		draw_arc(at, 12.0, 0.0, TAU, 32, PULL, 3.0, true)

	var lines: PackedStringArray = [
		"DEVICE: %s" % ("GAMEPAD" if look.using_gamepad else "MOUSE + KEYBOARD"),
		"AIM ASSIST: %s" % ("on, strength %d%%, cone %s deg" % [roundi(Tune.data.aim_assist_strength * 100.0),
				Tune.data.aim_assist_cone_deg] if look.using_gamepad else "OFF"),
		"SLOWDOWN: %s" % ("ON, look speed x%.2f" % assist.look_scale() if assist.over_target else "off"),
		"PULL TARGET: %s" % ("weakpoint" if assist.target != null else "none"),
	]
	var font: Font = ThemeDB.fallback_font
	for i: int in lines.size():
		var at := Vector2(28.0, 44.0 + i * 34.0)
		draw_string_outline(font, at, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, 8, OUTLINE)
		draw_string(font, at, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, IDLE)
