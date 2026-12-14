extends Label
## The one guided-lesson prompt (#1955), a child of the HUD. Level 1's street drives it step by step
## (`levels/level1/opening_lessons.gd`); it runs the tool lessons itself (grapple, Volley, satchel,
## Rage, Rage dash) from the `Events` bus, in whatever level the tool is given.
##
## A lesson ends when the move is done once, or when the player walks on. It gets a stronger hint after
## `STRONG_AFTER_S`, and is saved as `lesson_<id>` in `Progress.hints_shown`, so it never comes back.
## Options -> TUTORIAL PROMPTS turns them off.

const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const ProgressScript := preload("res://player/progress.gd")
const SettingsScript := preload("res://ui/options/settings.gd")

const GROUP := &"lesson_prompt"
const STRONG_AFTER_S := 20.0
## A tool lesson is skipped once the player is this far from where it started.
const WALK_ON_M := 30.0
## Rage is earned mid-fight, so only leaving the whole arena behind skips it.
const RAGE_WALK_ON_M := 60.0
const FONT_SIZE := 21
const STRONG_FONT_SIZE := 24
## Lessons the street does not drive: they end by their event or by walking away.
const TOOL_LESSONS: Array[StringName] = [&"grapple", &"volley", &"satchel", &"rage", &"dash"]
## A first-use hint that says the same thing as a lesson.
const SAME_HINT: Dictionary[StringName, StringName] = {
	&"parry": &"parry", &"satchel": &"satchel", &"dash": &"dash",
}

## Replaceable for tests; defaults to the shared save.
var progress: ProgressScript
## The HUD's `ToolGetCard`: the prompt waits while the card names the same controls.
var card: Node

var _gamepad: bool = false
var _current: StringName = &""
var _elapsed: float = 0.0
var _strong: bool = false
## Held on the parry lesson's one slowed swing (#2290), and how many parries it has had.
var _urgent: bool = false
var _parries: int = 0
var _parries_needed: int = 0
var _start: Vector3 = Vector3.INF
var _satchels: int = -1
var _threw: bool = false
var _dash: Node


func _ready() -> void:
	name = "LessonPrompt"
	add_to_group(&"lesson_prompt")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	anchor_left = 0.0
	anchor_right = 1.0
	offset_left = 0.0
	offset_right = 0.0
	# Upper third: clear of the centre third (`kb/references/hud-prompts.md`), the grapple prompt
	# below it and the first-use hint line at the bottom.
	offset_top = 150.0
	offset_bottom = 196.0
	HudPlate.behind_text(self)
	add_theme_font_size_override(&"font_size", FONT_SIZE)
	visible = false
	Events.tool_unlocked.connect(_on_tool_unlocked)
	Events.grapple_started.connect(func(_point: Node3D) -> void: finish(&"grapple"))
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.satchels_changed.connect(_on_satchels_changed)
	Events.explosion.connect(_on_explosion)
	Events.rage_changed.connect(_on_rage_changed)
	Events.rage_activated.connect(_on_rage_activated)
	Events.rage_ended.connect(_on_rage_ended)
	InputGlyphsScript.watch(self, _refresh)


func set_gamepad(gamepad: bool) -> void:
	_gamepad = gamepad
	_refresh()


func enabled() -> bool:
	return bool(SettingsScript.shared().get_value(&"lessons"))


func save_data() -> ProgressScript:
	return progress if progress != null else ProgressScript.shared()


func current_id() -> StringName:
	return _current


func is_done(id: StringName) -> bool:
	return save_data().has_shown_hint(StringName("lesson_%s" % id))


## Takes the prompt down without ending the lesson.
func hide_step() -> void:
	_current = &""
	visible = false
	text = ""


## The parry lesson: time is held, press now.
func set_urgent(on: bool) -> void:
	_urgent = on
	_refresh()


func set_parry_count(count: int, needed: int) -> void:
	_parries = count
	_parries_needed = needed
	_refresh()


## Puts up lesson `id` (again is fine: its timer keeps running).
func show_step(id: StringName) -> void:
	if not enabled() or is_done(id) or _current == id:
		return
	_current = id
	_elapsed = 0.0
	_strong = false
	_start = Vector3.INF
	_threw = false
	# The lesson teaches it, so the one-line first-use hint must not say it again. Parry keeps its
	# hint for a player who walks past the practice swing.
	if SAME_HINT.has(id) and id != &"parry":
		save_data().mark_hint_shown(SAME_HINT[id])
	visible = not _card_up()
	_refresh()


## The move was done, or the player walked on: never shown again.
func finish(id: StringName) -> void:
	if not enabled():
		return
	save_data().mark_hint_shown(StringName("lesson_%s" % id))
	if _current != id:
		return
	_current = &""
	visible = false
	text = ""


## `performed` variant of `finish` for a move that also covers a first-use hint.
func complete(id: StringName) -> void:
	finish(id)
	if enabled() and SAME_HINT.has(id):
		save_data().mark_hint_shown(SAME_HINT[id])


