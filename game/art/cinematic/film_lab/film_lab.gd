extends Node3D
## The opening film's laboratory as a film set (#2195): a long ward of covered beds running to a huge
## window with the machine's heart behind it. Built from the pieces in `art/cinematic/lab/` (instanced,
## never edited) re-surfaced with `film_surface.gdshader`, plus code-built hall, window, cables, steam and
## dust. Set `heart_glow` (0 dark to 1 lit); pick a shot with `use_camera(&"CamBed" | &"CamRow" | &"CamWindow")`.

const LAB := "res://art/cinematic/lab/"
const SURFACE := preload("res://art/cinematic/film_lab/film_surface.gdshader")
const CORE_PATH := "res://art/enemies/boss/core.glb"
const STEEL_TEX := "res://art/env/level5/textures/l5_trim_industrial_steel.png"
const BRICK_TEX := "res://art/env/level5/textures/l5_trim_furnace_brick.png"
const TIN_TEX := "res://art/env/level3/textures/l3_trim_tin_wood.png"
const GROUND_TEX := "res://art/env/level5/textures/l5_ground.png"

const BED_COUNT := 22
const BED_STEP := 1.45
const HALL_HALF_W := 4.6
const WINDOW_Z := -33.0
const HEART_Z := -41.0
const AMBER := Color(1.0, 0.56, 0.10)
const COLD := Color(0.36, 0.52, 0.62)

## 0 = the heart is dark, 1 = it burns amber and lights the room.
@export_range(0.0, 1.0) var heart_glow: float = 0.0:
	set(value):
		heart_glow = clampf(value, 0.0, 1.0)
		_apply_glow()
## The camera that is current when the scene starts.
@export var start_camera: StringName = &"CamBed"
## Heart beats per second while it glows.
@export var beat_hz: float = 0.9

var _materials: Dictionary = {}
var _noise: ImageTexture
var _rng := RandomNumberGenerator.new()
var _time: float = 0.0
var _lamp_pivot: Node3D
var _cables: Array[Dictionary] = []
var _heart_mats: Array[StandardMaterial3D] = []
var _lids: Array[Node3D] = []
var _seam_mat: StandardMaterial3D
var _heart_lights: Array[Dictionary] = []
var _rim_light: DirectionalLight3D


func _ready() -> void:
	_rng.seed = 2195
	_noise = _make_noise()
	_build_hall()
	_build_window()
	_build_heart()
	_build_beds()
	_build_dressing()
	_build_cables()
	_build_lamp()
	_build_lights()
	_build_air()
	_apply_glow()
	# A film script or a proof rig that already has its own camera keeps it.
	var current := get_viewport().get_camera_3d()
	if current == null or is_ancestor_of(current):
		use_camera(start_camera)


func _process(delta: float) -> void:
	_time += delta
	if _lamp_pivot != null:
		_lamp_pivot.rotation = Vector3(sin(_time * 1.13) * 0.022, 0.0, sin(_time * 1.57 + 0.8) * 0.035)
	for c: Dictionary in _cables:
		var node: Node3D = c["node"]
		var angle: float = sin(_time * c["speed"] + c["phase"]) * c["swing"]
		node.basis = Basis(c["axis"], angle)
	if heart_glow > 0.0:
		_apply_glow()


## Makes the named camera current.
func use_camera(mark: StringName) -> void:
	var cam := get_node_or_null(NodePath(mark)) as Camera3D
	if cam != null:
		cam.make_current()


