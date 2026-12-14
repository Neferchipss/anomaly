extends RefCounted
## #2080: a new effect that nobody warms up freezes the game the first time it shows. Every effect
## scene under `res://vfx` is in `ShaderWarmup.EFFECT_SCENES` or `DRAWN_WITH_LEVEL`, every screen
## shader in `CANVAS_SHADERS`, and the entrance of each enemy in a level is warmed.

const WarmupScript := preload("res://core/shader_warmup.gd")
const SKIP_DIRS: Array[String] = ["dev", "proof", "tests", "demo"]
const SHADER_DIRS: Array[String] = ["res://vfx", "res://shaders/comic", "res://ui", "res://systems"]
const L1_ARENA := "res://levels/level1/l1_a1_dry_cistern.tscn"

var _failed: Array[String] = []


## Stand-in for the `EnemyCodex` autoload.
class SeenCodex:
	extends Node
	var seen: Array[StringName] = []

	func has_seen(id: StringName) -> bool:
		return seen.has(id)


func fail(msg: String) -> void:
	_failed.append(msg)


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)


func test_every_effect_scene_is_warmed() -> void:
	var scenes: Array[String] = []
	_collect("res://vfx", ".tscn", scenes)
	_check(scenes.size() > 5, "found too few effect scenes")
	for path: String in scenes:
		_check(WarmupScript.EFFECT_SCENES.has(path) or WarmupScript.DRAWN_WITH_LEVEL.has(path),
				"%s is not warmed up: add it to ShaderWarmup.EFFECT_SCENES (or DRAWN_WITH_LEVEL if the level tree already has it), or it freezes the game on first use" % path)
	for path: String in WarmupScript.EFFECT_SCENES + Array(WarmupScript.DRAWN_WITH_LEVEL.keys(), TYPE_STRING, &"", null):
		_check(ResourceLoader.exists(path), "the warm-up list names %s, which does not exist" % path)


func test_every_screen_shader_is_warmed() -> void:
	var shaders: Array[String] = []
	for dir: String in SHADER_DIRS:
		_collect(dir, ".gdshader", shaders)
	for path: String in shaders:
		if (load(path) as Shader).get_mode() == Shader.MODE_CANVAS_ITEM:
			_check(WarmupScript.CANVAS_SHADERS.has(path), "%s is not in ShaderWarmup.CANVAS_SHADERS" % path)
	for path: String in WarmupScript.CANVAS_SHADERS:
		_check(ResourceLoader.exists(path), "CANVAS_SHADERS names %s, which does not exist" % path)


func test_entrances_of_unmet_enemies_are_warmed() -> void:
	var arena: Node = (load(L1_ARENA) as PackedScene).instantiate()
	var codex := SeenCodex.new()
	var paths: Array[String] = WarmupScript.warm_scenes(arena, codex)
	_check(paths.has("res://enemies/jackal_claw/hero_shot.tscn"), "Level 1's Jackal Claw entrance is not warmed: %s" % str(paths))
	codex.seen.append(&"jackal_claw")
	_check(not WarmupScript.warm_scenes(arena, codex).has("res://enemies/jackal_claw/hero_shot.tscn"),
			"an entrance the player has seen is still built")
	codex.free()
	arena.free()


## Effects sharing a base script (`vfx/skills/skill_fx.gd`), queued for threaded loading together,
## failed to parse in CI ("Could not resolve class") and stayed broken for the whole run.
func test_warm_up_queues_no_threaded_loads() -> void:
	var source: String = (WarmupScript as GDScript).source_code
	_check(not source.contains("load_threaded"), "shader_warmup.gd loads scenes on threads: use load()")


func _collect(dir: String, suffix: String, into: Array[String]) -> void:
	for entry: String in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			var sub: String = entry.trim_suffix("/")
			if not SKIP_DIRS.has(sub):
				_collect(dir.path_join(sub), suffix, into)
		elif entry.ends_with(suffix) and not entry.get_basename().ends_with("_proof") \
				and not entry.get_basename().ends_with("_demo") and not entry.contains("_proof"):
			into.append(dir.path_join(entry))
