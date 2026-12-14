class_name FeatTracker
extends Node
## Five feats, each worth a skill point once (D-005 proposal A §1, contract `skills`):
##   L1 at least half your kills by weakpoint (judged at `level_completed`)
##   L2 parry 3 attacks (pays at the third)
##   L3 break both of the Drayman's weakpoints, drum and tank, on one Brute in one life (pays at the second)
##   L3 also: kill a Herald with weakpoint damage only (pays at the kill; any body or blast damage spoils that Herald)
##   boss clear the fight without dying (judged at `level_completed`)
## The Herald feat keeps the id `level_4` and the no-death feat `level_5`, so an old save is never paid twice.
## A child of the player. Listens to `Events` (`enemy_killed`, `parry_succeeded`, `player_died`,
## `level_completed`, `arena_started`) plus the `drum_broken` / `tank_detonated` signals of Brutes and the
## `damaged` signal of Heralds, because `Events` has no "weakpoint broken" or per-enemy damage signal.
## Pays through `Skills.award(&"feat:<level_id>", 1)`, which refuses a second payment on the same save.
## The parry and kill counts are saved too, so CONTINUE / LOAD GAME carries them on; a level started fresh
## clears them.
## `status(level_id)` feeds the pause-screen line: `{text, done}`.

const SkillTreeScript := preload("res://core/skill_tree.gd")
const PATH := "user://feats.cfg"
const HEADLESS_PATH := "user://feats_headless.cfg"
const SECTION := "feats"
const GROUP_BRUTE := &"brute"
const GROUP_HERALD := &"herald"
const PARRIES_NEEDED := 3
const WEAKPOINT_KILL_SHARE := 0.5
const BRUTE_PARTS := 2

## The level the feats count for. Empty = worked out from the running scene (`level_id` on the root,
## a `level_N` scene name, or the last `arena_started`). Tests set it.
var level_id: StringName = &""
## Where the paid feats are remembered (for `status`). Tests set it before adding the node.
var save_path: String = ""
## Who pays. Null = the `Skills` autoload.
var skills: Node = null

var _kills: int = 0
var _weakpoint_kills: int = 0
var _parries: int = 0
var _died: bool = false
## Brute instance id -> {part name: true}. Cleared on death: both parts must break in one life.
var _brute_parts: Dictionary = {}
var _tainted_heralds: Dictionary = {}
var _arena_level: int = 0
var _done: Dictionary = {}


func _ready() -> void:
	if save_path == "":
		var headless: bool = DisplayServer.get_name() == "headless"
		if headless and FileAccess.file_exists(HEADLESS_PATH):
			DirAccess.remove_absolute(HEADLESS_PATH)
		save_path = HEADLESS_PATH if headless else PATH
	_load()
	_resume_counts()
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.parry_succeeded.connect(_on_parry_succeeded)
	Events.player_died.connect(_on_player_died)
	Events.level_completed.connect(_on_level_completed)
	Events.arena_started.connect(_on_arena_started)
	var tree: SceneTree = get_tree()
	tree.node_added.connect(_on_node_added)
	for node: Node in tree.get_nodes_in_group(GROUP_BRUTE):
		_watch(node)
	for node: Node in tree.get_nodes_in_group(GROUP_HERALD):
		_watch(node)


func _exit_tree() -> void:
	Events.enemy_killed.disconnect(_on_enemy_killed)
	Events.parry_succeeded.disconnect(_on_parry_succeeded)
	Events.player_died.disconnect(_on_player_died)
	Events.level_completed.disconnect(_on_level_completed)
	Events.arena_started.disconnect(_on_arena_started)
	var tree: SceneTree = get_tree()
	if tree != null and tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)


## What the pause screen shows for `for_level`: a line and whether the feat is already paid.
func status(for_level: StringName) -> Dictionary:
	var done: bool = _done.has(for_level)
	var text: String = ""
	match for_level:
		&"level_1":
			text = "Make at least half your kills weakpoint kills"
			if not done:
				text += " (%d of %d)" % [_weakpoint_kills, _kills]
		&"level_2":
			text = "Parry 3 attacks"
			if not done:
				text += " (%d of %d)" % [mini(_parries, PARRIES_NEEDED), PARRIES_NEEDED]
		&"level_3":
			text = "Break both of the Drayman's weakpoints"
			text += " (earned)" if done else " (%d of %d)" % [_most_brute_parts(), BRUTE_PARTS]
			var herald_done: bool = _done.has(&"level_4")
			text += "; Kill a Tannoy with weakpoint damage only"
			if herald_done:
				text += " (earned)"
			done = done and herald_done
		&"level_4":
			text = "Kill a Tannoy with weakpoint damage only"
		&"level_5":
			text = "Clear the level without dying"
			if not done and _died:
				text += " (failed)"
		&"boss":
			done = _done.has(&"level_5")
			text = "Clear the level without dying"
			if not done and _died:
				text += " (failed)"
	return {"text": text, "done": done}


func _on_enemy_killed(enemy: Node, by_weakpoint: bool) -> void:
	var level: StringName = _level()
	if level == &"level_3" and enemy != null and enemy.is_in_group(GROUP_HERALD):
		if by_weakpoint and not _tainted_heralds.has(enemy.get_instance_id()):
			_pay(&"level_4")
	if level == &"level_1":
		_kills += 1
		if by_weakpoint:
			_weakpoint_kills += 1
		_save()


func _on_parry_succeeded(_attacker: Node) -> void:
	if _level() != &"level_2":
		return
	_parries += 1
	_save()
	if _parries >= PARRIES_NEEDED:
		_pay(&"level_2")


