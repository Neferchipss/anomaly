extends Node3D
## Proof scene for #964: instances a Level 1 arena and puts the trim-sheet detail on its greybox CSG boxes
## (cistern_surface / windmill_surface). The kit props (dressing) already wear it through their prop scripts.
## Wiring the same call into the level scenes is a level-lane follow-up.

const L1Detail := preload("res://art/env/level1/l1_detail.gd")
const L1Decals := preload("res://art/env/level1/l1_decals.gd")

@export var arena_scene: PackedScene
@export var detail: bool = true
## "a1" / "a2" adds that arena's decals (l1_decals.gd); "" none
@export var decals: String = ""

var _done: Dictionary = {}


func _ready() -> void:
	var arena: Node = arena_scene.instantiate()
	add_child(arena)
	for n: String in ["Player", "HUD"]:
		var node: Node = arena.get_node_or_null(n)
		if node != null:
			node.queue_free()
	if detail:
		_walk(arena)
	if decals != "":
		# #965: the decals are placed here until the level lane adds an l1_decals.gd node to the arena scene
		var d := Node3D.new()
		d.set_script(L1Decals)
		d.set("arena", decals)
		d.name = "Decals"
		arena.add_child(d)


func _walk(n: Node) -> void:
	if n is CSGShape3D and "material" in n:
		var m: Material = n.get("material")
		if m is ShaderMaterial and not _done.has(m):
			_done[m] = true
			var sp: String = (m as ShaderMaterial).shader.resource_path if (m as ShaderMaterial).shader != null else ""
			if sp.ends_with("cistern_surface.gdshader"):
				L1Detail.apply_cistern_greybox(m)
			elif sp.ends_with("windmill_surface.gdshader"):
				L1Detail.apply_windmill_greybox(m)
	for c: Node in n.get_children():
		_walk(c)
