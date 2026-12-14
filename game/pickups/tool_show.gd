extends Node3D
## Nine's left hand comes up holding the tool just picked up, turns it, and puts it away (#2299).
## A child of the player's camera, on screen for `LENGTH_S` of real time (the pickup's time slow
## does not stretch it). Lower left: the crosshair and the gun stay clear. A parry takes the arm
## back at once. Never stops the player doing anything.

const MODEL_ARM := "res://art/weapons/parry_arm/parry_arm.glb"
const LoaderScript := preload("res://art/weapons/glb_loader.gd")
const PickupScript := preload("res://pickups/tool_pickup.gd")
const ComicShader := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const NAME := "ToolShow"
const RISE_S := 0.22
const LENGTH_S := 1.5
const DROP_S := 0.25
## Where the hand rests and where it comes from, in camera space.
const HELD := Vector3(-0.2, -0.2, -0.55)
const AWAY := Vector3(-0.32, -0.62, -0.5)
## The item's longest side on screen, in metres at `HELD`.
const ITEM_SIZE := 0.17
const ARM_SCALE := 0.5

var tool: StringName = &"grapple"
## Real seconds since it came up.
var age: float = 0.0

var _item: Node3D


## Puts the show on `camera`, replacing one still up.
static func present(camera: Node3D, which: StringName) -> Node3D:
	if camera == null or not PickupScript.MODELS.has(which):
		return null
	var old: Node = camera.get_node_or_null(NodePath(NAME))
	if old != null:
		old.name = "ToolShowOld"
		old.queue_free()
	var show: Node3D = (load("res://pickups/tool_show.gd") as GDScript).new()
	show.name = NAME
	show.set(&"tool", which)
	camera.add_child(show)
	return show


func _ready() -> void:
	_add_arm()
	_add_item()
	_pose()


func _process(delta: float) -> void:
	var parry_arm: Node3D = get_parent().get_node_or_null(^"ParryArm") as Node3D
	if parry_arm != null and parry_arm.visible:
		queue_free()
		return
	step(delta / maxf(Engine.time_scale, 0.001))


## Advances by `delta` real seconds.
func step(delta: float) -> void:
	age += delta
	if age >= LENGTH_S:
		queue_free()
		return
	_pose()


func item() -> Node3D:
	return _item


func _pose() -> void:
	var up: float = ease(clampf(age / RISE_S, 0.0, 1.0), 0.35)
	var down: float = ease(clampf((age - (LENGTH_S - DROP_S)) / DROP_S, 0.0, 1.0), 2.0)
	position = AWAY.lerp(HELD, up * (1.0 - down))
	if _item != null:
		_item.rotation = Vector3(0.25, -0.5 + age * 0.9, 0.0)


## The forearm runs from below the frame up to the fist, which closes under the item.
func _add_arm() -> void:
	var arm: Node3D = LoaderScript.new()
	arm.set(&"glb_path", MODEL_ARM)
	add_child(arm)
	for node: Node in arm.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for i: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			var material := ShaderMaterial.new()
			material.shader = ComicShader
			material.set_shader_parameter(&"albedo_color",
					source.albedo_color if source != null else Color(0.1, 0.09, 0.1))
			mesh.set_surface_override_material(i, material)
	var bounds: AABB = _bounds(arm)
	var top := Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z)
	var turn := Basis.from_euler(Vector3(deg_to_rad(-20.0), 0.0, deg_to_rad(-24.0)), EULER_ORDER_ZXY) \
			.scaled_local(Vector3.ONE * ARM_SCALE)
	arm.transform = Transform3D(turn, Vector3(0.0, -ITEM_SIZE * 0.45, 0.0) - turn * top)


func _add_item() -> void:
	var model: Node3D = PickupScript._load_glb(PickupScript.MODELS[tool]) as Node3D
	if model == null:
		return
	_item = Node3D.new()
	_item.name = "Item"
	add_child(_item)
	_item.add_child(model)
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.material_override = PickupScript._comic_material()
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bounds: AABB = _bounds(model)
	var longest: float = maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	if longest > 0.0:
		var scale_to: float = ITEM_SIZE / longest
		model.scale = Vector3.ONE * scale_to
		model.position = -bounds.get_center() * scale_to


## The meshes' bounds in `root`'s space.
func _bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first: bool = true
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var at := Transform3D.IDENTITY
		var walk: Node = mesh
		while walk != root and walk is Node3D:
			at = (walk as Node3D).transform * at
			walk = walk.get_parent()
		var box: AABB = at * mesh.mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out
