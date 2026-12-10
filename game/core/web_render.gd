class_name WebRender
extends Node
## Web build only (#778): renders 3D below device pixels so a high-DPI laptop (150% scaling = 2.25x the
## pixels of 1080p) carries the game. The UI stays at full resolution. Attached to the boot scene.

const MIN_SCALE: float = 0.5


func _ready() -> void:
	apply(get_viewport())


## Sets `scaling_3d_scale` (bilinear) from `Tune.data.web_3d_scale` on the web; no-op elsewhere.
static func apply(viewport: Viewport, force: bool = false) -> bool:
	if viewport == null or not (force or OS.has_feature("web")):
		return false
	var scale: float = 0.75
	var tune: Node = Engine.get_main_loop().root.get_node_or_null(^"Tune") if Engine.get_main_loop() is SceneTree else null
	if tune != null and tune.get("data") != null:
		scale = float(tune.data.get("web_3d_scale"))
	scale = clampf(scale, MIN_SCALE, 1.0)
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = scale
	return true
