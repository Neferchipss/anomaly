class_name ComicPanelView
extends Control
## One panel on the page: a SubViewport while live, a still picture once frozen.
## Positioned at the page origin; everything is drawn in 1920x1080 page coordinates.

const PAGE := Vector2(1920, 1080)
const INK := Color(0.078, 0.063, 0.071)
const PAPER := Color(0.933, 0.886, 0.792)
const BORDER_PX := 9.0
const BREAK_LAYER := 1 << 19
const BREAK_GROUP := &"comic_break"
const MAX_RENDER_SIDE := 2560.0
const COMPOSITOR := preload("res://shaders/comic/comic_compositor.tres")
const BREAK_SHADER := preload("res://ui/cinematic/comic_break.gdshader")

var panel: ComicPanel
## Page rect the viewport's picture covers: the outline's bounds, plus the bleed for a border break.
var rect: Rect2
var viewport: SubViewport
var scene: Node
var camera: Camera3D
var border_color: Color = INK
## 0 = in its outline, 1 = fills the screen.
var push: float = 0.0
var beat: float = 0.0
var break_viewport: SubViewport

var _break_camera: Camera3D
var _break_rect: TextureRect
var _anim: AnimationPlayer
var _frozen: bool = false
var _caption: PanelContainer
var _caption_label: Label


func _init() -> void:
	size = PAGE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Builds the panel's viewport and caption. The scene is held still until `start()`.
func setup(source: ComicPanel, packed: PackedScene, pixel_scale: float) -> void:
	panel = source
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	if packed != null:
		scene = packed.instantiate()
	else:
		scene = Node3D.new()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	viewport.add_child(scene)
	var breakers: Array[Node] = _find_breakers(scene)
	rect = panel.bounds()
	if not breakers.is_empty():
		rect = rect.grow(panel.break_bleed)
	var render: Vector2 = rect.size
	if panel.transition == ComicPanel.Transition.PUSH_IN:
		render = _cover_rect().size
	render *= pixel_scale
	render *= minf(1.0, MAX_RENDER_SIDE / maxf(render.x, render.y))
	viewport.size = Vector2i(render.max(Vector2(8, 8)))
	camera = _find_camera(scene)
	if camera == null:
		camera = Camera3D.new()
		camera.position = Vector3(0, 1.5, 4)
		viewport.add_child(camera)
	var worlds: Array[Node] = scene.find_children("*", "WorldEnvironment", true, false)
	var has_compositor: bool = worlds.any(
			func(w: Node) -> bool: return (w as WorldEnvironment).compositor != null)
	if camera.compositor == null and not has_compositor:
		camera.compositor = COMPOSITOR
	camera.current = true
	if not breakers.is_empty():
		_build_break(breakers)
	_anim = _find_animation(scene, panel.animation)
	_build_caption()
	# One frame now, so shaders and textures are warm before the panel is on screen.
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func start() -> void:
	scene.process_mode = Node.PROCESS_MODE_INHERIT
	camera.make_current()
	if _break_camera != null:
		_break_camera.make_current()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if break_viewport != null:
		break_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _anim != null:
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_anim.play(panel.animation)
		_anim.advance(0.0)
	show()


## Moves the panel's animation on with the player's clock.
func step(delta: float) -> void:
	if not _frozen and _anim != null:
		_anim.advance(delta)


func is_live() -> bool:
	return not _frozen


## Keeps the last picture and drops the 3D scene. The render targets stay, untouched.
func freeze() -> void:
	if _frozen:
		return
	_frozen = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if break_viewport != null:
		break_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_break_camera.queue_free()
		_break_camera = null
	for child: Node in viewport.get_children():
		child.queue_free()
	scene = null
	camera = null
	_anim = null


## `elapsed` is the panel's own time; `voice_length` is 0 when there is no voice.
func show_caption(elapsed: float, voice_length: float, enabled: bool) -> void:
	if _caption == null:
		return
	_caption.visible = enabled and elapsed >= panel.voice_start and push <= 0.0
	var reveal: float = voice_length * 0.85
	if reveal <= 0.0:
		reveal = minf(panel.duration() * 0.6, panel.caption.length() / 40.0)
	_caption_label.visible_ratio = clampf((elapsed - panel.voice_start) / maxf(reveal, 0.01), 0.0, 1.0)


func caption_shown() -> String:
	return _caption_label.text if _caption != null and _caption.visible else ""


## The outline as drawn now: pushed towards the screen's corners and edges by `push`.
func points_now() -> PackedVector2Array:
	if push <= 0.0:
		return panel.outline
	var target: PackedVector2Array = _screen_points()
	var points := PackedVector2Array()
	for i: int in panel.outline.size():
		points.append(panel.outline[i].lerp(target[i], push))
	return points


func _process(delta: float) -> void:
	if beat > 0.0:
		beat = maxf(0.0, beat - delta * 4.0)
	if _break_camera != null and is_instance_valid(camera):
		_break_camera.global_transform = camera.global_transform
		_break_camera.fov = camera.fov
	if _break_rect != null:
		var current: Rect2 = _current_rect()
		_break_rect.position = current.position
		_break_rect.size = current.size
		_break_rect.modulate.a = 1.0 - push
	queue_redraw()


func _draw() -> void:
	if viewport == null:
		return
	var current: Rect2 = _current_rect()
	var points: PackedVector2Array = points_now()
	var uvs := PackedVector2Array()
	for point: Vector2 in points:
		uvs.append((point - current.position) / current.size)
	draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, viewport.get_texture())
	if push < 1.0:
		var loop: PackedVector2Array = points.duplicate()
		loop.append(points[0])
		loop.append(points[1])
		draw_polyline(loop, border_now(), BORDER_PX + beat * 9.0, true)


