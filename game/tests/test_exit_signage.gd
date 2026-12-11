extends RefCounted
## #1254 (DESIGN, Arena rules): a locked exit wears black-and-bone chevrons, an open one loses them and is lit
## warm-white, and no way-finding light or glowing marker uses amber, cyan, red or acid green.
## Arenas come from `test_level_wiring.gd`'s discovery, so a new arena is checked as it lands.

const Wiring := preload("res://tests/test_level_wiring.gd")
const BOSS_HALL := "res://levels/level5/l5_boss_heart.tscn"
const CHEVRON_SHADER := "res://levels/props/spatial_prop_hazard_chevron.gdshader"

## The exit's warm-white light has to be this close to the middle of the doorway.
const EXIT_LIGHT_RANGE_M := 7.0
const DOORWAY_MID := Vector3(0.0, 1.5, 0.0)

## Reserved gameplay colours (kb/art-bible.md). A colour is "in the band" when its hue is within
## HUE_BAND_DEG and it is saturated and bright: warm white shares amber's hue but not its saturation.
const RESERVED := {
	"amber": Color("#ffb21f"),
	"cyan": Color("#36f0ff"),
	"red": Color("#ff2d3a"),
	"acid green": Color("#9dff4a"),
}
const HUE_BAND_DEG := 15.0
const MIN_SATURATION := 0.5
const MIN_VALUE := 0.5

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_colour_check_catches_reserved_and_passes_warm_white() -> void:
	for key: String in RESERVED:
		if _reserved_hit(RESERVED[key]) != key:
			fail("colour check misses %s" % key)
	for ok: Color in [Color("#fff4e0"), Color(1, 0.93, 0.8), Color(1, 0.9, 0.8), Color("#eae3cf"), Color("#181518")]:
		if not _reserved_hit(ok).is_empty():
			fail("colour check flags #%s as %s" % [ok.to_html(false), _reserved_hit(ok)])


func test_every_arena_exit_shows_chevrons_when_locked_and_warm_light_when_open() -> void:
	var roots: Array[String] = []
	var arenas: Array[String] = []
	Wiring.new()._discover(roots, arenas)
	var checked := 0
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in arenas:
		if not path.begins_with("res://levels/level") or path == BOSS_HALL:
			continue
		checked += 1
		var scene: Node = await _spawn(path)
		var arena: Arena = scene.get_node_or_null("Arena") as Arena
		var door: ArenaDoor = scene.get_node_or_null("Arena/Doors/ExitDoor") as ArenaDoor
		if arena == null or door == null:
			fail("%s: no Arena/Doors/ExitDoor" % path.get_file())
			await _despawn(scene)
			continue
		var file: String = path.get_file()
		_expect_chevrons(file + " before the fight", door, true)
		arena.start_arena(null)
		await tree.physics_frame
		_expect_chevrons(file + " while locked", door, true)
		# Drop the wave first so no enemy or chute tell outlives the scene, then run the arena's own clear
		# (it unlocks the doors and emits `Events.arena_cleared`).
		arena._cancel_pending_spawns()
		arena._clear_active_enemies()
		arena._clear_arena()
		await _wait_open(door)
		_expect_chevrons(file + " after the clear", door, false)
		_expect_warm_light(file, scene, door)
		await _despawn(scene)
	if checked < 9:
		fail("only %d arenas checked, expected 9" % checked)
	print("exit signage: %d arena exits checked" % checked)


func test_boss_hall_shutter_shows_chevrons_only_while_sealed() -> void:
	var scene: Node = await _spawn(BOSS_HALL)
	var stage := scene as BossHeartStage
	var shutter: ArenaDoor = stage.get_entry_shutter()
	if shutter == null:
		fail("boss hall has no EntryShutter")
		await _despawn(scene)
		return
	stage.begin_fight(null)
	for i: int in range(240):
		if shutter.is_fully_closed():
			break
		await (Engine.get_main_loop() as SceneTree).physics_frame
	_expect_chevrons("boss hall while sealed", shutter, true)
	stage.end_fight()
	await _wait_open(shutter)
	_expect_chevrons("boss hall after the fight", shutter, false)
	_expect_warm_light("boss hall", scene, shutter)
	await _despawn(scene)


## Every light and glowing material on a way-finding marker in every level scene (arenas and walks).
func test_no_wayfinding_marker_uses_a_reserved_colour() -> void:
	var lights := 0
	var surfaces := 0
	for folder: String in DirAccess.get_directories_at("res://levels"):
		if not folder.begins_with("level"):
			continue
		var dir: String = "res://levels".path_join(folder)
		for file: String in DirAccess.get_files_at(dir):
			if not file.ends_with(".tscn") or file.contains("proof") or file.begins_with("level_"):
				continue
			var scene: Node = await _spawn(dir.path_join(file))
			for node: Node in [scene] + scene.find_children("*", "", true, false):
				if not _is_marker(node, scene):
					continue
				if node is Light3D:
					lights += 1
					_expect_free_colour(file, scene, node, (node as Light3D).light_color)
				elif node is GeometryInstance3D:
					for colour: Color in _glow_colours(node as GeometryInstance3D):
						surfaces += 1
						_expect_free_colour(file, scene, node, colour)
			await _despawn(scene)
	if lights < 20 or surfaces < 20:
		fail("only %d marker lights and %d marker surfaces found: the collection is broken" % [lights, surfaces])
	print("exit signage: %d marker lights and %d marker colours checked" % [lights, surfaces])


