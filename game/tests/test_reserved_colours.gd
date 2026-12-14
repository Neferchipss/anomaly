extends RefCounted
## Reserved gameplay colours (kb/art-bible.md → Reserved colours) are never decoration.
## Reads every level scene's saved state (PackedScene.get_state(), nothing is instanced) and
## fails when a colour in a node property, a sub-resource, or a material parameter sits within
## DISTANCE of one of the reserved colours. Real gameplay uses go in ALLOWED.

const LEVELS_ROOT := "res://levels"
## Euclidean distance in RGB on a 0-1 scale.
const DISTANCE := 0.08
## How deep into nested resources (material -> texture -> ...) the walk goes.
const MAX_DEPTH := 4
const RESERVED := {
	"weakpoint amber": Color("#ffb21f"),
	"parry cyan": Color("#36f0ff"),
	"Rage red": Color("#ff2d3a"),
	"grapple acid green": Color("#9dff4a"),
}
## "res://levels/...tscn:<node path>/<property>" -> why this use is a gameplay use.
const ALLOWED := {
	"res://levels/props/practice_target.tscn:Head/Mesh/mesh.material.emission": "the practice target's head is a real weakpoint: the onboarding teaches amber = aim here",
	"res://levels/props/grapple_point.tscn:SignifierRing/mesh.material.shader_parameter/highlight_color": "grapple point ring glows acid green while the player is in range (art bible: grapple point in range)",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level_colours_avoid_reserved_gameplay_colours() -> void:
	var scenes: Array[String] = []
	_collect_scenes(LEVELS_ROOT, scenes)
	if scenes.is_empty():
		fail("no .tscn under %s: the check would pass with nothing to check" % LEVELS_ROOT)
		return

	var colours_checked := 0
	var seen_keys := {}
	var allowed_lines: Array[String] = []
	for scene_path: String in scenes:
		var packed := load(scene_path) as PackedScene
		if packed == null:
			fail("%s did not load as a PackedScene" % scene_path)
			continue
		var state := packed.get_state()
		for node_index in state.get_node_count():
			var node_path := String(state.get_node_path(node_index)).trim_prefix("./")
			if node_path == ".":
				node_path = "(root)"
			for prop_index in state.get_node_property_count(node_index):
				var prop := String(state.get_node_property_name(node_index, prop_index))
				var value: Variant = state.get_node_property_value(node_index, prop_index)
				var found: Array[Dictionary] = []
				_walk(value, "%s:%s/%s" % [scene_path, node_path, prop], 0, found)
				colours_checked += found.size()
				for item: Dictionary in found:
					var key: String = item["key"]
					seen_keys[key] = true
					var hit := _reserved_hit(item["colour"])
					if hit.is_empty():
						continue
					var line := "%s  %s ~ %s (distance %.3f)" % [key, _hex(item["colour"]), hit["name"], hit["distance"]]
					if ALLOWED.has(key):
						allowed_lines.append(line)
					else:
						fail("%s is a reserved gameplay colour, not decoration; add to ALLOWED if it is a real gameplay use" % line)

	if colours_checked == 0:
		fail("no colours found under %s: the walk is broken or the levels are empty" % LEVELS_ROOT)

	for key: String in ALLOWED:
		if not seen_keys.has(key):
			fail("ALLOWED entry %s matches no colour in the levels any more: remove it" % key)

	print("reserved colours: %d level colours checked in %d scenes" % [colours_checked, scenes.size()])
	print("reserved colours: %d allowlisted hit(s)" % allowed_lines.size())
	for line: String in allowed_lines:
		print("  ALLOWED %s  (%s)" % [line, ALLOWED[line.get_slice("  ", 0)]])


## Collects every Color (and PackedColorArray entry) reachable from value, as {key, colour}.
func _walk(value: Variant, key: String, depth: int, found: Array[Dictionary]) -> void:
	match typeof(value):
		TYPE_COLOR:
			found.append({"key": key, "colour": value})
		TYPE_PACKED_COLOR_ARRAY:
			var colours: PackedColorArray = value
			for i in colours.size():
				found.append({"key": "%s[%d]" % [key, i], "colour": colours[i]})
		TYPE_OBJECT:
			if value is Resource and depth < MAX_DEPTH:
				_walk_resource(value as Resource, key, depth, found)


func _walk_resource(res: Resource, key: String, depth: int, found: Array[Dictionary]) -> void:
	# Material colour parameters (albedo, emission, ShaderMaterial shader_parameter/*) all show up
	# as properties of the resource; the script itself carries no level colours.
	for info: Dictionary in res.get_property_list():
		var prop := String(info["name"])
		if prop == "script" or prop.is_empty():
			continue
		var prop_type := int(info["type"])
		if prop_type != TYPE_COLOR and prop_type != TYPE_PACKED_COLOR_ARRAY and prop_type != TYPE_OBJECT:
			continue
		var prop_value: Variant = res.get(prop)
		# A shared resource may still point at an object an earlier test file has freed.
		if prop_type == TYPE_OBJECT and not (is_instance_valid(prop_value) and prop_value is Resource):
			continue
		_walk(prop_value, "%s.%s" % [key, prop], depth + 1, found)


## First reserved colour within DISTANCE of colour, or {} when there is none.
func _reserved_hit(colour: Color) -> Dictionary:
	var here := Vector3(colour.r, colour.g, colour.b)
	for reserved_name: String in RESERVED:
		var reserved: Color = RESERVED[reserved_name]
		var distance := here.distance_to(Vector3(reserved.r, reserved.g, reserved.b))
		if distance < DISTANCE:
			return {"name": reserved_name, "distance": distance}
	return {}


func _hex(colour: Color) -> String:
	return "#%02x%02x%02x" % [roundi(colour.r * 255.0), roundi(colour.g * 255.0), roundi(colour.b * 255.0)]


func _collect_scenes(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if not entry.begins_with("."):
			var full := "%s/%s" % [dir_path, entry]
			if dir.current_is_dir():
				_collect_scenes(full, out)
			elif entry.ends_with(".tscn"):
				out.append(full)
		entry = dir.get_next()
	dir.list_dir_end()
