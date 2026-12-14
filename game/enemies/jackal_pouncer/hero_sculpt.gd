extends RefCounted
## What the Jackal Pouncer's entrance (#2021) needs that its game rig cannot do, applied to the hero shot's
## own copy of the meshes only (the gameplay Pouncer and its cached meshes are untouched):
##   - the hands are hooked (the rig has no finger bones);
##   - hip cloth that the skin weights tie to the upper arms follows the hips instead, so raised claws do not
##     drag it up and show its dark underside;
##   - the two back arms' claws and the lower jaw become their own parts, so they can turn forward and open;
##   - teeth;
##   - the bottles lose their albedo, so their glow is exactly the reserved amber.
## Model space: Y up, the Pouncer faces -Z, its right side is +X.

const IVORY := Color("#f4efe6")
const PALE := Color("#e9e4ff")
## Shoulder of a back arm (x mirrored), and where its blade points, in model space, when built.
const ARM_PIVOT := Vector3(0.30, 1.24, 0.07)
## World direction from the shoulder to the blade once it is forward (x mirrored).
const ARM_AIM := Vector3(0.45, 0.4, -0.8)
## World direction the pale blades hook toward once forward (x mirrored): ahead, in toward the head.
const BLADE_AIM := Vector3(-0.5, -0.4, -0.77)
const JAW_PIVOT := Vector3(0.0, 1.38, -0.22)
const JAW_OPEN_RAD := 0.5
const CURL_RAD := 0.9
const KNUCKLE_M := 0.06

var _skeleton: Skeleton3D
var _arms: Array = [] # [pivot Node3D, frame Node3D, built direction, aim, wrist Node3D, blade axis, blade aim]
var _jaw: Node3D
var _teeth: Array[Node3D] = []