func _spawn(path: String) -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await tree.process_frame
	return scene


func _despawn(scene: Node) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	scene.queue_free()
	await tree.process_frame
	tree.paused = false


func _wait_open(door: ArenaDoor) -> void:
	for i: int in range(240):
		if door.is_fully_open():
			return
		await (Engine.get_main_loop() as SceneTree).physics_frame
	fail("%s did not finish opening" % door.name)


func _chevrons(door: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for node: Node in door.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		for mat: Material in _materials(mesh_node):
			var shader_mat := mat as ShaderMaterial
			if shader_mat != null and shader_mat.shader != null and shader_mat.shader.resource_path == CHEVRON_SHADER:
				out.append(mesh_node)
				break
	return out


func _expect_chevrons(what: String, door: Node, shown: bool) -> void:
	var found: Array[MeshInstance3D] = _chevrons(door)
	if found.is_empty():
		fail("%s: the exit door has no black-and-bone chevrons" % what)
		return
	for mesh_node: MeshInstance3D in found:
		if mesh_node.is_visible_in_tree() != shown:
			fail("%s: %s is %s" % [what, mesh_node.name, "hidden" if shown else "still showing"])


func _expect_warm_light(what: String, scene: Node, door: Node3D) -> void:
	var mid: Vector3 = door.global_transform * DOORWAY_MID
	for node: Node in scene.find_children("*", "Light3D", true, false):
		var light := node as Light3D
		var c: Color = light.light_color
		if light.is_visible_in_tree() and light.light_energy > 0.0 and light.global_position.distance_to(mid) <= EXIT_LIGHT_RANGE_M \
				and c.v > 0.9 and c.s < 0.3 and c.r >= c.b:
			return
	fail("%s: no warm-white light within %.0f m of the open exit" % [what, EXIT_LIGHT_RANGE_M])


## A marker is named (or sits under a node named) as way-finding. Grapple points are gameplay, not way-finding.
func _is_marker(node: Node, scene: Node) -> bool:
	var named := RegEx.create_from_string("(?i)wayfind|breadcrumb|trail|lamp|exit|chevron|warm|entrylight")
	var cur: Node = node
	var hit := false
	while cur != null and cur != scene:
		if cur.is_in_group(&"grapple_point"):
			return false
		if cur is BreadcrumbLamps or cur is ArenaDoor or named.search(cur.name) != null:
			hit = true
		cur = cur.get_parent()
	return hit


func _materials(node: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	if node.material_override != null:
		out.append(node.material_override)
		return out
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh_node := node as MeshInstance3D
		for i: int in range(mesh_node.mesh.get_surface_count()):
			var mat: Material = mesh_node.get_active_material(i)
			if mat != null:
				out.append(mat)
	elif node is CSGPrimitive3D:
		var mat: Variant = node.get(&"material")
		if mat is Material:
			out.append(mat as Material)
	return out


## Glowing colours (emissive or unshaded) of a marker's materials, plus the paint of a marker that is
## itself a way-finding sign (chevron, warm frame, lamp).
func _glow_colours(node: GeometryInstance3D) -> Array[Color]:
	var sign_name := RegEx.create_from_string("(?i)wayfind|chevron|warm|lamp")
	var is_sign: bool = sign_name.search(node.name) != null
	var out: Array[Color] = []
	for mat: Material in _materials(node):
		if mat is StandardMaterial3D:
			var std := mat as StandardMaterial3D
			if std.emission_enabled:
				out.append(std.emission)
			if std.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or std.emission_enabled or is_sign:
				out.append(std.albedo_color)
		elif mat is ShaderMaterial and (mat as ShaderMaterial).shader != null and (is_sign or node.get_parent() is ArenaDoor):
			var shader_mat := mat as ShaderMaterial
			for uniform: Dictionary in shader_mat.shader.get_shader_uniform_list():
				var value: Variant = shader_mat.get_shader_parameter(uniform["name"])
				if value is Color:
					out.append(value)
	return out


func _reserved_hit(c: Color) -> String:
	if c.s < MIN_SATURATION or c.v < MIN_VALUE:
		return ""
	for key: String in RESERVED:
		var diff: float = absf(c.h - (RESERVED[key] as Color).h) * 360.0
		if minf(diff, 360.0 - diff) <= HUE_BAND_DEG:
			return key
	return ""


func _expect_free_colour(file: String, scene: Node, node: Node, colour: Color) -> void:
	var hit: String = _reserved_hit(colour)
	if not hit.is_empty():
		fail("%s: way-finding marker %s uses #%s, in the reserved %s band" % [file, scene.get_path_to(node), colour.to_html(false), hit])
