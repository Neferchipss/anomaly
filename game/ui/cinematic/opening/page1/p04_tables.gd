extends "res://ui/cinematic/opening/page1/opening_panel.gd"
## Panel 4: tables in a row into the dark behind glass, a hunched shape on each (the Jackal
## Pouncer's own model). Pair by pair, from the far end towards us, their bottles light up amber.

const GLB := "res://art/enemies/jackal_pouncer/jackal_pouncer_rigged_runtime.glb"
const GLB_LOADER := preload("res://art/weapons/glb_loader.gd")
const POUNCER_VISUAL := preload("res://enemies/jackal_pouncer/jackal_pouncer_visual.gd")
const COUNT := 7
const SPACING := 2.4
const FIRST_LIT := 0.7
const LIT_STEP := 0.62
const EYE := Vector3(2.5, 2.9, 2.9)
const AIM := Vector3(-0.1, 0.9, -3.6)

var _bottles: Array = []
var _lamps: Array[OmniLight3D] = []
var _dark_glass: Material
var _lit_glass: Material


func _build() -> void:
	length_s = 5.5
	_cam_base = look(EYE, AIM)
	shot.fov = 48.0
	_dark_glass = comic(Color("34363c"), false, 1.0)
	_lit_glass = flat(AMBER)
	_bottles.clear()
	_lamps.clear()
	box(self, Vector3(16, 0.2, 30), comic(Color("5a5a62")), Vector3(0, -0.1, -10))
	for i: int in COUNT:
		_build_table(Vector3(0.0, 0.0, -i * SPACING), i)
	# The rusty ribs of the machine, arching over the row.
	var rust := comic(Color("6e4434"))
	for i: int in 6:
		torus(self, 4.4, 4.75, rust, Vector3(-0.3, 0.6, -2.0 - i * 3.2), Vector3(90, 0, 0))
	spot(self, Vector3(-6.0, 7.0, 2.0), Vector3(0.2, 0.0, -6.0), Color("9fb6cc"), 1.5, 40.0, 26.0)
	# Cold light from the far side: it edges the hunched shapes and pools on the floor behind them.
	spot(self, Vector3(-5.0, 5.0, -15.0), Vector3(0.2, 0.6, -4.0), Color("b9d2e6"), 2.0, 38.0, 26.0)
	spot(self, Vector3(1.0, 7.5, -3.0), Vector3(0.0, 0.0, -4.0), Color("8296ac"), 1.4, 46.0, 18.0)
	_build_window()


func _build_table(at: Vector3, index: int) -> void:
	var table := node(self, at, "Table%d" % index)
	var steel := comic(Color("8b9094"), true, 0.8)
	box(table, Vector3(1.9, 0.1, 1.25), steel, Vector3(0, 0.85, 0))
	for x: float in [-0.82, 0.82]:
		for z: float in [-0.5, 0.5]:
			box(table, Vector3(0.09, 0.85, 0.09), steel, Vector3(x, 0.42, z))
	var model := GLB_LOADER.new()
	model.glb_path = GLB
	model.disable_shadows = false
	table.add_child(model)
	model.position = Vector3(0, 0.9, 0)
	model.rotation_degrees = Vector3(0, 90.0 + (index % 3 - 1) * 9.0, 0)
	model.scale = Vector3.ONE * 1.12
	var animation := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation != null and animation.has_animation(&"pounce"):
		animation.play(&"pounce")
		animation.seek(0.55 + (index % 2) * 0.1, true)
		animation.pause()
	var pair: Array[MeshInstance3D] = []
	var source := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var parts: Dictionary = POUNCER_VISUAL._split_parts(source.mesh)
	source.mesh = parts["body"]
	source.material_override = comic(Color("2e282b"), false, 0.6)
	for part: String in ["bottle_l", "bottle_r"]:
		var bottle := MeshInstance3D.new()
		bottle.mesh = parts[part]
		bottle.skin = source.skin
		bottle.skeleton = source.skeleton
		bottle.transform = source.transform
		bottle.material_override = _dark_glass
		source.get_parent().add_child(bottle)
		pair.append(bottle)
	_bottles.append(pair)
	_lamps.append(omni(table, Vector3(0.0, 2.25, 0.25), AMBER, 0.0, 2.3))


func _build_window() -> void:
	var frame := node(self, Vector3.ZERO, "Window")
	frame.transform = _cam_base
	var half_h := tan(deg_to_rad(24.0)) * 1.4
	var half_w := half_h * 16.0 / 9.0
	var iron := flat(Color("050406"))
	box(frame, Vector3(3.2, 0.13, 0.02), iron, Vector3(0, half_h - 0.01, -1.4))
	box(frame, Vector3(3.2, 0.13, 0.02), iron, Vector3(0, -half_h + 0.01, -1.4))
	for x: float in [-half_w, -half_w * 0.66, half_w * 0.56, half_w]:
		box(frame, Vector3(0.055, 2.0, 0.02), iron, Vector3(x, 0, -1.4))
		box(frame, Vector3(0.005, 2.0, 0.022), flat(Color("5d6670")), Vector3(x + 0.03, 0, -1.399))
	var glare := flat(Color(0.75, 0.85, 0.95, 0.025))
	box(frame, Vector3(0.2, 2.2, 0.001), glare, Vector3(0.1, 0, -1.37), Vector3(0, 0, -34))
	box(frame, Vector3(0.05, 2.2, 0.001), glare, Vector3(0.36, 0, -1.37), Vector3(0, 0, -34))


## When the bottles on table `index` (0 is nearest) light up.
func lit_at(index: int) -> float:
	return FIRST_LIT + (COUNT - 1 - index) * LIT_STEP


func _camera_at(time: float) -> Transform3D:
	var u := ease_io(0.0, length_s, time)
	return look(EYE.lerp(EYE + Vector3(-0.35, -0.3, -0.7), u), AIM.lerp(AIM + Vector3(-0.1, 0.0, 1.0), u))


func _pose(time: float) -> void:
	for i: int in COUNT:
		var since := time - lit_at(i)
		for bottle: MeshInstance3D in _bottles[i]:
			bottle.material_override = _lit_glass if since >= 0.0 else _dark_glass
		# A hard flare as the pair catches, then a steady glow.
		_lamps[i].light_energy = 0.0 if since < 0.0 else 1.3 + 2.2 * maxf(0.0, 1.0 - since * 3.0)