# ------------------------------------------------------------------------------------------- surfaces
func _make_noise() -> ImageTexture:
	const N := 512
	var layers: Array[Image] = []
	for setup: Vector2 in [Vector2(0.012, 11), Vector2(0.035, 29)]:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = setup.x
		fn.seed = int(setup.y)
		fn.fractal_octaves = 5
		layers.append(fn.get_seamless_image(N, N))
	var scratches := Image.create(N, N, false, Image.FORMAT_L8)
	for i in 240:
		var p := Vector2(_rng.randf() * N, _rng.randf() * N)
		var dir := Vector2.from_angle(_rng.randf_range(-0.5, 0.5) + (PI * 0.5 if i % 4 == 0 else 0.35))
		var length := _rng.randi_range(8, 90)
		var bright := _rng.randf_range(0.25, 1.0)
		for k in length:
			var q := p + dir * float(k)
			var v := bright * sin(PI * float(k) / float(length))
			scratches.set_pixel(posmod(int(q.x), N), posmod(int(q.y), N), Color(v, v, v))
	var out := Image.create(N, N, false, Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			out.set_pixel(x, y, Color(layers[0].get_pixel(x, y).r, layers[1].get_pixel(x, y).r,
				scratches.get_pixel(x, y).r))
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


## Named surfaces; keys are also the lab pieces' material names.
func _surface(key: String) -> ShaderMaterial:
	if _materials.has(key):
		return _materials[key]
	var p: Dictionary = {}
	match key:
		"lab_steel":
			p = {c = Color(0.36, 0.38, 0.38), rust = 0.38, metal = 0.65, rough = 0.38, scratch = 0.7, grime = 0.5}
		"lab_steel_dark", "lab_rec_body", "lab_drum", "lab_lamp_paint":
			p = {c = Color(0.16, 0.20, 0.19), rust = 0.45, metal = 0.5, rough = 0.45, scratch = 0.6, grime = 0.6}
		"lab_sheet", "lab_tag", "lab_paper":
			p = {c = Color(0.47, 0.45, 0.39), rust = 0.0, metal = 0.0, rough = 0.93, scratch = 0.0, grime = 0.42,
				drip = 0.3, stain = 0.35, bump = 0.006, bump_scale = 1.6, tile = 0.1}
		"lab_skin":
			p = {c = Color(0.36, 0.27, 0.22), rust = 0.0, metal = 0.0, rough = 0.5, scratch = 0.0, grime = 0.45,
				drip = 0.0, stain = 0.35, bump = 0.002, bump_scale = 9.0, tile = 0.05}
		"lab_mattress":
			p = {c = Color(0.27, 0.26, 0.21), rust = 0.0, metal = 0.0, rough = 0.9, scratch = 0.0, stain = 1.0,
				grime = 0.8, bump = 0.015}
		"lab_strap", "lab_wood", "lab_tape":
			p = {c = Color(0.17, 0.10, 0.05), rust = 0.0, metal = 0.0, rough = 0.6, scratch = 0.5, grime = 0.6}
		"lab_black", "lab_rubber", "lab_cable", "lab_pen", "cable":
			p = {c = Color(0.035, 0.030, 0.030), rust = 0.15, metal = 0.2, rough = 0.38, scratch = 0.25, grime = 0.3}
		"rib":
			p = {c = Color(0.17, 0.09, 0.07), rust = 0.62, metal = 0.45, rough = 0.5, scratch = 0.5, grime = 0.55,
				drip = 0.8, bump = 0.016, tex = STEEL_TEX, band = Vector2(0.565, 0.175), scale = 0.55, mix = 0.55}
		"wall":
			p = {c = Color(0.13, 0.15, 0.15), rust = 0.48, metal = 0.35, rough = 0.55, scratch = 0.4, grime = 0.7,
				drip = 1.0, tex = STEEL_TEX, band = Vector2(0.0, 0.245), scale = 0.42, mix = 0.85}
		"wall_tin":
			p = {c = Color(0.12, 0.10, 0.09), rust = 0.55, metal = 0.35, rough = 0.55, scratch = 0.35, grime = 0.7,
				drip = 1.0, tex = TIN_TEX, band = Vector2(0.815, 0.175), scale = 0.5, mix = 0.45, mean = 0.22}
		"floor_a", "floor_b":
			p = {c = Color(0.19, 0.20, 0.18) if key == "floor_a" else Color(0.11, 0.12, 0.12), rust = 0.28,
				metal = 0.0, rough = 0.52, scratch = 0.35, grime = 0.85, drip = 0.0, stain = 0.9, tex = GROUND_TEX,
				scale = 0.22, mix = 0.45, mean = 0.14}
		"lab_amber":
			p = {c = Color(0.07, 0.05, 0.02), rust = 0.0, metal = 0.3, rough = 0.1, scratch = 0.0, grime = 0.5}
		"under":
			p = {c = Color(0.07, 0.06, 0.05), rust = 0.3, metal = 0.0, rough = 0.6, grime = 0.8}
		"brick":
			p = {c = Color(0.12, 0.09, 0.08), rust = 0.25, metal = 0.1, rough = 0.8, grime = 0.6, tex = BRICK_TEX,
				scale = 0.3, mix = 0.8, mean = 0.12}
		"rivet":
			p = {c = Color(0.26, 0.20, 0.15), rust = 0.45, metal = 0.7, rough = 0.35, grime = 0.3}
		"heart":
			p = {c = Color(0.11, 0.07, 0.06), rust = 0.5, metal = 0.6, rough = 0.4, scratch = 0.5, grime = 0.5,
				tex = STEEL_TEX, band = Vector2(0.565, 0.175), scale = 0.4, mix = 0.5, bump = 0.03}
		_:
			p = {c = Color(0.17, 0.15, 0.13), rust = 0.45, metal = 0.4, rough = 0.5, scratch = 0.4, grime = 0.6}
	var m := ShaderMaterial.new()
	m.shader = SURFACE
	m.resource_name = key
	m.set_shader_parameter("noise_tex", _noise)
	m.set_shader_parameter("base_color", p["c"])
	var names := {"rust": "rust_amount", "metal": "metal", "rough": "rough", "scratch": "scratch_amount",
		"grime": "grime_amount", "drip": "drip_amount", "stain": "stain_amount", "bump": "bump",
		"bump_scale": "bump_scale", "tile": "tile_variation", "scale": "detail_scale", "band": "detail_band",
		"mix": "detail_strength", "mean": "detail_mean"}
	for k: String in names:
		if p.has(k):
			m.set_shader_parameter(names[k], p[k])
	if p.has("tex"):
		m.set_shader_parameter("detail_tex", load(p["tex"]))
	m.set_shader_parameter("rim_strength", 0.55)
	m.set_shader_parameter("film_rim_color", COLD)
	_materials[key] = m
	return m


## Instances one lab piece and re-surfaces it; its comic ink hull is dropped.
func _piece(piece: String, xform: Transform3D, parent: Node3D = null) -> Node3D:
	var node := (load(LAB + "lab_%s.tscn" % piece) as PackedScene).instantiate() as Node3D
	node.transform = xform
	(parent if parent != null else self as Node3D).add_child(node)
	for hull: Node in node.find_children(InkHull.HULL_NAME, "MultiMeshInstance3D", true, false):
		hull.free()
	for found: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mi := found as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			var key: String = src.resource_name if src != null else ""
			if key in ["lab_vein", "lab_bulb", "lab_coat"]:
				continue
			if key in ["lab_glass", "lab_pane", "lab_vial"]:
				mi.set_surface_override_material(s, _clear_glass())
				continue
			mi.set_surface_override_material(s, _surface(key))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return node


## Lit glass: the comic set's flat unshaded panes would shine in the dark.
func _clear_glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.20, 0.27, 0.27, 0.16)
	m.roughness = 0.08
	m.metallic = 0.4
	return m


