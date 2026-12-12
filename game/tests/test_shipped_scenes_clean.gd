extends RefCounted

## Guard for the shipped reference graph: real levels, the menu, the player, ui/, enemies/ and
## the arena kit must not depend on dev/, proof/, *_proof.*, *_demo.* files or the m2/test rooms.

const MainMenuScript := preload("res://ui/menu/main_menu.gd")

const BANNED_PARTS: Array[String] = ["/dev/", "/proof/", "_proof.", "_demo.", "res://levels/m2/", "res://levels/test/"]
const EXTS: Array[String] = ["tscn", "tres", "gd"]

## root -> [allowed dependency paths]. One comment per entry saying why it is allowed.
const ALLOWED: Dictionary = {
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


static func _is_banned(path: String) -> bool:
	for part in BANNED_PARTS:
		if path.contains(part):
			return true
	return false


## Path of one get_dependencies() entry ("uid://..::Type::res://x" or "res://x").
static func _dep_path(entry: String) -> String:
	var parts := entry.split("::")
	var p: String = parts[parts.size() - 1]
	if p.begins_with("uid://"):
		var id := ResourceUID.text_to_id(p)
		if ResourceUID.has_id(id):
			return ResourceUID.get_id_path(id)
	return p


## Returns every banned path reachable from root (sorted, unique).
static func find_banned(root: String) -> Array[String]:
	var found: Array[String] = []
	var visited := {}
	var stack: Array[String] = [root]
	while not stack.is_empty():
		var cur: String = stack.pop_back()
		if visited.has(cur):
			continue
		visited[cur] = true
		if not ResourceLoader.exists(cur):
			continue
		for entry in ResourceLoader.get_dependencies(cur):
			var dep := _dep_path(entry)
			if not dep.begins_with("res://") or not EXTS.has(dep.get_extension()):
				continue
			if _is_banned(dep):
				if not found.has(dep):
					found.append(dep)
				continue
			stack.append(dep)
	found.sort()
	return found


static func _scenes_under(dir_path: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	for sub in d.get_directories():
		if sub == "proof" or sub == "dev":
			continue
		_scenes_under(dir_path.path_join(sub), out)
	for f in d.get_files():
		if f.ends_with(".tscn") and not _is_banned(dir_path.path_join(f)) and not f.contains("_proof") and not f.contains("_demo"):
			out.append(dir_path.path_join(f))


func _roots() -> Array[String]:
	var roots: Array[String] = []
	roots.append(String(ProjectSettings.get_setting("application/run/main_scene", "")))
	for entry: Dictionary in MainMenuScript.LEVEL_CATALOG:
		var p: String = String(entry.get("path", ""))
		if not p.is_empty():
			roots.append(p)
	roots.append("res://player/player.tscn")
	_scenes_under("res://ui", roots)
	_scenes_under("res://enemies", roots)
	_scenes_under("res://levels/arena", roots)
	var uniq: Array[String] = []
	for r in roots:
		if not r.is_empty() and not uniq.has(r):
			uniq.append(r)
	return uniq


func test_shipped_roots_do_not_reference_dev_or_proof() -> void:
	var roots := _roots()
	if roots.size() < 5:
		fail("expected at least 5 roots, got %d" % roots.size())
	for root in roots:
		var allowed: Array = ALLOWED.get(root, [])
		for bad in find_banned(root):
			if not allowed.has(bad):
				fail("%s depends on %s (dev/proof/demo/test-room content must not ship)" % [root, bad])


func test_checker_flags_a_dev_dependency() -> void:
	var path := "user://shipped_clean_probe.tscn"
	var holder := Node.new()
	var child: Node = (load("res://weapons/dev/target_dummy.tscn") as PackedScene).instantiate()
	holder.add_child(child)
	child.owner = holder
	var packed := PackedScene.new()
	packed.pack(holder)
	holder.free()
	if ResourceSaver.save(packed, path) != OK:
		fail("could not save probe scene")
		return
	var banned := find_banned(path)
	if not banned.has("res://weapons/dev/target_dummy.tscn"):
		fail("checker did not flag the dev dummy in a probe scene; got %s" % [banned])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
