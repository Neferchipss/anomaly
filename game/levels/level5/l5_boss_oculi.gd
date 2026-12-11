class_name L5BossOculi
extends Node3D
## The boss hall's two ceiling oculi (#1115, D-004 "Scale and presentation"): through each, a vast
## machine grinds slowly past (gear teeth, chain, piston heads), never seen whole. Greybox stand-in
## for the modelled machine (#1116). Scenery only: no collision, no lights; the ceiling lids that
## keep the player in belong to the stage.
##
## Each child of this node is one oculus: its origin is the centre of the opening on the ceiling's
## underside. Everything repeats every `PERIOD_S`; `set_time(t)` gives a deterministic pose.

const PERIOD_S := 48.0
const OPENING_R := 3.5
## The dark well above the ceiling. Moving parts are longer than it is wide, so their ends never show.
const WELL_R := 8.0

# Chain: links alternate flat / upright, so the pattern repeats every two links.
const CHAIN_REPEAT_M := 4.8
const CHAIN_STEPS := 5          # repeats per period: 0.5 m/s
const GEAR_TEETH := 28
const GEAR_TIP_R := 10.5
const GEAR_STEPS := 8           # teeth per period: about 0.4 m/s at the rim
const PISTON_PITCH_M := 4.4
const PISTON_STEPS := 3         # pitches per period: 0.28 m/s
const PISTON_BOBS := 3          # strokes per period
const PISTON_STROKE_M := 0.6    # half stroke
const PISTON_Y := 4.9

# Zone 5 wreck colours (art bible): maroon-brown iron, a faint crimson rim.
const IRON := Color("#2c191a")
const IRON_DARK := Color("#1f1214")
const IRON_LIGHT := Color("#3f241e")
const RIM := Color("#793d3d")
const GLOW := Color("#743736")

const SHADER_CODE := "
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, CULL;
uniform vec3 base : source_color;
uniform vec3 rim : source_color;
uniform float rim_strength = 0.6;
varying vec3 world_n;
void vertex() {
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	// Three flat bands: faces turned down to the hall are lit, the sides carry the crimson bounce.
	float down = -world_n.y;
	vec3 col = base;
	if (down < 0.5) {
		col = mix(base * 0.55, rim, rim_strength * 0.45);
	}
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	ALBEDO = mix(col, rim, step(0.35, edge) * rim_strength);
}
"

var _time: float = 0.0
var _gears: Array[Node3D] = []
var _chains: Array[Node3D] = []
var _pistons: Array[Node3D] = []
var _materials := {}


func _ready() -> void:
	var built: int = 0
	for oculus: Node in get_children():
		if oculus is Node3D:
			# Each next machine runs at a different angle, so the two views never match.
			_build(oculus as Node3D, built * PI * 0.6)
			built += 1
	set_time(_time)


func _process(delta: float) -> void:
	set_time(_time + delta)


## Deterministic pose for tests and proof shots.
func set_time(t: float) -> void:
	_time = t
	var u: float = fposmod(t, PERIOD_S) / PERIOD_S
	var chain_x: float = fposmod(u * CHAIN_STEPS, 1.0) * CHAIN_REPEAT_M
	for c: Node3D in _chains:
		c.position.x = chain_x
	var turn: float = fposmod(u * GEAR_STEPS, 1.0) * TAU / GEAR_TEETH
	for g: Node3D in _gears:
		g.rotation.y = turn
	var shift: float = fposmod(u * PISTON_STEPS, 1.0) * PISTON_PITCH_M
	for p: Node3D in _pistons:
		# The stroke depends on where the head is, so the row wraps without a jump.
		p.position.x = float(p.get_meta(&"slot_x")) - shift
		p.position.y = PISTON_Y + PISTON_STROKE_M * sin(TAU * PISTON_BOBS * u + p.position.x * 0.7)


# --- building ------------------------------------------------------------------------------------

func _build(oculus: Node3D, heading: float) -> void:
	_build_frame(oculus)
	var machine := Node3D.new()
	machine.name = "Machine"
	machine.rotation.y = heading
	oculus.add_child(machine)
	_chains.append(_part(machine, "Chain", _chain_mesh(), IRON_LIGHT, Vector3(0.0, 2.0, -1.9)))
	_gears.append(_part(machine, "Gear", _gear_mesh(), IRON, Vector3(0.0, 3.4, GEAR_TIP_R + 0.2)))
	var head: ArrayMesh = _piston_mesh()
	for i: int in range(-2, 4):
		var piston: MeshInstance3D = _part(machine, "Piston_%d" % (i + 2), head, IRON, Vector3(0.0, PISTON_Y, -0.4))
		piston.set_meta(&"slot_x", float(i) * PISTON_PITCH_M)
		_pistons.append(piston)