# ------------------------------------------------------------------------------------------- geometry
func _mesh(mesh: Mesh, key: String, xform: Transform3D, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _surface(key)
	mi.transform = xform
	(parent if parent != null else self as Node3D).add_child(mi)
	return mi


func _box(size: Vector3, pos: Vector3, key: String, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(mesh, key, Transform3D(Basis.from_euler(rot), pos))


func _multi(mesh: Mesh, key: String, xforms: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _surface(key)
	add_child(node)


func _rivet_mesh(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 1.3
	m.radial_segments = 8
	m.rings = 4
	return m


## A round tube along `pts`.
func _tube_mesh(pts: PackedVector3Array, radius: float, sides: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := Vector3.ZERO
	for i in pts.size():
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if i == 0:
			u = d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
		u = (u - d * u.dot(d)).normalized()
		var v := d.cross(u)
		for k in sides:
			var a := TAU * float(k) / float(sides)
			var n := u * cos(a) + v * sin(a)
			st.set_normal(n)
			st.add_vertex(pts[i] + n * radius)
	for i in pts.size() - 1:
		for k in sides:
			var a := i * sides + k
			var b := i * sides + (k + 1) % sides
			for idx: int in [a, a + sides, b, b, a + sides, b + sides]:
				st.add_index(idx)
	return st.commit()


func _build_hall() -> void:
	var z_near := 5.0
	var length := z_near - WINDOW_Z
	var mid := (z_near + WINDOW_Z) * 0.5
	_box(Vector3(HALL_HALF_W * 2.0 + 1.0, 0.1, length), Vector3(0, -0.09, mid), "under")
	# Cracked tiles, each sitting a little wrong.
	var tiles: Array[Array] = [[], []]
	var cols := int(HALL_HALF_W * 2.0 / 0.6)
	for i in cols:
		for j in int(length / 0.6):
			if _rng.randf() < 0.025:
				continue
			var pos := Vector3(-HALL_HALF_W + 0.3 + i * 0.6, -0.03 + _rng.randf_range(-0.004, 0.004),
				z_near - 0.3 - j * 0.6)
			var tilt := 0.035 if _rng.randf() < 0.06 else 0.004
			var rot := Vector3(_rng.randf_range(-tilt, tilt), _rng.randf_range(-0.008, 0.008), _rng.randf_range(-tilt, tilt))
			tiles[(i + j) % 2].append(Transform3D(Basis.from_euler(rot), pos))
	var tile := BoxMesh.new()
	tile.size = Vector3(0.58, 0.05, 0.58)
	for t in 2:
		var typed: Array[Transform3D] = []
		typed.assign(tiles[t])
		_multi(tile, "floor_a" if t == 0 else "floor_b", typed)
	# Walls of bolted plates, each proud of its neighbour by a different amount.
	var rivets: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.1, 8.0, length), Vector3(side * (HALL_HALF_W + 0.25), 4.0, mid), "under")
		var z := z_near - 0.7
		while z > WINDOW_Z:
			var y := 0.0
			var row := 0
			while y < 6.0:
				var h := 1.18
				var x := side * (HALL_HALF_W + _rng.randf_range(0.0, 0.09))
				_box(Vector3(0.08, h - 0.04, 1.37), Vector3(x, y + h * 0.5, z), "wall_tin" if row == 1 else "wall")
				for dz: float in [-0.6, -0.2, 0.2, 0.6]:
					for dy: float in [0.08, h - 0.1]:
						rivets.append(Transform3D(Basis(Vector3.FORWARD, side * PI * 0.5),
							Vector3(x - side * 0.045, y + dy, z + dz)))
				y += h
				row += 1
			z -= 1.4
	# Ribs: up each wall and arching over the ward.
	var zr := 2.9
	while zr > WINDOW_Z + 1.0:
		for side: float in [-1.0, 1.0]:
			var path := PackedVector3Array()
			for pt: Vector2 in [Vector2(0.14, 0.0), Vector2(0.16, 1.6), Vector2(0.22, 3.2), Vector2(0.45, 4.5),
					Vector2(1.0, 5.45), Vector2(1.9, 6.05), Vector2(3.1, 6.42), Vector2(4.65, 6.55)]:
				path.append(Vector3(side * (HALL_HALF_W - pt.x), pt.y, zr))
			for i in path.size() - 1:
				var a := path[i]
				var b := path[i + 1]
				var d := b - a
				var basis := Basis(Vector3.BACK, atan2(-d.x, d.y))
				var centre := (a + b) * 0.5
				_box(Vector3(0.16, d.length() + 0.08, 0.22), centre, "rib", basis.get_euler())
				for off: float in [-0.14, 0.14]:
					_box(Vector3(0.24, d.length() + 0.09, 0.05), centre + Vector3(0, 0, off), "rib", basis.get_euler())
				for t: float in [0.2, 0.5, 0.8]:
					for off: float in [-0.175, 0.175]:
						var at := a.lerp(b, t) + basis.x * 0.07 * signf(off)
						rivets.append(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * signf(off)), at + Vector3(0, 0, off)))
			_box(Vector3(0.45, 0.22, 0.55), Vector3(side * (HALL_HALF_W - 0.16), 0.1, zr), "rib")
		zr -= 2.9
	_multi(_rivet_mesh(0.028), "rivet", rivets)
	_box(Vector3(HALL_HALF_W * 2.0 + 0.6, 0.1, length), Vector3(0, 6.85, mid), "wall")
	for side: float in [-1.0, 1.0]:
		for y: float in [0.45, 2.55]:
			var pipe := PackedVector3Array([Vector3(side * (HALL_HALF_W - 0.2), y, z_near),
				Vector3(side * (HALL_HALF_W - 0.2), y, WINDOW_Z)])
			_mesh(_tube_mesh(pipe, 0.085 if y < 1.0 else 0.13, 12), "rib", Transform3D.IDENTITY)
	# Behind the camera, so the near end is closed too.
	_box(Vector3(HALL_HALF_W * 2.0, 7.0, 0.2), Vector3(0, 3.5, z_near), "wall")


func _build_window() -> void:
	var z := WINDOW_Z
	var half := 3.9
	var y0 := 0.9
	var y1 := 6.3
	_box(Vector3(HALL_HALF_W * 2.0 + 0.6, y0, 0.6), Vector3(0, y0 * 0.5, z), "brick")
	_box(Vector3(HALL_HALF_W * 2.0 + 0.6, 0.8, 0.6), Vector3(0, y1 + 0.4, z), "wall")
	var rivets: Array[Transform3D] = []
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(1.0, y1, 0.5), Vector3(side * (half + 0.45), y1 * 0.5, z), "wall")
	# Frame, mullions and transoms of the great pane.
	for i in 7:
		var x := -half + i * half / 3.0
		var w := 0.34 if i == 0 or i == 6 else 0.13
		_box(Vector3(w, y1 - y0, 0.24), Vector3(x, (y0 + y1) * 0.5, z + 0.05), "rib")
		for k in 22:
			rivets.append(Transform3D(face, Vector3(x, y0 + 0.15 + k * 0.245, z + 0.18)))
	for y: float in [y0, 2.75, 4.6, y1]:
		var h := 0.34 if y == y0 or y == y1 else 0.12
		_box(Vector3(half * 2.0 + 0.3, h, 0.28), Vector3(0, y, z + 0.06), "rib")
		for k in 40:
			rivets.append(Transform3D(face, Vector3(-half + 0.1 + k * 0.198, y, z + 0.21)))
	_multi(_rivet_mesh(0.032), "rivet", rivets)
	# Dirty glass: nearly clear, streaked, so the heart shows through a film of grime.
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_texture = _grime_texture()
	glass.roughness = 0.12
	glass.metallic = 0.2
	var pane := QuadMesh.new()
	pane.size = Vector2(half * 2.0, y1 - y0)
	var mi := MeshInstance3D.new()
	mi.mesh = pane
	mi.material_override = glass
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, (y0 + y1) * 0.5, z - 0.08)
	add_child(mi)


