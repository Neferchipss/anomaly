extends RefCounted
## #702: "built, merged, never wired in" must not happen again. Every `.tscn` under the player-facing
## effect folders has to be referenced by a non-test, non-dev resource or script (or `project.godot`
## autoloads), by its `res://` path or its `class_name`. Anything deliberately unreferenced is listed
## in ALLOWED_ORPHANS with a reason.

const SCAN_DIRS: Array[String] = ["res://vfx", "res://audio", "res://ui", "res://feel", "res://weapons"]
const SKIP_DIRS: Array[String] = ["dev", "proof", "tests", "demo"]
const REF_EXTS: Array[String] = ["gd", "tscn", "tres"]

## res:// path -> one-line reason it is allowed to be unreferenced.
## Add an entry only with a real reason; the better fix is to wire the scene in.
## An entry that turns out to be referenced fails the test, so the list never hides a scene that
## gets unwired again. (#1634 removed weapon_audio, ledger_audio and pause_menu once they were wired.)
const ALLOWED_ORPHANS: Dictionary = {
	"res://ui/kit/kit_sheet.tscn": "design sheet with every piece of the UI kit, opened in the editor and by its proof",
	"res://weapons/gun_display.tscn": "the gun on show (#2028), waiting for the item screens (#2034), which remove this line",
}
## Folder -> the file that will use its scenes. Scenes there are excused only until that file exists, so parts can
## land before the thing they belong to, and the check comes back by itself.
const PARTS_BEFORE_WHOLE: Dictionary = {
	"res://ui/cinematic/opening/": "res://ui/cinematic/opening/opening.tres",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_orphan_scenes() -> void:
	var scenes: Array[String] = []
	for dir: String in SCAN_DIRS:
		_collect_scenes(dir, scenes)
	_check(scenes.size() > 0, "found no scenes to check")
	var corpus: Array[String] = _read_reference_files()
	var orphans: Array[String] = []
	for scene: String in scenes:
		if ALLOWED_ORPHANS.has(scene) or _waits_for_whole(scene):
			continue
		if not _is_referenced(scene, corpus):
			orphans.append(scene)
	for scene: String in orphans:
		fail("%s is never instanced or preloaded by game code, scenes or autoloads. Wire it in (see CombatFx) or add it to ALLOWED_ORPHANS with a reason." % scene)
	for scene: String in ALLOWED_ORPHANS:
		_check(FileAccess.file_exists(scene), "ALLOWED_ORPHANS lists %s, which does not exist" % scene)
		_check(not String(ALLOWED_ORPHANS[scene]).strip_edges().is_empty(), "ALLOWED_ORPHANS entry %s needs a reason" % scene)
		_check(not _is_referenced(scene, corpus), "ALLOWED_ORPHANS lists %s, but it is referenced now. Remove the entry so the test notices if it gets unwired again." % scene)
	print("orphan scenes: %d scenes checked, %d orphans" % [scenes.size(), orphans.size()])


## The combat effects must stay reachable from the running game: autoload line present and complete.
func test_combat_fx_autoload_registered() -> void:
	var path: String = String(ProjectSettings.get_setting("autoload/CombatFx", ""))
	_check(path == "*res://core/combat_fx.tscn", "autoload CombatFx missing or wrong: '%s'" % path)
	var fx: PackedScene = load("res://core/combat_fx.tscn") as PackedScene
	_check(fx != null, "combat_fx.tscn does not load")
	if fx == null:
		return
	var src: String = FileAccess.get_file_as_string("res://core/combat_fx.gd")
	for scene: String in ["gunfire/gunfire_vfx", "explosion/explosion_vfx", "gore/gore_vfx", "grapple/grapple_fx", "rage/rage_overlay"]:
		_check(src.contains("res://vfx/%s.tscn" % scene), "CombatFx does not instance %s" % scene)
	_check(src.contains("res://audio/combat_audio.tscn"), "CombatFx does not instance combat_audio")


func test_combat_fx_runtime_children_and_guard() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var fx: Node = tree.root.get_node_or_null(^"CombatFx")
	_check(fx != null, "CombatFx autoload is not on the root")
	if fx == null:
		return
	# A targeted run can reach this test before the autoload's first frame. Wait whole frames, not for
	# `ready`: right after `ready` the root is still setting up children and refuses add_child.
	while not fx.is_node_ready():
		await tree.process_frame
	# (Earlier suites may have a local copy in the tree, which parks the matching child: only check ownership.)
	_check(fx._owned.size() == fx.EFFECT_SCENES.size(), "CombatFx owns %d effects, expected %d" % [fx._owned.size(), fx.EFFECT_SCENES.size()])
	# A local copy (proof / dev scene) takes over: the autoload's copy steps aside, then returns.
	var path: String = "res://vfx/gunfire/gunfire_vfx.tscn"
	var local: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(local)
	await tree.process_frame
	await tree.process_frame
	_check(not fx.is_effect_active(path), "CombatFx kept its GunfireVfx next to a local copy (double flashes)")
	tree.root.remove_child(local)
	local.free()
	await tree.process_frame
	await tree.process_frame
	_check(fx.is_effect_active(path), "CombatFx did not restore GunfireVfx after the local copy left")


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fail(msg)


func _collect_scenes(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		if sub in SKIP_DIRS:
			continue
		_collect_scenes(dir_path.path_join(sub), out)
	for file: String in dir.get_files():
		# `*_proof.tscn` / `*_demo.tscn` (and numbered variants like `option_proof_0.tscn`) are proof and
		# dev scenes even when they sit beside the real thing.
		if file.ends_with(".tscn") and not _is_proof_or_demo(file.get_basename()):
			out.append(dir_path.path_join(file))


func _is_proof_or_demo(basename: String) -> bool:
	for tag: String in ["_proof", "_demo"]:
		if basename.ends_with(tag):
			return true
		var at: int = basename.rfind(tag + "_")
		if at >= 0 and basename.substr(at + tag.length() + 1).is_valid_int():
			return true
	return false


## Text of every non-test, non-dev, non-proof .gd/.tscn/.tres plus project.godot.
func _read_reference_files() -> Array[String]:
	var out: Array[String] = []
	out.append(FileAccess.get_file_as_string("res://project.godot"))
	_read_dir("res://", out)
	return out


func _read_dir(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		if sub in SKIP_DIRS or sub.begins_with(".") or sub == "addons" or sub == "art":
			continue
		_read_dir(dir_path.path_join(sub), out)
	for file: String in dir.get_files():
		if file.get_extension() in REF_EXTS and not file.get_basename().ends_with("_proof") and not file.get_basename().ends_with("_demo"):
			out.append(FileAccess.get_file_as_string(dir_path.path_join(file)))


func _waits_for_whole(scene: String) -> bool:
	for dir: String in PARTS_BEFORE_WHOLE:
		if scene.begins_with(dir) and not FileAccess.file_exists(PARTS_BEFORE_WHOLE[dir]):
			return true
	return false


func _is_referenced(scene: String, corpus: Array[String]) -> bool:
	var own_script: String = scene.get_basename() + ".gd"
	var class_names: Array[String] = _class_names_of(own_script)
	for text: String in corpus:
		if text.contains(scene):
			return true
		for cn: String in class_names:
			if text.contains(cn + ".new") or text.contains(": " + cn) or text.contains("as " + cn):
				return true
	return false


func _class_names_of(script_path: String) -> Array[String]:
	var names: Array[String] = []
	if not FileAccess.file_exists(script_path):
		return names
	for line: String in FileAccess.get_file_as_string(script_path).split("\n"):
		if line.begins_with("class_name "):
			names.append(line.substr(11).strip_edges().split(" ")[0])
			break
	return names
