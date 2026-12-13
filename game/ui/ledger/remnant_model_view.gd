class_name RemnantModelView
extends TextureRect
## #1075: one Remnant's little 3D model for the Ledger board. A fixed 3/4 view of
## `res://art/props/remnants/<mesh_id>.tscn` (the bone-tag placeholder when there is none), lit by
## one sun, in its own world. A TextureRect shows the viewport: a SubViewportContainer would force
## it to render every frame. The model's own ink pass gives the game's ink look. Rendered once
## (`UPDATE_ONCE`), never every frame.

const MESH_PATH := "res://art/props/remnants/%s.tscn"
const PLACEHOLDER := preload("res://pickups/remnant/remnant_placeholder.tscn")
const VIEW_SIZE := Vector2i(160, 120)
const VIEW_DIR := Vector3(0.55, 0.45, 0.7)

var mesh_id := ""
var viewport: SubViewport


## The art scene for `mesh_id`, or the bone-tag placeholder.
static func model_scene(id: String) -> PackedScene:
	var path: String = MESH_PATH % id
	if id != "" and ResourceLoader.exists(path):
		var packed: PackedScene = load(path) as PackedScene
		if packed != null:
			return packed
	return PLACEHOLDER


static func make(id: String) -> RemnantModelView:
	var view := RemnantModelView.new()
	view.mesh_id = id
	view.name = "ModelView"
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size = Vector2(VIEW_SIZE)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.focus_mode = Control.FOCUS_NONE
	view._build()
	return view


func _build() -> void:
	viewport = SubViewport.new()
	viewport.name = "ModelViewport"
	viewport.size = VIEW_SIZE
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	texture = viewport.get_texture()
	var model: Node3D = model_scene(mesh_id).instantiate() as Node3D
	viewport.add_child(model)
	var box := _bounds(model, Transform3D.IDENTITY)
	var center: Vector3 = box.get_center()
	var radius: float = maxf(box.size.length() * 0.5, 0.02)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.01
	cam.far = 10.0
	viewport.add_child(cam)
	var dist: float = radius / sin(deg_to_rad(cam.fov * 0.5)) * 1.05
	cam.position = center + VIEW_DIR.normalized() * dist
	cam.look_at_from_position(cam.position, center, Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, 35.0, 0.0)
	sun.light_energy = 1.2
	viewport.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d9d2c3")
	env.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = env
	viewport.add_child(world)


## Combined AABB of the model's meshes, in the model's parent space (no tree needed).
func _bounds(node: Node, parent_xf: Transform3D) -> AABB:
	var xf: Transform3D = parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	var out := AABB()
	var have := false
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out = xf * (node as MeshInstance3D).mesh.get_aabb()
		have = true
	for child: Node in node.get_children():
		var sub: AABB = _bounds(child, xf)
		if sub.size == Vector3.ZERO and sub.position == Vector3.ZERO:
			continue
		out = out.merge(sub) if have else sub
		have = true
	return out if have else AABB(Vector3(-0.1, -0.1, -0.1), Vector3(0.2, 0.2, 0.2))