func _grime_texture() -> ImageTexture:
	var src := _noise.get_image()
	src.decompress()
	var out := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var blot := src.get_pixel(x * 2, y * 2).r
			var run := src.get_pixel((x * 7) % 512, (y / 3) % 512).g
			var edge := pow(maxf(absf(x - 128.0), absf(y - 128.0)) / 128.0, 4.0)
			var a := clampf((blot - 0.45) * 0.5 + maxf(run - 0.55, 0.0) * 0.9 + edge * 0.35 + 0.03, 0.0, 0.55)
			out.set_pixel(x, y, Color(0.10, 0.09, 0.07, a))
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


func _build_heart() -> void:
	# The hall behind the window: a far wall, its ribs, and the machine's heart hung in it.
	_box(Vector3(26, 20, 0.3), Vector3(0, 6, HEART_Z - 7.0), "brick")
	_box(Vector3(26, 0.3, 14), Vector3(0, -0.6, HEART_Z - 0.5), "under")
	for x: float in [-9.0, -6.0, 6.0, 9.0]:
		_box(Vector3(0.7, 18, 0.7), Vector3(x, 6, HEART_Z - 2.5), "rib")
	var heart := Node3D.new()
	heart.name = "Heart"
	heart.position = Vector3(0, 0.1, HEART_Z)
	add_child(heart)
	var model := (load(CORE_PATH) as PackedScene).instantiate() as Node3D
	model.scale = Vector3.ONE * 0.9
	model.rotation.y = PI
	heart.add_child(model)
	for lid_name: String in ["iris_lid_up", "iris_lid_down"]:
		var lid := model.find_child(lid_name, true, false) as Node3D
		if lid != null:
			_lids.append(lid)
	for found: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := found as MeshInstance3D
		if String(mi.name).ends_with("_broken"):
			mi.visible = false
		for s: int in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			if src != null and src.resource_name.begins_with("core_glow"):
				var glow := StandardMaterial3D.new()
				glow.albedo_color = Color(0.10, 0.04, 0.02)
				glow.emission_enabled = true
				glow.emission = AMBER
				glow.roughness = 0.25
				mi.set_surface_override_material(s, glow)
				_heart_mats.append(glow)
			else:
				mi.set_surface_override_material(s, _surface("heart"))
	# Furnace seams round the plinth: they wake with the eye.
	var seam := StandardMaterial3D.new()
	seam.albedo_color = Color(0.05, 0.02, 0.01)
	seam.emission_enabled = true
	seam.emission = AMBER
	_seam_mat = seam
	for i in 14:
		var a := lerpf(-1.25, 1.25, i / 13.0)
		var slot := BoxMesh.new()
		slot.size = Vector3(0.05, _rng.randf_range(0.12, 0.36), 0.06)
		var mi := MeshInstance3D.new()
		mi.mesh = slot
		mi.material_override = seam
		mi.position = Vector3(sin(a) * 2.6, 1.25, cos(a) * 2.6)
		mi.rotation.y = a
		heart.add_child(mi)
	# Arteries from the heart into the hall: thick bundles that give it a body.
	for i in 14:
		var side := -1.0 if i % 2 == 0 else 1.0
		var start := Vector3(side * _rng.randf_range(0.8, 2.0), _rng.randf_range(1.5, 6.0), _rng.randf_range(-1.5, 0.2))
		var end := Vector3(side * _rng.randf_range(6.0, 10.0), _rng.randf_range(-0.5, 10.0), _rng.randf_range(-3.0, 0.5))
		var bend := start.lerp(end, 0.5) + Vector3(0, _rng.randf_range(-2.5, 1.5), _rng.randf_range(-0.5, 1.0))
		var pts := PackedVector3Array()
		for k in 17:
			var t := k / 16.0
			pts.append(start.lerp(bend, t).lerp(bend.lerp(end, t), t))
		_mesh(_tube_mesh(pts, _rng.randf_range(0.09, 0.3), 10), "heart" if i % 3 else "cable", Transform3D.IDENTITY, heart)


