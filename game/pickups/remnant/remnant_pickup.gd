class_name RemnantPickup
extends "res://pickups/pickup.gd"
## A belonging of one of the wasteland's dead (D-006 proposal C section 2). Walk through it to
## report it to the `Ledger`; it pulses bone white when the player is near. One already in the
## Ledger spawns as a faint ghost that can't be taken, so a replay shows what is left.

const Catalog := preload("res://pickups/remnant/remnant_catalog.gd")
const PLACEHOLDER := preload("res://pickups/remnant/remnant_placeholder.tscn")
const MESH_PATH := "res://art/props/remnants/%s.tscn"
## Bone white: never one of the reserved colours (amber, cyan, red, acid green).
const BONE := Color(0.92, 0.89, 0.81)

## Level it counts for (`&"level_1"` .. `&"level_5"`).
@export var level_id: StringName = &""
## Key in `remnant_catalog.gd`, e.g. `&"l1_ration_tag"`.
@export var remnant_id: StringName = &""

var _ghost: bool = false
var _pulsing: bool = false
var _pulse_s: float = 0.0
var _player: Node3D
var _glow: StandardMaterial3D


func _ready() -> void:
	super._ready()
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow.albedo_color = Color(BONE, 0.0)

	var found: Array = Ledger.get_level(level_id)["items"]["remnants"]
	_ghost = found.has(String(remnant_id))
	if _ghost:
		set_physics_process(false)
		monitoring = false

	var entry: Dictionary = Catalog.CATALOG.get(remnant_id, {})
	if entry.is_empty() or entry["level_id"] != level_id:
		push_warning("RemnantPickup: '%s' is not a Remnant of '%s'" % [remnant_id, level_id])
	load_mesh(entry.get("mesh_id", ""))


func _process(delta: float) -> void:
	super._process(delta)
	if _ghost:
		return
	var near: bool = _is_player_near()
	if near:
		_pulse_s += delta
		var wave: float = 0.5 - 0.5 * cos(TAU * Tune.data.fun_layer_remnant_pulse_hz * _pulse_s)
		_visual.scale = Vector3.ONE * (1.0 + wave * Tune.data.fun_layer_remnant_pulse_scale)
		_glow.albedo_color.a = wave * Tune.data.fun_layer_remnant_pulse_glow
	if near != _pulsing:
		_pulsing = near
		if not near:
			_pulse_s = 0.0
			_visual.scale = Vector3.ONE
		for mesh: GeometryInstance3D in _meshes():
			mesh.material_overlay = _glow if near else null


func is_ghost() -> bool:
	return _ghost


func is_pulsing() -> bool:
	return _pulsing


## Shows the art mesh `mesh_id`, or the bone tag placeholder while there is none.
func load_mesh(mesh_id: String) -> void:
	for child: Node in _visual.get_children():
		_visual.remove_child(child)
		child.queue_free()
	var path: String = MESH_PATH % mesh_id
	var packed: PackedScene = load(path) if ResourceLoader.exists(path) else PLACEHOLDER
	_visual.add_child(packed.instantiate())
	for mesh: GeometryInstance3D in _meshes():
		mesh.transparency = Tune.data.fun_layer_remnant_ghost_transparency if _ghost else 0.0
		mesh.material_overlay = _glow if _pulsing else null


func pickup_amount() -> float:
	return 1.0


func _try_collect(body: Node3D, _amount: float) -> bool:
	# Only the player has `ToolUnlocks` (enemies and props can touch the area too).
	if body.get_node_or_null(^"ToolUnlocks") == null:
		return false
	Ledger.report_remnant(level_id, remnant_id)
	return true


func _meshes() -> Array[Node]:
	# An art scene's root may itself be the mesh, so search from the Visual node (not owned).
	return _visual.find_children("*", "GeometryInstance3D", true, false)


func _is_player_near() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
		if _player == null:
			_player = get_tree().root.find_child("Player", true, false) as Node3D
	if _player == null:
		return false
	var range_m: float = Tune.data.fun_layer_remnant_pulse_range_m
	return global_position.distance_squared_to(_player.global_position) <= range_m * range_m