## The steel collar round the opening, and the closed well with its dim glow and static girders.
func _build_frame(oculus: Node3D) -> void:
	var collar := SurfaceTool.new()
	var lip := SurfaceTool.new()
	var seg: int = 24
	for i: int in range(seg):
		var a: float = TAU * float(i) / float(seg)
		var turn := Basis(Vector3.UP, -a)
		_box(collar, Vector3(1.0, 0.3, TAU * 4.1 / seg + 0.05), Transform3D(turn, turn * Vector3(OPENING_R + 0.55, -0.12, 0.0)))
		_box(lip, Vector3(0.14, 0.1, TAU * 3.6 / seg + 0.02), Transform3D(turn, turn * Vector3(OPENING_R + 0.02, -0.24, 0.0)))
		if i % 3 == 0:
			_box(collar, Vector3(0.35, 0.2, 0.35), Transform3D(turn, turn * Vector3(OPENING_R + 0.6, -0.34, 0.0)))
	_part(oculus, "Collar", collar.commit(), IRON_DARK, Vector3.ZERO)
	_part(oculus, "Lip", lip.commit(), RIM, Vector3.ZERO)
	var well := CylinderMesh.new()
	well.top_radius = WELL_R
	well.bottom_radius = WELL_R
	well.height = 7.0
	well.radial_segments = 32
	well.rings = 0
	well.cap_bottom = false
	# Seen from inside, so front faces are culled.
	var back: MeshInstance3D = _part(oculus, "Well", well, IRON_DARK, Vector3(0.0, 4.5, 0.0))
	back.material_override = _material(IRON_DARK, true)
	var glow := PlaneMesh.new()
	glow.size = Vector2(WELL_R * 2.0, WELL_R * 2.0)
	glow.orientation = PlaneMesh.FACE_Y
	glow.flip_faces = true
	var sheet: MeshInstance3D = _part(oculus, "Glow", glow, GLOW, Vector3(0.0, 7.6, 0.0))
	sheet.material_override = _material(GLOW, false, 0.0)
	var girders := SurfaceTool.new()
	for x: float in [-3.8, 0.9, 5.2]:
		_box(girders, Vector3(0.7, 0.5, WELL_R * 2.0), Transform3D(Basis(Vector3.UP, 0.25), Vector3(x, 7.1, 0.0)))
	_box(girders, Vector3(WELL_R * 2.0, 0.5, 0.9), Transform3D(Basis.IDENTITY, Vector3(0.0, 6.7, 2.6)))
	_part(oculus, "Girders", girders.commit(), IRON_DARK, Vector3.ZERO)


## One long run of links along X, longer than the well is wide.
func _chain_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	for i: int in range(-3, 3):
		var x: float = float(i) * CHAIN_REPEAT_M
		# Flat link: an open rectangle seen from below.
		for z: float in [-0.65, 0.65]:
			_box(st, Vector3(2.9, 0.45, 0.4), Transform3D(Basis.IDENTITY, Vector3(x, 0.0, z)))
		for end: float in [-1.3, 1.3]:
			_box(st, Vector3(0.45, 0.45, 1.7), Transform3D(Basis.IDENTITY, Vector3(x + end, 0.0, 0.0)))
		# Upright link threading it to the next one.
		_box(st, Vector3(2.9, 1.2, 0.42), Transform3D(Basis.IDENTITY, Vector3(x + CHAIN_REPEAT_M * 0.5, 0.0, 0.0)))
	return st.commit()


## A gear far wider than the opening: only its rim and teeth ever cross it.
func _gear_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	for i: int in range(GEAR_TEETH):
		var a: float = TAU * float(i) / float(GEAR_TEETH)
		var turn := Basis(Vector3.UP, -a)
		var pitch: float = TAU * GEAR_TIP_R / GEAR_TEETH
		_box(st, Vector3(1.5, 0.9, pitch * 0.55), Transform3D(turn, turn * Vector3(GEAR_TIP_R - 0.75, 0.0, 0.0)))
		_box(st, Vector3(1.6, 0.7, pitch), Transform3D(turn, turn * Vector3(GEAR_TIP_R - 2.2, 0.0, 0.0)))
		_box(st, Vector3(0.4, 0.3, 0.4), Transform3D(turn, turn * Vector3(GEAR_TIP_R - 2.2, -0.45, 0.0)))
	return st.commit()


## A piston head seen from below: a thick disc, a stepped hub, cross ribs and the shaft above.
func _piston_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	_cylinder(st, 1.5, 0.9, Vector3.ZERO)
	_cylinder(st, 0.65, 0.35, Vector3(0.0, -0.6, 0.0))
	_cylinder(st, 0.45, 3.0, Vector3(0.0, 1.8, 0.0))
	for a: float in [0.0, PI * 0.5]:
		_box(st, Vector3(2.7, 0.18, 0.25), Transform3D(Basis(Vector3.UP, a), Vector3(0.0, -0.52, 0.0)))
	return st.commit()


func _box(st: SurfaceTool, size: Vector3, xf: Transform3D) -> void:
	var box := BoxMesh.new()
	box.size = size
	st.append_from(box, 0, xf)


func _cylinder(st: SurfaceTool, radius: float, height: float, at: Vector3) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 16
	cyl.rings = 0
	st.append_from(cyl, 0, Transform3D(Basis.IDENTITY, at))


func _part(parent: Node3D, part_name: String, mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.position = at
	mi.material_override = _material(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _material(color: Color, inside: bool = false, rim_strength: float = 0.6) -> ShaderMaterial:
	var key: String = "%s %s %s" % [color.to_html(), inside, rim_strength]
	if not _materials.has(key):
		var shader := Shader.new()
		shader.code = SHADER_CODE.replace("CULL", "cull_front" if inside else "cull_back")
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter(&"base", color)
		mat.set_shader_parameter(&"rim", RIM)
		# The well's wall stays plain dark: no crimson bounce on it.
		mat.set_shader_parameter(&"rim_strength", 0.15 if inside else rim_strength)
		_materials[key] = mat
	return _materials[key]
