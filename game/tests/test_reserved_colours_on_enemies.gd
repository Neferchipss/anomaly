extends RefCounted
## #1270: amber #ffb21f is for weakpoints only and cyan #36f0ff for parryable tells only (DESIGN.md, Enemies).
## Instantiates every enemy, boss part, projectile and combat VFX scene, walks every node's material, light and
## particle colour, and prints each reserved colour that sits on a node with no right to it as `path: node: colour`.

const AMBER := Color(1.0, 0.6980, 0.1216, 1.0) # #ffb21f
const CYAN := Color(0.2118, 0.9412, 1.0, 1.0) # #36f0ff
const TOLERANCE := 0.06

const ROOTS: Array[String] = ["res://enemies", "res://vfx"]

## Node names (or any ancestor's name) that may carry amber: weakpoints and their visuals.
const AMBER_NAME_HINTS: Array[String] = [
	"weakpoint", "knuckle", "hurtbox", "hitbox", "mask", "bottle", "liftcore", "lift_core", "crown", "drum",
	"reartank", "rear_tank", "iris", "valve", "heart", "damagenumber", "damage_number", "stagger",
]
## Node names (or any ancestor's name) that may carry cyan: parry tells, flashes and the reflected shot.
const CYAN_NAME_HINTS: Array[String] = ["tell", "parry", "glint", "reflect"]
## Shader files whose whole job is the cyan tell.
const CYAN_SHADERS: Array[String] = ["parry_tell_overlay", "parry_glint"]
## `scene path fragment|node path fragment` -> reason. Anything else is a violation.
const ALLOW_AMBER: Dictionary = {
	"boss_arm.tscn|Rig/Joint/JointMesh": "the arm Joint is the arm's weakpoint (boss_arm.gd: the only amber part)",
	"boss_cable.tscn|Anchor/AnchorMesh": "the cable Anchor is the cable's weakpoint (boss_cable.gd)",
	"brute.tscn|VisualRoot/TankLight": "glow on the amber rear-tank weakpoint (brute_visual.gd), not on the body",
	"jackal_pouncer/hero_shot.tscn|Enemy/Glow": "light thrown by the Pouncer's amber bottles, its weakpoint, as they come on in its entrance",
	"herald/hero_shot.tscn|HornsAttach/Horn": "the horn crown is the Herald's weakpoint; the entrance splits it into single horns so they open one by one",
}
const ALLOW_CYAN: Dictionary = {
	"scrap_kite.tscn|harpoon": "the harpoon's lit shader colour is the parry tell; emissive_energy is 0 until the throw is wound up",
	"scrap_kite/hero_shot.tscn|harpoon": "the same harpoon model and material in its entrance; the tell is never lit there",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_amber_and_cyan_are_reserved() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var violations: Array[String] = []
	var scenes := _scenes()
	if scenes.size() < 20:
		fail("expected to find the enemy and vfx scenes, found only %d" % scenes.size())
	for path: String in scenes:
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var world := Node3D.new()
		tree.root.add_child(world)
		var inst: Node = packed.instantiate()
		world.add_child(inst)
		await tree.physics_frame
		await tree.physics_frame
		if is_instance_valid(inst):
			_scan(path, inst, inst, violations)
		world.queue_free()
		await tree.physics_frame
	for v: String in violations:
		print(v)
		fail(v)


func test_detector_flags_amber_body_and_cyan_body() -> void:
	var enemy := Node3D.new()
	enemy.name = "Body"
	var mesh := MeshInstance3D.new()
	mesh.name = "Torso"
	var amber_mat := StandardMaterial3D.new()
	amber_mat.albedo_color = AMBER
	mesh.material_override = amber_mat
	enemy.add_child(mesh)
	var out: Array[String] = []
	_scan("synthetic", enemy, enemy, out)
	if out.size() != 1:
		fail("an amber body material must be flagged exactly once, got %d" % out.size())
	var cyan_mat := StandardMaterial3D.new()
	cyan_mat.emission_enabled = true
	cyan_mat.emission = CYAN
	mesh.material_override = cyan_mat
	out.clear()
	_scan("synthetic", enemy, enemy, out)
	if out.size() != 1:
		fail("a cyan body emission must be flagged exactly once, got %d" % out.size())
	var ok := Node3D.new()
	var wp := MeshInstance3D.new()
	wp.name = "MaskHitbox"
	wp.material_override = amber_mat
	ok.add_child(wp)
	out.clear()
	_scan("synthetic", ok, ok, out)
	if not out.is_empty():
		fail("amber on a weakpoint node must pass, got %s" % [out])
	enemy.free()
	ok.free()


func _scenes() -> Array[String]:
	var out: Array[String] = []
	for root: String in ROOTS:
		_collect(root, out)
	out.sort()
	return out


func _collect(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		if sub == "proof" or sub == "dev":
			continue
		_collect("%s/%s" % [dir_path, sub], out)
	for f: String in dir.get_files():
		var fname := f.trim_suffix(".remap")
		if fname.ends_with(".tscn") and not fname.contains("proof") and not fname.contains("demo"):
			out.append("%s/%s" % [dir_path, fname])


func _scan(scene_path: String, root: Node, node: Node, out: Array[String]) -> void:
	for c: Color in _colours_of(node):
		_judge(scene_path, root, node, c, out)
	for child: Node in node.get_children():
		_scan(scene_path, root, child, out)


## Every colour on `node`: material albedo and emission, shader colour uniforms, lights, particles, modulates.
func _colours_of(node: Node) -> Array[Color]:
	var cols: Array[Color] = []
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		_material_colours(gi.material_override, cols)
		_material_colours(gi.material_overlay, cols)
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			for i: int in mi.get_surface_override_material_count():
				_material_colours(mi.get_surface_override_material(i), cols)
			if mi.mesh != null:
				for i: int in mi.mesh.get_surface_count():
					_material_colours(mi.mesh.surface_get_material(i), cols)
		if node is GPUParticles3D:
			var gp := node as GPUParticles3D
			_material_colours(gp.process_material, cols)
			for i: int in gp.draw_passes:
				var m := gp.get_draw_pass_mesh(i)
				if m != null:
					for s: int in m.get_surface_count():
						_material_colours(m.surface_get_material(s), cols)
		if node is CPUParticles3D:
			cols.append((node as CPUParticles3D).color)
	if node is Light3D:
		cols.append((node as Light3D).light_color)
	if node is Sprite3D:
		cols.append((node as Sprite3D).modulate)
	if node is Label3D:
		cols.append((node as Label3D).modulate)
		cols.append((node as Label3D).outline_modulate)
	if node is CanvasItem:
		var ci := node as CanvasItem
		cols.append(ci.modulate)
		cols.append(ci.self_modulate)
		_material_colours(ci.material, cols)
		if node is ColorRect:
			cols.append((node as ColorRect).color)
		if node is Label and (node as Label).has_theme_color_override(&"font_color"):
			cols.append((node as Label).get_theme_color(&"font_color"))
	return cols


func _material_colours(mat: Material, out: Array[Color]) -> void:
	if mat == null:
		return
	if mat is BaseMaterial3D:
		var b := mat as BaseMaterial3D
		out.append(b.albedo_color)
		if b.emission_enabled:
			out.append(b.emission)
	elif mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		if sm.shader == null:
			return
		for u: Dictionary in sm.shader.get_shader_uniform_list():
			if int(u["type"]) != TYPE_COLOR:
				continue
			var v: Variant = sm.get_shader_parameter(u["name"])
			if v == null:
				v = RenderingServer.shader_get_parameter_default(sm.shader.get_rid(), u["name"])
			if v is Color:
				out.append(v)
	elif mat is ParticleProcessMaterial:
		out.append((mat as ParticleProcessMaterial).color)


func _judge(scene_path: String, root: Node, node: Node, c: Color, out: Array[String]) -> void:
	var is_amber := _close(c, AMBER)
	var is_cyan := _close(c, CYAN)
	if not is_amber and not is_cyan:
		return
	var rel: String = str(root.get_path_to(node))
	var chain := _name_chain(node, root)
	var line := ""
	if is_amber:
		if not (_name_hit(chain, AMBER_NAME_HINTS) or _in_weakpoint_group(node, root) or _allowed(ALLOW_AMBER, scene_path, rel)):
			line = "%s: %s: amber #%s" % [scene_path, rel, AMBER.to_html(false)]
	else:
		if not (_name_hit(chain, CYAN_NAME_HINTS) or _allowed(ALLOW_CYAN, scene_path, rel) or _uses_cyan_shader(node)):
			line = "%s: %s: cyan #%s" % [scene_path, rel, CYAN.to_html(false)]
	if line != "" and not out.has(line):
		out.append(line)


func _uses_cyan_shader(node: Node) -> bool:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		for m: Material in [gi.material_override, gi.material_overlay]:
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				if (m as ShaderMaterial).shader.resource_path.get_file().get_basename() in CYAN_SHADERS:
					return true
	return false


func _in_weakpoint_group(node: Node, root: Node) -> bool:
	var n: Node = node
	while n != null:
		if n.is_in_group(&"weakpoint") or n.is_in_group(&"weakpoints"):
			return true
		if n == root:
			break
		n = n.get_parent()
	return false


func _name_chain(node: Node, root: Node) -> String:
	var parts: Array[String] = []
	var n: Node = node
	while n != null:
		parts.append(String(n.name).to_lower())
		if n == root:
			break
		n = n.get_parent()
	return "/".join(parts)


func _name_hit(chain: String, hints: Array[String]) -> bool:
	for h: String in hints:
		if chain.contains(h):
			return true
	return false


func _allowed(table: Dictionary, scene_path: String, rel: String) -> bool:
	for key: String in table:
		var parts := key.split("|")
		if scene_path.contains(parts[0]) and rel.contains(parts[1]):
			return true
	return false


func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < TOLERANCE and absf(a.g - b.g) < TOLERANCE and absf(a.b - b.b) < TOLERANCE
