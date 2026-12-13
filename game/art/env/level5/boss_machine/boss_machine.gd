extends Node3D
## The vast machine grinding past above the boss hall's ceiling oculi (#1116). Visual only: no collision.
##
## Two copies of the 20 m tile `boss_machine.glb` ride end to end along local X; gears turn, the chain creeps
## back against the band and the rams pump. Everything is a pure function of time and repeats every
## PERIOD_S = 40 s (band speed 0.5 m/s), so `set_time(0)` and `set_time(40)` are the same pose.
##
## Placing it: the origin is the middle of the gear plane; the lowest part (the chain) hangs 1.6 m below it and the dark
## closing deck is 2.7 m above, 12.4 m across (local Z). The 20 m in the middle (x -10..10) is always covered.
## Hang the root 2 - 3 m above an opening and call `set_time()` from the owner (or tick `auto_play`).
## No lights needed: `boss_machine.gdshader` bands the palette itself, so it reads in a dark hall.

const PERIOD_S := 40.0
const TILE_M := 20.0
const CHAIN_REPEAT_M := 2.5  ## one flat link + one upright link
const CHAIN_REPEATS_PER_PERIOD := 12  ## 0.75 m/s against the band
const GEAR_TURNS := {"gear_0": 1, "gear_1": -2, "gear_2": -1, "gear_3": -2}  ## per period; 14:7 teeth mesh
const PISTON_STROKES_PER_PERIOD := 4
const PISTON_STROKE_M := 1.0

const GLB_PATH := "res://art/env/level5/boss_machine/boss_machine.glb"
const SHADER := preload("res://art/env/level5/boss_machine/boss_machine.gdshader")
const INK_GROW_M := 0.06

@export var auto_play: bool = false
## 0.9 = as authored. Lower it if the hall wants the machine dimmer.
@export_range(0.0, 2.0, 0.05) var brightness: float = 0.9

var _time: float = 0.0
var _copies: Array[Node3D] = []
var _rest: Dictionary = {}


func _ready() -> void:
	_build()
	set_time(_time)


func _process(delta: float) -> void:
	if auto_play:
		set_time(_time + delta)


## Poses the whole band for time `t` in seconds.
func set_time(t: float) -> void:
	_build()
	_time = fposmod(t, PERIOD_S)
	var u: float = _time / PERIOD_S
	var half: float = CHAIN_REPEAT_M * 0.5
	var chain_x: float = fposmod(-u * CHAIN_REPEATS_PER_PERIOD * CHAIN_REPEAT_M + half, CHAIN_REPEAT_M) - half
	for i: int in _copies.size():
		var copy: Node3D = _copies[i]
		copy.position.x = u * TILE_M - i * TILE_M
		for part: String in _rest:
			var node := copy.find_child(part, true, false) as Node3D
			var rest: Vector3 = _rest[part]
			if part == "chain":
				node.position = rest + Vector3(chain_x, 0, 0)
			elif part.begins_with("gear_"):
				node.rotation.y = TAU * fposmod(u * float(GEAR_TURNS[part]), 1.0)
			else:
				var phase: float = PI if part.ends_with("1") else 0.0
				var push: float = 0.5 - 0.5 * cos(TAU * u * PISTON_STROKES_PER_PERIOD + phase)
				node.position = rest + Vector3(0, 0, -PISTON_STROKE_M * push)


func _build() -> void:
	if not _copies.is_empty():
		return
	var first := _instantiate_glb()
	if first == null:
		push_error("boss_machine: failed to load %s" % GLB_PATH)
		return
	var material := _make_material(first)
	for n: Node in first.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: String in ["chain", "gear_0", "gear_1", "gear_2", "gear_3", "piston_0", "piston_1"]:
		_rest[part] = (first.find_child(part, true, false) as Node3D).position
	var second := first.duplicate()
	for copy: Node in [first, second]:
		copy.name = "copy_%d" % _copies.size()
		add_child(copy)
		_copies.append(copy as Node3D)


func _instantiate_glb() -> Node:
	if ResourceLoader.exists(GLB_PATH, "PackedScene"):
		var packed := ResourceLoader.load(GLB_PATH, "PackedScene") as PackedScene
		if packed != null:
			return packed.instantiate()
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(GLB_PATH)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if bytes.is_empty() or doc.append_from_buffer(bytes, GLB_PATH.get_base_dir(), state) != OK:
		return null
	return doc.generate_scene(state)


## One shared palette material for the whole band, with the ink hull as its next pass.
func _make_material(root: Node) -> ShaderMaterial:
	var band := root.find_child("band", true, false) as MeshInstance3D
	var source := band.mesh.surface_get_material(0) as BaseMaterial3D
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("palette", source.albedo_texture)
	material.set_shader_parameter("brightness", brightness)
	var ink := InkHull.ink_material(INK_GROW_M).duplicate() as StandardMaterial3D
	ink.disable_fog = true
	material.next_pass = ink
	return material