func _build_beds() -> void:
	for i in BED_COUNT:
		var z := -i * BED_STEP
		var yaw := 0.0 if i == 0 else _rng.randf_range(-0.04, 0.04)
		var x := 0.0 if i == 0 else _rng.randf_range(-0.07, 0.07)
		_piece("bed_covered", Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z)))
		# A second rank against the far wall, half lost in the dark.
		if i > 1 and i % 7 != 4:
			_piece("bed_covered", Transform3D(Basis(Vector3.UP, -yaw), Vector3(-3.15 - x, 0, z - 0.3)))


func _build_dressing() -> void:
	# One arm has slipped out from under the near sheet and hangs toward the camera.
	var arm := _piece("arm_limp", Transform3D(Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.BACK, -0.62),
		Vector3(-0.22, 0.54, 0.615)))
	arm.name = "NearArm"
	_piece("drum_table", Transform3D(Basis(Vector3.UP, 0.25), Vector3(-1.75, 0, -0.55)))
	_piece("recorder", Transform3D(Basis(Vector3.UP, 0.4), Vector3(-1.62, 0.751, -0.5)))
	_piece("tray", Transform3D(Basis(Vector3.UP, -0.3), Vector3(-2.0, 0.751, -0.38)))
	_piece("syringe", Transform3D(Basis(Vector3.UP, 0.5), Vector3(-2.0, 0.759, -0.38)))
	_piece("tank", Transform3D(Basis(Vector3.UP, 0.6), Vector3(1.55, 0.0, -2.35)))
	_piece("clipboard", Transform3D(Basis(Vector3.UP, 1.9), Vector3(-1.9, 0.751, -0.75)))
	for i: int in [3, 9, 15]:
		_piece("tank", Transform3D(Basis(Vector3.UP, i * 0.7), Vector3(-1.55, 0, -i * BED_STEP - 0.7)))
		_piece("drum_table", Transform3D(Basis(Vector3.UP, i * 0.4), Vector3(3.2, 0, -i * BED_STEP - 0.2)))
	_piece("glass", Transform3D(Basis(Vector3.UP, -1.35), Vector3(3.4, 0, -6.5)))
	_piece("glass", Transform3D(Basis(Vector3.UP, -1.75), Vector3(3.5, 0, -14.0)))