func _on_player_died() -> void:
	_died = true
	_brute_parts.clear()


func _on_level_completed(completed: StringName, _time_sec: float) -> void:
	if completed == &"level_1":
		if _kills > 0 and float(_weakpoint_kills) >= float(_kills) * WEAKPOINT_KILL_SHARE:
			_pay(&"level_1")
	elif completed == &"boss":
		if not _died:
			_pay(&"level_5")


func _on_arena_started(arena_id: StringName) -> void:
	var level: int = SkillTreeScript.level_of_arena(arena_id)
	if level > 0:
		_arena_level = level


func _on_node_added(node: Node) -> void:
	# Groups are joined in `_ready`, after `node_added`.
	# By id: a node freed in the frame it was added can't be passed to a deferred call.
	_watch_later.call_deferred(node.get_instance_id())


func _watch_later(node_id: int) -> void:
	var node := instance_from_id(node_id) as Node
	if node != null and node.is_inside_tree():
		_watch(node)


func _watch(node: Node) -> void:
	if node.has_meta(&"feat_watched"):
		return
	if node.is_in_group(GROUP_BRUTE) and node.has_signal(&"drum_broken") and node.has_signal(&"tank_detonated"):
		node.set_meta(&"feat_watched", true)
		node.connect(&"drum_broken", _on_brute_part.bind(&"drum", node.get_instance_id()))
		node.connect(&"tank_detonated", _on_tank_detonated.bind(node.get_instance_id()))
	elif node.is_in_group(GROUP_HERALD) and node.has_signal(&"damaged"):
		node.set_meta(&"feat_watched", true)
		node.connect(&"damaged", _on_herald_damaged.bind(node.get_instance_id()))


func _on_tank_detonated(_damage: float, brute_id: int) -> void:
	_on_brute_part(&"tank", brute_id)


func _on_herald_damaged(amount: float, _source: Node, is_weakpoint: bool, herald_id: int) -> void:
	if amount > 0.0 and not is_weakpoint:
		_tainted_heralds[herald_id] = true


func _on_brute_part(part: StringName, brute_id: int) -> void:
	if _level() != &"level_3":
		return
	var parts: Dictionary = _brute_parts.get_or_add(brute_id, {})
	parts[part] = true
	if parts.size() >= BRUTE_PARTS:
		_pay(&"level_3")


## The most parts broken on one Brute that still exists.
func _most_brute_parts() -> int:
	var most: int = 0
	for brute_id: int in _brute_parts:
		if is_instance_id_valid(brute_id):
			most = maxi(most, (_brute_parts[brute_id] as Dictionary).size())
	return most


func _level() -> StringName:
	if level_id != &"":
		return level_id
	var tree: SceneTree = get_tree() if is_inside_tree() else null
	var scene: Node = tree.current_scene if tree != null else null
	if scene != null:
		var from_root: Variant = scene.get(&"level_id")
		if (from_root is StringName or from_root is String) and String(from_root) != "":
			return StringName(from_root)
		var digits: String = scene.name.to_lower().trim_prefix("level_").trim_prefix("level")
		if digits.length() == 1 and digits.is_valid_int():
			return StringName("level_" + digits)
	if _arena_level > 0:
		return StringName("level_%d" % _arena_level)
	return &""


func _pay(for_level: StringName) -> void:
	if _done.has(for_level):
		return
	# Borrowed Time (Mercy on): Skills.award refuses, so do not mark the feat done either.
	var bad_ideas: Node = get_node_or_null(^"/root/BadIdeas") if is_inside_tree() else null
	if bad_ideas != null and bool(bad_ideas.call(&"borrowed_time")):
		return
	_done[for_level] = true
	_save()
	var bank: Node = skills if skills != null else get_node_or_null(^"/root/Skills")
	if bank != null:
		bank.call(&"award", StringName("feat:" + String(for_level)), 1)


func _load() -> void:
	var cfg: ConfigFile = SafeSave.read_config(save_path)
	if cfg == null:
		return
	var done: Variant = cfg.get_value(SECTION, "done", [])
	if done is Array:
		for item: Variant in done:
			if item is String or item is StringName:
				_done[StringName(item)] = true


## Reads the counts back when this level is being resumed from a save (`SaveSlots._pending` is still set in
## `_ready`). Otherwise the level starts fresh, and counts left by an older run are cleared so that the next
## checkpoint does not carry them.
func _resume_counts() -> void:
	var cfg: ConfigFile = SafeSave.read_config(save_path)
	if cfg == null or not cfg.has_section_key(SECTION, "level"):
		return
	var saved := StringName(str(cfg.get_value(SECTION, "level")))
	var pending: Dictionary = SaveSlots.get(&"_pending")
	var resumed: StringName = SkillFeats.level_id_for_path(String(pending.get("level", "")))
	if resumed != &"" and resumed == saved and (level_id == &"" or level_id == resumed):
		_kills = int(cfg.get_value(SECTION, "kills", 0))
		_weakpoint_kills = int(cfg.get_value(SECTION, "weakpoint_kills", 0))
		_parries = int(cfg.get_value(SECTION, "parries", 0))
	else:
		_save()


func _save() -> void:
	var cfg := ConfigFile.new()
	var done: Array[String] = []
	for id: StringName in _done:
		done.append(String(id))
	cfg.set_value(SECTION, "done", done)
	cfg.set_value(SECTION, "level", String(_level()))
	cfg.set_value(SECTION, "kills", _kills)
	cfg.set_value(SECTION, "weakpoint_kills", _weakpoint_kills)
	cfg.set_value(SECTION, "parries", _parries)
	SafeSave.write_config(cfg, save_path)