## The border keeps the page's colour; a beat only widens it (amber is reserved, see the art bible).
func border_now() -> Color:
	return Color(border_color, 1.0 - push)


## Where each corner of the outline ends up when it fills the screen: the corner nearest each screen
## corner takes it, the others slide out to the screen's edge.
func _screen_points() -> PackedVector2Array:
	var bounds: Rect2 = panel.bounds()
	var result := PackedVector2Array()
	result.resize(panel.outline.size())
	var taken: Dictionary = {}
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var best: int = -1
		var best_distance: float = INF
		for i: int in panel.outline.size():
			var at: Vector2 = (panel.outline[i] - bounds.position) / bounds.size
			if not taken.has(i) and at.distance_to(corner) < best_distance:
				best = i
				best_distance = at.distance_to(corner)
		if best >= 0:
			taken[best] = true
			result[best] = corner * PAGE
	for i: int in panel.outline.size():
		if taken.has(i):
			continue
		var dir: Vector2 = (panel.outline[i] - bounds.get_center()) / bounds.size
		var reach: float = maxf(absf(dir.x), absf(dir.y))
		var out: Vector2 = dir / reach * 0.5 if reach > 0.0 else Vector2(0, -0.5)
		result[i] = PAGE * 0.5 + out * PAGE
	return result


## The viewport's picture scaled, with its shape kept, until it covers the screen.
func _cover_rect() -> Rect2:
	var factor: float = maxf(PAGE.x / rect.size.x, PAGE.y / rect.size.y)
	var covering: Vector2 = rect.size * factor
	return Rect2((PAGE - covering) * 0.5, covering)


func _current_rect() -> Rect2:
	if push <= 0.0:
		return rect
	var target: Rect2 = _cover_rect()
	return Rect2(rect.position.lerp(target.position, push), rect.size.lerp(target.size, push))


func _build_break(breakers: Array[Node]) -> void:
	for node: Node in breakers:
		var visuals: Array[Node] = node.find_children("*", "VisualInstance3D", true, false)
		if node is VisualInstance3D:
			visuals.append(node)
		for visual: Node in visuals:
			(visual as VisualInstance3D).layers |= BREAK_LAYER
	# A camera culls lights by layer too: without this the breaking part renders black.
	for light: Node in scene.find_children("*", "Light3D", true, false):
		(light as Light3D).layers |= BREAK_LAYER
	break_viewport = SubViewport.new()
	break_viewport.transparent_bg = true
	break_viewport.size = viewport.size
	break_viewport.msaa_3d = Viewport.MSAA_4X
	break_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(break_viewport)
	break_viewport.world_3d = viewport.find_world_3d()
	_break_camera = Camera3D.new()
	_break_camera.cull_mask = BREAK_LAYER
	var clear := Environment.new()
	clear.background_mode = Environment.BG_CLEAR_COLOR
	clear.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	clear.ambient_light_color = Color(0.7, 0.65, 0.6)
	_break_camera.environment = clear
	break_viewport.add_child(_break_camera)
	_break_camera.current = true
	_break_rect = TextureRect.new()
	_break_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_break_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_break_rect.texture = break_viewport.get_texture()
	var break_material := ShaderMaterial.new()
	break_material.shader = BREAK_SHADER
	_break_rect.material = break_material
	_break_rect.position = rect.position
	_break_rect.size = rect.size
	add_child(_break_rect)


func _build_caption() -> void:
	if panel.caption.is_empty():
		return
	var bounds: Rect2 = panel.bounds()
	var width: float = clampf(bounds.size.x - 96.0, 260.0, 680.0)
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.border_color = INK
	box.set_border_width_all(4)
	box.set_content_margin_all(16)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_offset = Vector2(6, 6)
	box.shadow_size = 1
	_caption = PanelContainer.new()
	_caption.add_theme_stylebox_override(&"panel", box)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_label = Label.new()
	_caption_label.text = panel.caption
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_caption_label.custom_minimum_size = Vector2(width, 0)
	_caption_label.add_theme_font_size_override(&"font_size", 32)
	_caption_label.add_theme_color_override(&"font_color", INK)
	_caption.add_child(_caption_label)
	_caption.visible = false
	add_child(_caption)
	if panel.caption_position.x >= 0.0:
		_caption.position = panel.caption_position
	else:
		# Grows upwards from the panel's bottom left, however many lines the text takes.
		var corner := Vector2(bounds.position.x + 28.0, bounds.end.y - 28.0)
		var box_node: PanelContainer = _caption
		box_node.resized.connect(func() -> void: box_node.position = corner - Vector2(0, box_node.size.y))
		_caption.position = corner - Vector2(0, _caption.get_combined_minimum_size().y)


static func _find_breakers(root: Node) -> Array[Node]:
	var found: Array[Node] = []
	var all: Array[Node] = root.find_children("*", "", true, false)
	all.append(root)
	for node: Node in all:
		if node.is_in_group(BREAK_GROUP):
			found.append(node)
	return found


static func _find_camera(root: Node) -> Camera3D:
	var cameras: Array[Node] = root.find_children("*", "Camera3D", true, false)
	for node: Node in cameras:
		if (node as Camera3D).current:
			return node as Camera3D
	return cameras[0] as Camera3D if not cameras.is_empty() else null


static func _find_animation(root: Node, animation: StringName) -> AnimationPlayer:
	if animation == &"":
		return null
	for node: Node in root.find_children("*", "AnimationPlayer", true, false):
		if (node as AnimationPlayer).has_animation(animation):
			return node as AnimationPlayer
	push_warning("ComicPlayer: no animation '%s' in %s" % [animation, root.name])
	return null
