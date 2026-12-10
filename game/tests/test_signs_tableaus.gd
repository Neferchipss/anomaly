extends RefCounted
## #659: the 12 signs and 4 tableaus load, stay cheap, read their text from SignTexts,
## and use no reserved gameplay colours.

const DIR := "res://art/props/signs/"
const TABLEAUS := ["dinner_table", "sign_barricade", "posed_jackal_shell", "brute_oven"]
const TRI_BUDGET := 3000
const RESERVED := [Color("ffb21f"), Color("36f0ff"), Color("ff2d3a"), Color("9dff4a")]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tris(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		for s in range((n as MeshInstance3D).mesh.get_surface_count()):
			var arr: Array = (n as MeshInstance3D).mesh.surface_get_arrays(s)
			t += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	for c in n.get_children():
		t += _tris(c)
	return t


func _labels(n: Node, out: Array) -> void:
	if n is Label3D:
		out.append(n)
	for c in n.get_children():
		_labels(c, out)


func test_texts_table_has_twelve_short_keys() -> void:
	var table: Dictionary = preload("res://art/props/signs/sign_texts.gd").TEXTS
	if table.size() != 12:
		fail("TEXTS has %d keys, want 12" % table.size())
	for i in range(1, 13):
		var key := "sign_%02d" % i
		if not table.has(key):
			fail("missing " + key)
		elif String(table[key]).split(" ", false).size() > 8:
			fail(key + " is longer than 8 words")


func test_twelve_signs_load_and_read_text() -> void:
	var table: Dictionary = preload("res://art/props/signs/sign_texts.gd").TEXTS
	for i in range(1, 13):
		var key := "sign_%02d" % i
		var ps := load(DIR + key + ".tscn") as PackedScene
		if ps == null:
			fail(key + " does not load")
			continue
		var root := ps.instantiate()
		var labels: Array = []
		_labels(root, labels)
		if i != 4 and labels.is_empty():
			fail(key + " has no Label3D")
		for l in labels:
			l._ready()
			if (l as Label3D).text != String(table[key]):
				fail(key + " label text is not the TEXTS entry")
		if _tris(root) > TRI_BUDGET:
			fail(key + " over triangle budget")
		root.free()


func test_four_tableaus_load_under_budget() -> void:
	for t in TABLEAUS:
		var ps := load(DIR + "tableau_" + t + ".tscn") as PackedScene
		if ps == null:
			fail(t + " does not load")
			continue
		var root := ps.instantiate()
		var tris := _tris(root)
		if tris >= TRI_BUDGET:
			fail("%s has %d tris" % [t, tris])
		root.free()


func test_proof_scene_loads() -> void:
	if load(DIR + "proof/signs_proof.tscn") == null:
		fail("signs_proof.tscn does not load")


func test_no_reserved_colours_in_materials() -> void:
	var d := DirAccess.open(DIR + "mats")
	if d == null:
		fail("no mats dir")
		return
	for f in d.get_files():
		if not f.ends_with(".tres"):
			continue
		var m := load(DIR + "mats/" + f) as ShaderMaterial
		var c: Color = m.get_shader_parameter("albedo_color")
		for r in RESERVED:
			if absf(c.r - r.r) + absf(c.g - r.g) + absf(c.b - r.b) < 0.25:
				fail(f + " is close to a reserved colour")
