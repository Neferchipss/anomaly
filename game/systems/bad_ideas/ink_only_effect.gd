extends CanvasLayer
## Ink Only: a full-screen grayscale-to-ink post effect. Sits on layer -1, under the HUD (layer 0 and up),
## so only the 3D view is inked.

const SHADER := preload("res://systems/bad_ideas/ink_only.gdshader")


func _init() -> void:
	layer = -1


func _ready() -> void:
	var rect := ColorRect.new()
	rect.name = "InkRect"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("threshold", Tune.data.bad_idea_ink_threshold)
	rect.material = mat
	add_child(rect)
