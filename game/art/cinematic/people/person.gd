extends Node3D
## One person of the opening film (#2194): Nine, the scientist or a prisoner. Loads its glb, dresses it in the
## comic surface shader with the textures painted by `art-src/cinematic/people/build_people.py`, adds the ink
## line and plays one animation. Cinematic only: no collision.
##
## The origin is the floor under the body. Every body faces +Z when standing. Lying down:
## `strapped_fist` (on his back) has the head toward -Z; `push_up` starts face down with the head toward +Z
## and ends standing facing +Z, so the camera behind him is at -Z. `jerk_up` lies with the head toward -Z.

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const TANK_SCENE := preload("res://art/cinematic/lab/lab_tank.tscn")
const DIR := "res://art/cinematic/people/"
const VEIN_RED := Color("ff2d3a")
const SHADOW_TINT := Color("2f393b")
const INK_M := 0.0028
const TANK_SCALE := 0.72
const LOOPING: PackedStringArray = ["stand_write", "lean_table"]

@export_enum("nine", "scientist", "prisoner", "prisoner_tank") var who: String = "nine"
## Animation played on ready; empty = stand in the rest pose.
@export var animation: String = ""
## 0 or more holds that moment of `animation` (seconds) instead of playing it.
@export var hold_at: float = -1.0
## Nine's right arm: 0 is a dull bruise colour, 1 glows red.
@export_range(0.0, 1.0) var vein_glow: float = 0.0:
	set(value):
		vein_glow = clampf(value, 0.0, 1.0)
		_apply_veins()

var _player: AnimationPlayer
var _skeleton: Skeleton3D
var _vein_material: ShaderMaterial
var _materials: Dictionary = {}


func _ready() -> void:
	var model := (load("%sglb/%s.glb" % [DIR, who]) as PackedScene).instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	_restyle(model)
	_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	if who == "prisoner_tank":
		_bolt_tank()
	for anim: String in animation_names():
		_player.get_animation(anim).loop_mode = Animation.LOOP_LINEAR if LOOPING.has(anim) else Animation.LOOP_NONE
	_apply_veins()
	if not animation.is_empty():
		play(animation)
		if hold_at >= 0.0:
			_player.seek(hold_at, true)
			_player.pause()


func play(anim: String) -> void:
	animation = anim
	_player.play(anim)
	_player.seek(0.0, true)


func animation_names() -> PackedStringArray:
	var names := PackedStringArray()
	for anim: String in _player.get_animation_list():
		if anim != "RESET":
			names.append(anim)
	return names


## The `lab_tank` piece strapped upright to his back with two steel plates; it follows the upper spine.
func _bolt_tank() -> void:
	var bone := _skeleton.find_bone("spine_03")
	var rest := _skeleton.get_bone_global_rest(bone)
	var mount := BoneAttachment3D.new()
	mount.name = "TankMount"
	mount.bone_name = "spine_03"
	_skeleton.add_child(mount)
	var tank := TANK_SCENE.instantiate() as Node3D
	tank.name = "Tank"
	var at := Transform3D(Basis().scaled(Vector3.ONE * TANK_SCALE), Vector3(0.0, rest.origin.y - 0.19, rest.origin.z - 0.13))
	tank.transform = rest.affine_inverse() * at
	mount.add_child(tank)
	var steel := _comic(Color("4a4a4c"), 0.3, null)
	for y: float in [0.03, 0.25]:
		var plate := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.2, 0.04, 0.09)
		box.material = steel
		plate.mesh = box
		plate.transform = rest.affine_inverse() * Transform3D(Basis(), Vector3(0.0, rest.origin.y - 0.19 + y, rest.origin.z - 0.065))
		mount.add_child(plate)


func _restyle(root: Node) -> void:
	var mi := root as MeshInstance3D
	if mi != null and mi.mesh != null:
		for s: int in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			var key: String = src.resource_name if src != null else ""
			mi.set_surface_override_material(s, _material_for(key))
	for child: Node in root.get_children():
		_restyle(child)


func _material_for(key: String) -> Material:
	if _materials.has(key):
		return _materials[key]
	var made: ShaderMaterial
	if key == "person_vein":
		_vein_material = _comic(VEIN_RED, 0.0, null)
		_vein_material.set_shader_parameter("emissive_color", VEIN_RED)
		_vein_material.set_shader_parameter("emissive_lighting_weight", 0.5)
		_vein_material.set_shader_parameter("emissive_enabled", true)
		made = _vein_material
	elif key == "person_frame":
		made = _comic(Color("26201f"), 0.6, null)
	else:
		var texture := load("%stex/%s.png" % [DIR, key.trim_prefix("person_")]) as Texture2D
		made = _comic(Color.WHITE, 0.05, texture)
	made.resource_name = key
	# `InkHull.add_hulls` draws a MultiMesh, which does not follow a skeleton: the hull is a second pass here.
	if key != "person_vein":
		made.next_pass = InkHull.ink_material(INK_M)
	_materials[key] = made
	return made


func _comic(albedo: Color, specular: float, texture: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = COMIC_SHADER
	m.set_shader_parameter("albedo_color", albedo)
	if texture != null:
		m.set_shader_parameter("albedo_texture", texture)
	m.set_shader_parameter("roughness_value", 0.9)
	m.set_shader_parameter("specular_strength", specular)
	m.set_shader_parameter("shadow_tint", SHADOW_TINT)
	m.set_shader_parameter("shadow_tint_strength", 0.6)
	return m


func _apply_veins() -> void:
	if _vein_material != null:
		_vein_material.set_shader_parameter("albedo_color", Color("6f4a55").lerp(VEIN_RED, vein_glow))
		_vein_material.set_shader_parameter("emissive_energy", vein_glow * 1.6)