func _build_cables() -> void:
	for i in 34:
		var z := 1.0 - i * 0.98 - _rng.randf() * 0.4
		var from: Vector3
		var to: Vector3
		if i % 3 == 0:
			from = Vector3(-HALL_HALF_W, _rng.randf_range(3.4, 5.5), z)
			to = Vector3(HALL_HALF_W, _rng.randf_range(3.4, 5.5), z - _rng.randf_range(-1.5, 1.5))
		else:
			var side := -1.0 if i % 3 == 1 else 1.0
			from = Vector3(side * HALL_HALF_W, _rng.randf_range(2.4, 5.0), z)
			to = Vector3(side * _rng.randf_range(0.6, 2.6), 6.8, z - _rng.randf_range(0.0, 2.0))
		var sag := _rng.randf_range(0.5, 1.5)
		var pts := PackedVector3Array()
		for k in 21:
			var t := k / 20.0
			pts.append(from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
		var radius := _rng.randf_range(0.012, 0.04)
		# The pivot turns about the line joining the two ends, so the belly swings and the ends stay put.
		var pivot := Node3D.new()
		var holder := Node3D.new()
		pivot.position = from
		add_child(pivot)
		pivot.add_child(holder)
		var local := PackedVector3Array()
		for p: Vector3 in pts:
			local.append(p - from)
		_mesh(_tube_mesh(local, radius, 6), "cable", Transform3D.IDENTITY, holder)
		_cables.append({"node": holder, "axis": (to - from).normalized(), "speed": _rng.randf_range(0.5, 1.1),
			"phase": _rng.randf() * TAU, "swing": _rng.randf_range(0.02, 0.07)})


func _build_lamp() -> void:
	_lamp_pivot = Node3D.new()
	_lamp_pivot.name = "Lamp"
	_lamp_pivot.position = Vector3(-0.15, 5.6, 0.05)
	add_child(_lamp_pivot)
	var cord := PackedVector3Array([Vector3.ZERO, Vector3(0, -3.0, 0)])
	_mesh(_tube_mesh(cord, 0.012, 6), "cable", Transform3D.IDENTITY, _lamp_pivot)
	var shade := CylinderMesh.new()
	shade.top_radius = 0.07
	shade.bottom_radius = 0.27
	shade.height = 0.24
	shade.cap_bottom = false
	var mi := _mesh(shade, "lab_lamp_paint", Transform3D(Basis.IDENTITY, Vector3(0, -3.1, 0)), _lamp_pivot)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb_mat.albedo_color = Color(3.2, 2.6, 1.8)
	var bulb := MeshInstance3D.new()
	bulb.mesh = _rivet_mesh(0.055)
	bulb.material_override = bulb_mat
	bulb.position = Vector3(0, -3.2, 0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp_pivot.add_child(bulb)
	var spot := SpotLight3D.new()
	spot.name = "Hard"
	spot.position = Vector3(0, -3.18, 0)
	spot.rotation.x = -PI * 0.5
	spot.light_color = Color(1.0, 0.90, 0.74)
	spot.light_energy = 5.5
	spot.light_volumetric_fog_energy = 1.6
	spot.spot_range = 5.0
	spot.spot_angle = 37.0
	spot.spot_angle_attenuation = 0.6
	spot.shadow_enabled = true
	spot.shadow_blur = 1.2
	spot.shadow_bias = 0.05
	spot.shadow_normal_bias = 1.6
	_lamp_pivot.add_child(spot)


func _omni(pos: Vector3, color: Color, energy: float, reach: float, fog: float = 0.3) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.light_volumetric_fog_energy = fog
	add_child(light)
	return light


## A light that runs from `dark` to `lit` with the heart.
func _heart_light(light: Light3D, dark: float, lit: float, cold: Color, warm: Color) -> void:
	_heart_lights.append({"light": light, "dark": dark, "lit": lit, "cold": cold, "warm": warm})


func _build_lights() -> void:
	# The thin edge light: from the window end, back toward the camera.
	_rim_light = DirectionalLight3D.new()
	_rim_light.rotation = Vector3(deg_to_rad(-24.0), deg_to_rad(168.0), 0)
	_rim_light.light_volumetric_fog_energy = 0.0
	add_child(_rim_light)
	_heart_light(_rim_light, 0.12, 0.16, COLD, AMBER)
	# Pools of weak light down the row, so the beds keep reading into the distance.
	for i in 6:
		var light := _omni(Vector3(1.35 if i % 2 == 0 else -1.5, 2.3, -4.2 - i * 5.2), COLD, 0.3, 3.6, 0.8)
		_heart_light(light, 0.6, 0.5, COLD, AMBER)
	# Behind the window: what silhouettes the dark heart, then the heart's own fire.
	_heart_light(_omni(Vector3(0, 5.0, HEART_Z - 5.0), COLD, 9.0, 14.0, 2.5), 13.0, 3.5, COLD, AMBER)
	_heart_light(_omni(Vector3(6.0, 9.0, HEART_Z + 2.0), COLD, 2.0, 12.0, 0.6), 2.2, 1.0, COLD, AMBER)
	_heart_light(_omni(Vector3(-5.5, 3.0, HEART_Z + 3.0), COLD, 0.6, 9.0), 0.7, 2.5, COLD, AMBER)
	_heart_light(_omni(Vector3(0, 3.6, HEART_Z + 3.6), AMBER, 0.0, 9.0, 0.6), 0.0, 6.5, AMBER, AMBER)
	_heart_light(_omni(Vector3(0, 3.5, WINDOW_Z + 2.5), AMBER, 0.0, 13.0, 0.5), 0.0, 1.1, AMBER, AMBER)
	var shaft := SpotLight3D.new()
	shaft.position = Vector3(0, 7.5, HEART_Z + 1.0)
	add_child(shaft)
	shaft.look_at(Vector3(0, 0.5, WINDOW_Z + 9.0), Vector3.UP)
	shaft.spot_range = 36.0
	shaft.spot_angle = 30.0
	shaft.shadow_enabled = true
	shaft.light_volumetric_fog_energy = 3.0
	_heart_light(shaft, 3.5, 7.0, COLD, AMBER)


func _puffs(pos: Vector3, extents: Vector3, amount: int, size: float, color: Color, rise: float,
		life: float, shaded: bool) -> void:
	var p := GPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.visibility_aabb = AABB(-extents - Vector3.ONE * 3.0, extents * 2.0 + Vector3.ONE * 6.0)
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = extents
	process.gravity = Vector3(0, rise * 0.15, 0)
	process.direction = Vector3.UP
	process.spread = 25.0 if shaded == false else 180.0
	process.initial_velocity_min = rise * 0.4
	process.initial_velocity_max = rise
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.scale_min = 0.5
	process.scale_max = 1.4
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	p.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	var soft := GradientTexture2D.new()
	var disc := Gradient.new()
	disc.set_color(0, Color.WHITE)
	disc.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = disc
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	mat.albedo_texture = soft
	if not shaded:
		mat.proximity_fade_enabled = true
		mat.proximity_fade_distance = 0.4
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	quad.material = mat
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)


func _build_air() -> void:
	# Dust in the lamp's cone and down the ward.
	_puffs(Vector3(-0.15, 1.6, 0.0), Vector3(0.9, 0.9, 0.7), 260, 0.009, Color(1, 0.95, 0.85, 0.8), 0.03, 9.0, true)
	_puffs(Vector3(0.0, 2.2, -10.0), Vector3(3.0, 1.8, 10.0), 500, 0.016, Color(0.9, 0.9, 0.85, 0.6), 0.03, 12.0, true)
	# Steam off split pipes at the walls and under the window.
	for at: Vector3 in [Vector3(-4.1, 0.4, -2.6), Vector3(4.1, 0.4, -5.5), Vector3(-4.1, 0.4, -12.0),
			Vector3(2.6, 0.2, -19.0), Vector3(-2.4, 0.3, -31.8), Vector3(2.8, 0.3, -31.6)]:
		_puffs(at, Vector3(0.15, 0.05, 0.15), 26, 0.85, Color(0.45, 0.48, 0.5, 0.09), 0.55, 5.0, false)


func _apply_glow() -> void:
	if not is_node_ready():
		return
	var beat := 1.0 + 0.12 * pow(maxf(sin(_time * TAU * beat_hz), 0.0), 6.0)
	var g := heart_glow
	for m: StandardMaterial3D in _heart_mats:
		m.emission_energy_multiplier = g * 9.0 * beat
	_seam_mat.emission_energy_multiplier = g * 2.2 * beat
	# The eye of the heart opens as it wakes.
	for i in _lids.size():
		_lids[i].rotation.x = deg_to_rad(100.0) * smoothstep(0.0, 0.6, g) * (1.0 if i == 0 else -1.0)
	for entry: Dictionary in _heart_lights:
		var light: Light3D = entry["light"]
		light.light_energy = lerpf(entry["dark"], entry["lit"], g) * (beat if g > 0.0 else 1.0)
		light.light_color = (entry["cold"] as Color).lerp(entry["warm"], g)
	for m: ShaderMaterial in _materials.values():
		m.set_shader_parameter("film_rim_color", COLD.lerp(AMBER, g * 0.8))
