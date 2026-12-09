class_name SkillFeats
extends RefCounted
## Per-level feat text (D-005 proposal A §1) and whether `Skills` has paid it (`feat:<level_id>`).

const FEATS: Dictionary[StringName, String] = {
	&"level_1": "Get at least half your kills by weakpoint",
	&"level_2": "Parry 3 attacks",
	&"level_3": "Break both of the Brute's weakpoints",
	&"level_4": "Kill a Herald by weakpoint damage only",
	&"level_5": "Clear it without dying",
}
const NO_FEAT_TEXT := "No feat in this level"


static func has_feat(level_id: StringName) -> bool:
	return FEATS.has(level_id)


static func feat_text(level_id: StringName) -> String:
	return FEATS.get(level_id, NO_FEAT_TEXT)


## `Skills` has paid `&"feat:<level_id>"`. Without the autoload (bare rigs) nothing is earned.
static func is_earned(level_id: StringName) -> bool:
	var skills: Node = _skills()
	if skills == null or not has_feat(level_id):
		return false
	var source := StringName("feat:" + String(level_id))
	if skills.has_method(&"has_paid"):
		return bool(skills.call(&"has_paid", source))
	var paid: Variant = skills.get(&"_paid")
	return paid is Dictionary and (paid as Dictionary).has(source)


## `level_3` from a scene path like `res://levels/level3/level3.tscn`; `&""` if it is not a level.
static func level_id_for_path(path: String) -> StringName:
	var rx := RegEx.create_from_string("levels/level(\\d)/")
	var m: RegExMatch = rx.search(path)
	return StringName("level_" + m.get_string(1)) if m != null else &""


static func _skills() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null(^"Skills") if loop != null else null