func _init(visual: JackalPouncerVisual) -> void:
	_skeleton = visual.get_skeleton()
	for bottle: String in ["bottle_l", "bottle_r"]:
		var paint := (visual.find_child(bottle, true, false) as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		paint.set_shader_parameter(&"albedo_color", Color.BLACK)
		paint.set_shader_parameter(&"emissive_lighting_weight", 0.0)
	_rebuild(visual.find_child("body", true, false) as MeshInstance3D)


func apply(claws_forward: float, jaw_open: float) -> void:
	for arm: Array in _arms:
		var frame: Node3D = arm[1]
		var aim: Vector3 = (frame.global_basis.orthonormalized().inverse() * (arm[3] as Vector3)).normalized()
		var turn := Quaternion((arm[2] as Vector3), aim)
		(arm[0] as Node3D).quaternion = Quaternion.IDENTITY.slerp(turn, clampf(claws_forward, 0.0, 1.0))
		var wrist: Node3D = arm[4]
		var held: Basis = frame.global_basis.orthonormalized() * (arm[0] as Node3D).basis
		var bend := Quaternion((arm[5] as Vector3), (held.inverse() * (arm[6] as Vector3)).normalized())
		wrist.quaternion = Quaternion.IDENTITY.slerp(bend, clampf(claws_forward, 0.0, 1.0))
	if _jaw != null:
		_jaw.rotation.x = -JAW_OPEN_RAD * jaw_open
	for tooth: Node3D in _teeth:
		tooth.visible = jaw_open > 0.15


func _rebuild(body: MeshInstance3D) -> void:
	var arrays: Array = body.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per: int = bones.size() / verts.size()
	var material := body.get_surface_override_material(0) as ShaderMaterial
	var palette: Image = (material.get_shader_parameter(&"albedo_texture") as Texture2D).get_image()

	var bind_names: Array[String] = []
	for i: int in body.skin.get_bind_count():
		var bone_name: String = body.skin.get_bind_name(i)
		if bone_name.is_empty():
			bone_name = _skeleton.get_bone_name(body.skin.get_bind_bone(i))
		bind_names.append(bone_name)

	var colours: Array[Color] = []
	var main_bone: Array[String] = []
	for v: int in verts.size():
		colours.append(palette.get_pixel(clampi(int(uvs[v].x * palette.get_width()), 0, palette.get_width() - 1), 0))
		var best: int = v * per
		for k: int in per:
			if weights[v * per + k] > weights[best]:
				best = v * per + k
		main_bone.append(bind_names[bones[best]])

	_hook_hands(verts, normals, main_bone)
	# Hip cloth and thigh plates the weights tie to the arms or toes.
	for v: int in verts.size():
		var p: Vector3 = verts[v]
		for k: int in per:
			var bone_name: String = bind_names[bones[v * per + k]]
			if bone_name.begins_with("upperarm") and p.y < 0.94 and absf(p.x) < 0.37:
				bones[v * per + k] = bind_names.find("hips")
			elif bone_name.begins_with("toe") and p.y > 0.5:
				bones[v * per + k] = bind_names.find("spine_03")

	var jaw_verts: Dictionary = _jaw_vertices(verts, indices, colours)
	var kept := PackedInt32Array()
	var jaw := PackedInt32Array()
	var claws: Array = [PackedInt32Array(), PackedInt32Array()]
	for t: int in indices.size() / 3:
		var tri := PackedInt32Array([indices[t * 3], indices[t * 3 + 1], indices[t * 3 + 2]])
		var back_claw := true
		for v: int in tri:
			var p: Vector3 = verts[v]
			back_claw = back_claw and absf(p.x) > 0.31 and p.y > 0.55 and p.y < 1.36 and colours[v].b > colours[v].r
		if back_claw:
			claws[0 if verts[tri[0]].x < 0.0 else 1].append_array(tri)
		elif jaw_verts.has(tri[0]):
			jaw.append_array(tri)
		else:
			kept.append_array(tri)

	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_INDEX] = kept
	var mesh := ArrayMesh.new()
	var flags: int = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	body.mesh = mesh
	body.set_surface_override_material(0, material)

	for side: int in 2:
		if (claws[side] as PackedInt32Array).is_empty():
			continue
		var mirror := Vector3(-1.0 if side == 0 else 1.0, 1.0, 1.0)
		var pivot_at: Vector3 = ARM_PIVOT * mirror
		var frame: Node3D = _model_frame("spine_03")
		var pivot := Node3D.new()
		pivot.position = pivot_at
		frame.add_child(pivot)
		# The pale blades are the brightest thing beside the head; the rest keeps the body's paint.
		var pale := PackedInt32Array()
		var rest := PackedInt32Array()
		for t: int in (claws[side] as PackedInt32Array).size() / 3:
			var tri: PackedInt32Array = (claws[side] as PackedInt32Array).slice(t * 3, t * 3 + 3)
			if colours[tri[0]].b > 0.75:
				pale.append_array(tri)
			# (The slate struts the arms hung from are dropped: swung forward they float loose.)
			elif colours[tri[0]].s > 0.2:
				rest.append_array(tri)
		var part := MeshInstance3D.new()
		part.name = "BackClaw_%s" % ("L" if side == 0 else "R")
		var part_mesh := ArrayMesh.new()
		var tip := Vector3.ZERO
		for v: int in pale:
			tip += verts[v] / float(pale.size())
		# The claw head bends at its end nearest the shoulder; its axis runs out to the blade points.
		var by_reach: Array = Array(pale)
		by_reach.sort_custom(func(a: int, b: int) -> bool:
			return verts[a].distance_squared_to(pivot_at) < verts[b].distance_squared_to(pivot_at))
		var tenth: int = maxi(1, by_reach.size() / 10)
		var wrist_at := Vector3.ZERO
		var points := Vector3.ZERO
		for i: int in tenth:
			wrist_at += verts[by_reach[i]] / float(tenth)
			points += verts[by_reach[by_reach.size() - 1 - i]] / float(tenth)
		var wrist := Node3D.new()
		wrist.name = "Wrist_%s" % ("L" if side == 0 else "R")
		wrist.position = wrist_at - pivot_at
		pivot.add_child(wrist)
		if not rest.is_empty():
			_add_static(part_mesh, verts, normals, uvs, rest)
			part_mesh.surface_set_material(0, material)
		part.mesh = part_mesh
		part.position = -pivot_at
		pivot.add_child(part)
		var glint := material.duplicate() as ShaderMaterial
		glint.set_shader_parameter(&"emissive_enabled", true)
		glint.set_shader_parameter(&"emissive_color", PALE)
		glint.set_shader_parameter(&"emissive_energy", 0.55)
		glint.set_shader_parameter(&"emissive_lighting_weight", 0.6)
		var head_mesh := ArrayMesh.new()
		_add_static(head_mesh, verts, normals, uvs, pale)
		head_mesh.surface_set_material(0, glint)
		var blade := MeshInstance3D.new()
		blade.name = "Blade_%s" % ("L" if side == 0 else "R")
		blade.mesh = head_mesh
		blade.position = -wrist_at
		wrist.add_child(blade)
		_arms.append([pivot, frame, (tip - pivot_at).normalized(), (ARM_AIM * mirror).normalized(),
			wrist, (points - wrist_at).normalized(), (BLADE_AIM * mirror).normalized()])

	var head: Node3D = _model_frame("head")
	_jaw = Node3D.new()
	_jaw.position = JAW_PIVOT
	head.add_child(_jaw)
	if not jaw.is_empty():
		var chin := MeshInstance3D.new()
		chin.name = "Jaw"
		var chin_mesh := ArrayMesh.new()
		_add_static(chin_mesh, verts, normals, uvs, jaw)
		chin_mesh.surface_set_material(0, material)
		chin.mesh = chin_mesh
		chin.position = -JAW_PIVOT
		_jaw.add_child(chin)
	for i: int in 6:
		var x: float = -0.05 + 0.02 * float(i)
		var fang: float = 1.5 if i == 0 or i == 5 else 1.0
		var z: float = -0.52 + absf(x) * 0.9
		_tooth(head, Vector3(x, 1.325, z), -1.0, 0.04 * fang)
		_tooth(_jaw, Vector3(x * 0.7, 1.272, -0.45 + absf(x) * 0.9) - JAW_PIVOT, 1.0, 0.034 * fang)


