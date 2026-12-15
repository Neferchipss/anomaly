extends "res://ui/hud/first_use_hints.gd"
## The one-time "jump mid-pull" line (D-009 a, #2043), shown when a Skyline node is owned and the grapple
## is available. Same look, timing, pause rules and save (`Progress.hints_shown`) as the other first-use
## hints; it lives under the player and only ever shows its own line. Its parent is a full-screen root
## scaled like the HUD's, so both lines share one spot at any window size (#2187).

const SkillTreeScript := preload("res://core/skill_tree.gd")
const HudScript := preload("res://ui/hud/hud.gd")
const ID := &"release"


func _ready() -> void:
	super()
	name = "ReleaseHint"
	add_to_group(RELEASE_GROUP)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func _fit_to_viewport() -> void:
	HudScript.fit_to_design(get_parent() as Control, get_viewport().get_visible_rect().size)


## The HUD calls this when a menu covers it or leaves. It hides the root, not this label, whose own
## visibility says whether the line is running.
func set_covered(covered: bool) -> void:
	(get_parent() as Control).visible = not covered


func text_for(id: StringName) -> String:
	if id != ID:
		return ""
	return "[%s] JUMP MID-PULL TO RELEASE AND RISE" % InputGlyphsScript.get_action_label(
			&"jump", InputGlyphsScript.using_gamepad(get_tree()))


## The parent's own ids (`IDS`) stay with the HUD's line: this one shows `release` only.
func try_show(id: StringName) -> bool:
	if id != ID or not lessons_on() or _save().has_shown_hint(id) or is_showing():
		return false
	if not is_inside_tree() or get_tree().paused:
		return false
	var lesson: Node = get_tree().get_first_node_in_group(LESSON_GROUP)
	if lesson != null and lesson.call(&"current_id") != &"":
		return false
	for hud: Node in get_tree().get_nodes_in_group(HudScript.GROUP):
		if bool(hud.call(&"is_covered_by_menu")):
			return false
	# Both sit in the same place, and neither starts on the red damage frame.
	var line: Node = get_tree().root.find_child("FirstUseHints", true, false)
	if line != null and (bool(line.call(&"is_showing")) or bool(line.call(&"_flashing"))):
		return false
	_save().mark_hint_shown(id)
	_current = id
	_time_left = SHOW_SECONDS
	text = text_for(id)
	visible = true
	modulate.a = 0.0
	return true


## Polled while unpaused, so a node bought in the Upgrades screen shows once play resumes.
func _process(delta: float) -> void:
	step(delta)
	if not get_tree().paused and _owns_skyline_node() and Skills.is_tool_available(&"grapple"):
		try_show(ID)


func _owns_skyline_node() -> bool:
	for id: StringName in Skills.owned_ids():
		if SkillTreeScript.get_def(id).get("column") == SkillTreeScript.SKYLINE:
			return true
	return false