func text_for(id: StringName, strong: bool = false) -> String:
	var g: bool = _gamepad
	match id:
		&"move":
			if g:
				return "PUSH THE LEFT STICK TO WALK · THE RIGHT STICK TO LOOK AROUND" if strong \
						else "LEFT STICK MOVE · RIGHT STICK LOOK"
			var keys: String = "[%s] [%s] [%s] [%s]" % [_key(&"move_forward"), _key(&"move_left"),
					_key(&"move_back"), _key(&"move_right")]
			return ("HOLD %s TO WALK · MOVE THE MOUSE TO LOOK AROUND" if strong else "%s MOVE · MOUSE LOOK") % keys
		&"jump":
			return ("RUN AT THE WALL AND PRESS [%s]" if strong else "[%s] JUMP") % _key(&"jump")
		&"shoot":
			return ("AIM AT A SCRAP TARGET AND PRESS [%s]" if strong else "[%s] SHOOT THE TARGETS") % _key(&"fire")
		&"weakpoint":
			return ("PUT THE CROSSHAIR ON THE GLOWING AMBER PLATE AND PRESS [%s]" if strong \
					else "[%s] HIT THE AMBER WEAKPOINT") % _key(&"fire")
		&"reload":
			return ("PRESS [%s] TO RELOAD, OR [%s] TO CHANGE WEAPON" if strong else "[%s] RELOAD · [%s] SWAP") \
					% [_key(&"reload"), _key(&"mode_next")]
		&"parry":
			if _urgent:
				return "PRESS [%s] NOW" % _key(&"parry")
			var line: String = ("STAND AT THE GATE, FACE THE CLAW AND PRESS [%s] AS IT FLASHES CYAN" if strong \
					else "[%s] PARRY THE CYAN FLASH") % _key(&"parry")
			return line if _parries == 0 else "%s · %d/%d" % [line, _parries, _parries_needed]
		&"padlock":
			return ("AIM AT THE AMBER DISC ON THE PADLOCK AND PRESS [%s]" if strong \
					else "[%s] SHOOT THE PADLOCK") % _key(&"fire")
		&"grapple":
			return ("LOOK AT A RING UNTIL IT LIGHTS GREEN, THEN PRESS [%s]" if strong \
					else "[%s] GRAPPLE TO A RING") % _key(&"grapple")
		&"volley":
			return ("PRESS [%s] FOR THE VOLLEY GUN, THEN [%s] TO FIRE" if strong else "[%s] VOLLEY · [%s] FIRE") \
					% [_key(&"mode_volley"), _key(&"fire")]
		&"satchel":
			var key: String = _key(&"satchel")
			return ("PRESS [%s] TO THROW, WAIT, THEN PRESS [%s] TO BLOW IT UP" if strong \
					else "[%s] THROW · [%s] AGAIN TO BLOW") % [key, key]
		&"rage":
			return ("YOUR RAGE BAR IS FULL: PRESS [%s] NOW" if strong else "[%s] UNLEASH RAGE") % _key(&"rage")
		&"dash":
			return ("WHILE THE SCREEN BURNS, PRESS [%s] TO BURST FORWARD" if strong else "[%s] DASH WHILE RAGING") \
					% _key(&"dash")
	return ""


func _key(action: StringName) -> String:
	return InputGlyphsScript.get_action_label(action, _gamepad)


func _refresh() -> void:
	if _current == &"":
		return
	text = text_for(_current, _strong)
	add_theme_font_size_override(&"font_size", STRONG_FONT_SIZE if _strong or _urgent else FONT_SIZE)


func _card_up() -> bool:
	if card == null or not is_instance_valid(card):
		return false
	# A tool's plate hides only that tool's lesson (#2333).
	if card.has_method(&"covers"):
		return bool(card.call(&"covers", _current))
	return bool(card.call(&"is_showing"))


func _process(delta: float) -> void:
	if not get_tree().paused:
		step(delta)
		_watch_player()


## Advances the stronger-hint timer; `_process` calls it, tests call it directly.
func step(delta: float) -> void:
	if _current == &"":
		return
	if not enabled():
		_current = &""
		visible = false
		return
	visible = not _card_up()
	if not visible:
		return
	_elapsed += delta
	if not _strong and _elapsed >= STRONG_AFTER_S:
		_strong = true
		_refresh()


## Skips a tool lesson the player walked away from, and hears the dash.
func _watch_player() -> void:
	if not TOOL_LESSONS.has(_current):
		return
	var player: Node3D = EnemyBase.find_player_cached(get_tree())
	if player == null:
		return
	if not is_instance_valid(_dash):
		_dash = player.get_node_or_null(^"Abilities/RageDash")
		if _dash != null:
			_dash.connect(&"started", on_dashed)
	if not _start.is_finite():
		_start = player.global_position
		return
	# the dash lesson ends with the Rage it belongs to
	var limit: float = RAGE_WALK_ON_M if _current == &"rage" else WALK_ON_M
	if _current != &"dash" and player.global_position.distance_to(_start) > limit:
		finish(_current)


func on_dashed(_direction: Vector3) -> void:
	if _current == &"dash":
		complete(&"dash")


func _on_tool_unlocked(tool: StringName) -> void:
	# Rage is taught when the bar is first full, not when it is unlocked empty.
	if tool == &"rage":
		return
	show_step(tool)


func _on_weapon_fired(mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	if mode == &"volley" and _current == &"volley":
		complete(&"volley")


func _on_satchels_changed(count: int) -> void:
	if _current == &"satchel" and _satchels > count:
		_threw = true
	_satchels = count


func _on_explosion(_origin: Vector3, _radius: float, _force: float, _source: Node) -> void:
	if _current == &"satchel" and _threw:
		complete(&"satchel")


func _on_rage_changed(value: float) -> void:
	if value >= Tune.data.rage_max - 0.001 and _current != &"dash":
		show_step(&"rage")


func _on_rage_activated() -> void:
	if _current == &"rage":
		complete(&"rage")
		show_step(&"dash")


## Rage ran out before a dash: walked on.
func _on_rage_ended() -> void:
	if _current == &"dash":
		finish(&"dash")