## A node under `bone` whose space is model space at rest.
func _model_frame(bone: String) -> Node3D:
	var attachment := BoneAttachment3D.new()
	_skeleton.add_child(attachment)
	attachment.bone_name = bone
	var frame := Node3D.new()
	frame.transform = _skeleton.get_bone_global_rest(_skeleton.find_bone(bone)).affine_inverse()
	attachment.add_child(frame)
	return frame


func _tooth(parent: Node3D, at: Vector3, up: float, length: float) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.011
	cone.height = length
	cone.radial_segments = 5
	cone.rings = 1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = IVORY
	var tooth := MeshInstance3D.new()
	tooth.name = "Tooth%d" % _teeth.size()
	tooth.mesh = cone
	tooth.material_override = mat
	tooth.position = at + Vector3(0.0, up * length * 0.5, 0.0)
	tooth.rotation.x = 0.0 if up > 0.0 else PI
	parent.add_child(tooth)
	_teeth.append(tooth)


func _add_static(mesh: ArrayMesh, verts: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array,
		tris: PackedInt32Array) -> void:
	var out_verts := PackedVector3Array()
	var out_normals := PackedVector3Array()
	var out_uvs := PackedVector2Array()
	for v: int in tris:
		out_verts.append(verts[v])
		out_normals.append(normals[v])
		out_uvs.append(uvs[v])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out_verts
	arrays[Mesh.ARRAY_NORMAL] = out_normals
	arrays[Mesh.ARRAY_TEX_UV] = out_uvs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## The connected piece of skin that is the lower jaw, found by where it sits.
func _jaw_vertices(verts: PackedVector3Array, indices: PackedInt32Array, colours: Array[Color]) -> Dictionary:
	var welded: Dictionary = {} # position -> id
	var ids := PackedInt32Array()
	var parents: Array[int] = []
	for v: int in verts.size():
		var key := Vector3i(verts[v] * 2000.0)
		if not welded.has(key):
			welded[key] = parents.size()
			parents.append(parents.size())
		ids.append(welded[key])
	for t: int in indices.size() / 3:
		var a: int = _root(parents, ids[indices[t * 3]])
		parents[_root(parents, ids[indices[t * 3 + 1]])] = a
		parents[_root(parents, ids[indices[t * 3 + 2]])] = a
	var boxes: Dictionary = {} # piece -> AABB
	for v: int in verts.size():
		var piece: int = _root(parents, ids[v])
		boxes[piece] = (boxes[piece] as AABB).expand(verts[v]) if boxes.has(piece) else AABB(verts[v], Vector3.ZERO)
	var found: Dictionary = {}
	for v: int in verts.size():
		var box: AABB = boxes[_root(parents, ids[v])]
		if colours[v].r > colours[v].b and box.position.y > 1.18 and box.position.y < 1.25 and box.end.y < 1.47 \
				and box.position.z < -0.4 and box.size.x < 0.3:
			found[v] = true
	return found


func _root(parents: Array[int], i: int) -> int:
	while parents[i] != i:
		parents[i] = parents[parents[i]]
		i = parents[i]
	return i


## Bends everything past the knuckles toward the palm (inward and forward).
func _hook_hands(verts: PackedVector3Array, normals: PackedVector3Array, main_bone: Array[String]) -> void:
	for side: String in ["L", "R"]:
		var wrist: Vector3 = _skeleton.get_bone_global_rest(_skeleton.find_bone("hand_%s" % side)).origin
		var elbow: Vector3 = _skeleton.get_bone_global_rest(_skeleton.find_bone("forearm_%s" % side)).origin
		var along: Vector3 = (wrist - elbow).normalized()
		var palm := Vector3(0.7 if side == "L" else -0.7, 0.0, -0.7)
		palm = (palm - along * palm.dot(along)).normalized()
		var axis: Vector3 = along.cross(palm).normalized()
		var knuckle: Vector3 = wrist + along * KNUCKLE_M
		for v: int in verts.size():
			if main_bone[v] != "hand_%s" % side:
				continue
			var past: float = (verts[v] - knuckle).dot(along)
			if past <= 0.0:
				continue
			var turn := Basis(axis, CURL_RAD * clampf(past / 0.14, 0.0, 1.0))
			verts[v] = knuckle + turn * (verts[v] - knuckle)
			normals[v] = turn * normals[v]
