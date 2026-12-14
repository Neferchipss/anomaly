extends "res://levels/cinematics/film/s05_shot.gd"
## The inside of the heart, shared by s03 and s08b: the Level 5 boss hall stripped to its walls and dressing,
## the Core on its plinth, amber veins up the walls and the lights the two shots drive.

const HALL := preload("res://levels/level5/l5_boss_heart.tscn")
const CORE := preload("res://art/enemies/boss/boss_core_rigged_runtime.glb")
const KEEP: Array[String] = ["Geometry", "BakedMeshes", "AnchorGirder", "Decals", "HallDressing", "Oculi"]
const CORE_SCALE := 1.16
const CORE_AT := Vector3(0.0, 1.5, 0.0)
const VEINS := 20
const VEIN_R := 21.7
const VEIN_TOP := 6.4
const UPPER_R := 27.6
const UPPER_TOP := 20.0

## The Core's glowing surfaces (iris and vents) and its painted shell.
var heart_glow: StandardMaterial3D
var vein_glow: StandardMaterial3D
var core_root: Node3D
## The Core's painted shell materials, and the ball of Amber inside its petals (hidden until the heart beats).
var shells: Array[ShaderMaterial] = []
var heart_ball: MeshInstance3D
## The petals and iris that close over it.
var frame: MeshInstance3D
## Unshadowed: the front-high key that gives the hall its bands, and the rim from behind the Core.
var key_sun: DirectionalLight3D
var rim_sun: DirectionalLight3D
var _low: Array[MeshInstance3D] = []
var _high: Array[MeshInstance3D] = []


func _build() -> void:
	Kit.environment(self, Color.BLACK, Color.BLACK, Color("4a2a3a"), 0.0, Color.BLACK, 0.0)
	_add_hall()
	_add_core()
	key_sun = Kit.sun(self, Vector3(-38.0, 50.0, 0.0), Kit.AMBER_HOT, 0.0, false)
	rim_sun = Kit.sun(self, Vector3(-20.0, 165.0, 0.0), Kit.AMBER, 0.0, false)
	vein_glow = Kit.glow(Kit.AMBER_HOT, 1.0)
	for i: int in VEINS:
		var a: float = TAU * (i + 0.5) / VEINS
		for upper: bool in [false, true]:
			var box := BoxMesh.new()
			box.size = Vector3(0.22 if upper else 0.3, 1.0, 0.12)
			var r: float = UPPER_R if upper else VEIN_R
			var vein: MeshInstance3D = Kit.mesh(self, box, vein_glow, Vector3(sin(a) * r, 0.0, cos(a) * r))
			vein.rotation.y = a
			(_high if upper else _low).append(vein)


## 0..1 up the lower wall, then 1..2 up the upper one. Each vein runs a little ahead or behind.
func climb(amount: float) -> void:
	for i: int in _low.size():
		var lag: float = 0.22 * absf(sin(i * 2.7))
		_grow(_low[i], 0.0, VEIN_TOP, clampf(amount * (1.0 + lag) - lag, 0.0, 1.0))
		_grow(_high[i], VEIN_TOP + 0.6, UPPER_TOP, clampf((amount - 1.0) * (1.0 + lag) - lag, 0.0, 1.0))


func _grow(vein: MeshInstance3D, from: float, to: float, k: float) -> void:
	vein.visible = k > 0.005
	var height: float = maxf(0.01, (to - from) * k)
	vein.scale = Vector3(1.0, height, 1.0)
	vein.position.y = from + height * 0.5


func _add_hall() -> void:
	var hall := HALL.instantiate() as Node3D
	for child: Node in hall.get_children():
		if not KEEP.has(String(child.name)):
			hall.remove_child(child)
			child.free()
	hall.set_script(null)
	add_child(hall)
	# Flat self-lit markers (the plinth disc, painted rings) would glow through the dark.
	var dark := Kit.comic(Color("241a1c"))
	for node: Node in hall.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if piece.mesh == null:
			continue
		for i: int in piece.mesh.get_surface_count():
			var mat := piece.get_active_material(i) as StandardMaterial3D
			if mat != null and (mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or mat.emission_enabled):
				piece.set_surface_override_material(i, dark)
				piece.material_override = null if piece.material_override == null else dark


func _add_core() -> void:
	core_root = Node3D.new()
	core_root.position = CORE_AT
	add_child(core_root)
	var model := CORE.instantiate() as Node3D
	model.scale = Vector3.ONE * CORE_SCALE
	core_root.add_child(model)
	for player: Node in model.find_children("*", "AnimationPlayer", true, false):
		player.process_mode = Node.PROCESS_MODE_DISABLED
	heart_glow = Kit.glow(Kit.AMBER_HOT, 0.0)
	var painted: Dictionary = {}
	heart_ball = Kit.ball(core_root, 2.2, heart_glow, Vector3(0.0, 5.5, 0.0))
	heart_ball.visible = false
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if String(piece.name) == "frame":
			frame = piece
		for i: int in piece.mesh.get_surface_count():
			var source := piece.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null:
				continue
			if source.resource_name.contains("glow") or String(piece.name) == "iris":
				piece.set_surface_override_material(i, heart_glow)
				continue
			if not painted.has(source):
				var shell := Kit.comic(Color.WHITE if source.albedo_texture != null else source.albedo_color)
				if source.albedo_texture != null:
					shell.set_shader_parameter(&"albedo_texture", source.albedo_texture)
				painted[source] = shell
				shells.append(shell)
			piece.set_surface_override_material(i, painted[source])
