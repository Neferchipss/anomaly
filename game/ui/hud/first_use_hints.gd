class_name FirstUseHints
extends Label
## One-line, bottom-centre hint shown the first time parry, dash, satchel detonate or blast jump
## matters (DESIGN → Decided 2026-12-11). Once per save (`Progress.hints_shown`), 3 s, never pauses,
## never starts while the red damage frame flashes (it waits, up to `MAX_WAIT_S`).
##
## Triggers (all existing events, nothing new on the bus):
##   parry  - a live `ParryableAttack` (cyan tell) within 8 m in front of the player, polled each frame
##   dash   - `Events.rage_activated`
##   satchel - the satchel's `thrown` charge sticks (`stuck_to`) away from the player
##   blast  - that charge sticks within 2 m of the player (a throw landing at your feet)

const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const ProgressScript := preload("res://player/progress.gd")
const SettingsScript := preload("res://ui/options/settings.gd")

const SHOW_SECONDS := 3.0
const FADE_IN_S := 0.3
const FADE_OUT_S := 0.5
const MAX_WAIT_S := 2.0
const PARRY_RANGE_M := 8.0
const LESSON_GROUP := &"lesson_prompt"
## The grapple release hint (#2187): it shares this line's spot.
const RELEASE_GROUP := &"release_hint"
const BLAST_RANGE_M := 2.0
const SATCHEL_PATH := ^"Abilities/Satchel"

const IDS: Array[StringName] = [&"parry", &"dash", &"satchel", &"blast"]

## Replaceable for tests; defaults to the shared save.
var progress: ProgressScript
## Anything with `is_damage_flashing()`; the HUD gives it the screen-edge overlay.
var flash_source: Object
var _gamepad: bool = false
var _current: StringName = &""
var _time_left: float = 0.0
var _pending: StringName = &""
var _pending_wait: float = 0.0
var _satchel: Node


func _ready() -> void:
	name = "FirstUseHints"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_right = 0.0
	# Above the Rage bar and its 36 px prompt slot, which start 142 px above the bottom (#1600).
	offset_top = -196.0
	offset_bottom = -162.0
	add_theme_font_size_override(&"font_size", 20)
	HudPlate.behind_text(self)
	visible = false
	modulate.a = 0.0
	Events.rage_activated.connect(_on_rage_activated)
	InputGlyphsScript.watch(self, _refresh)


func set_gamepad(gamepad: bool) -> void:
	_gamepad = gamepad
	_refresh()


func text_for(id: StringName) -> String:
	var g: bool = _gamepad
	match id:
		&"parry":
			return "[%s] PARRY THE CYAN FLASH" % InputGlyphsScript.get_action_label(&"parry", g)
		&"dash":
			return "[%s] DASH WHILE RAGING" % InputGlyphsScript.get_action_label(&"dash", g)
		&"satchel":
			return "[%s] AGAIN TO DETONATE" % InputGlyphsScript.get_action_label(&"satchel", g)
		&"blast":
			return "[%s] DETONATE AT YOUR FEET TO JUMP" % InputGlyphsScript.get_action_label(&"satchel", g)
	return ""


func is_showing() -> bool:
	return _current != &""


func current_id() -> StringName:
	return _current


func current_text() -> String:
	return text if is_showing() else ""


func _save() -> ProgressScript:
	return progress if progress != null else ProgressScript.shared()


## Options → TUTORIAL PROMPTS (#2388). Off means no hint starts, and none is marked shown, so turning
## the option back on still teaches it. `release_hint.gd` asks the same.
func lessons_on() -> bool:
	return bool(SettingsScript.shared().get_value(&"lessons"))


## Shows `id` unless tutorial prompts are off, it was shown before, another hint or a lesson prompt (#1955)
## is up, the game is paused, the release hint is up, or the red frame flashes (then it waits). Returns
## true when the hint started now.
func try_show(id: StringName) -> bool:
	if not IDS.has(id) or not lessons_on() or _save().has_shown_hint(id) or is_showing():
		return false
	if not is_inside_tree() or get_tree().paused:
		return false
	var lesson: Node = get_tree().get_first_node_in_group(LESSON_GROUP)
	if lesson != null and lesson.call(&"current_id") != &"":
		return false
	for release: Node in get_tree().get_nodes_in_group(RELEASE_GROUP):
		if bool(release.call(&"is_showing")):
			return false
	if _flashing():
		if _pending == &"":
			_pending = id
			_pending_wait = 0.0
		return false
	_save().mark_hint_shown(id)
	_current = id
	_pending = &""
	_time_left = SHOW_SECONDS
	text = text_for(id)
	visible = true
	modulate.a = 0.0
	return true


func _flashing() -> bool:
	return flash_source != null and is_instance_valid(flash_source) \
			and bool(flash_source.call(&"is_damage_flashing"))


func _refresh() -> void:
	if is_showing():
		text = text_for(_current)


func _process(delta: float) -> void:
	step(delta)
	if get_tree().paused:
		return
	_watch_parry()
	_watch_satchel()


## Advances the fade and show timers; `_process` calls it, tests call it directly.
func step(delta: float) -> void:
	if _pending != &"" and not is_showing():
		_pending_wait += delta
		var id: StringName = _pending
		if _pending_wait > MAX_WAIT_S:
			_pending = &""
		else:
			try_show(id)
	if not is_showing():
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_current = &""
		visible = false
		modulate.a = 0.0
		return
	var elapsed: float = SHOW_SECONDS - _time_left
	modulate.a = minf(minf(elapsed / FADE_IN_S, _time_left / FADE_OUT_S), 1.0)


func _on_rage_activated() -> void:
	try_show(&"dash")


func _player() -> Node3D:
	return EnemyBase.find_player_cached(get_tree())


## True when a live cyan-tell attack is within 8 m, inside the parry arc in front of `player`.
func parry_threat_near(player: Node3D) -> bool:
	var half_arc: float = Tune.data.parry_arc_deg * 0.5
	var ahead: Vector3 = -player.global_basis.z
	ahead.y = 0.0
	if ahead.length_squared() < 0.0001:
		return false
	for entry: Node in get_tree().get_nodes_in_group(&"parryable_attack"):
		var who: Variant = entry.get(&"attacker")
		if not (who is Node3D) or not is_instance_valid(who):
			continue
		if _in_parry_reach(who as Node3D, player, ahead, half_arc):
			return true
	# A Jackal Claw has no `ParryableAttack` node: it answers for its own swipes.
	for claw: Node in get_tree().get_nodes_in_group(&"jackal_claw"):
		if claw is Node3D and claw.has_method(&"is_parryable") and bool(claw.call(&"is_parryable")) \
				and _in_parry_reach(claw as Node3D, player, ahead, half_arc):
			return true
	return false


func _in_parry_reach(who: Node3D, player: Node3D, ahead: Vector3, half_arc: float) -> bool:
	var to: Vector3 = who.global_position - player.global_position
	to.y = 0.0
	if to.length() > PARRY_RANGE_M:
		return false
	return to.length_squared() < 0.0001 or rad_to_deg(ahead.angle_to(to)) <= half_arc


func _watch_parry() -> void:
	if is_showing() or _save().has_shown_hint(&"parry"):
		return
	var player: Node3D = _player()
	if player != null and parry_threat_near(player):
		try_show(&"parry")


func _watch_satchel() -> void:
	if is_instance_valid(_satchel):
		return
	if _save().has_shown_hint(&"satchel") and _save().has_shown_hint(&"blast"):
		return
	var player: Node3D = _player()
	if player == null:
		return
	_satchel = player.get_node_or_null(SATCHEL_PATH)
	if _satchel != null and _satchel.has_signal(&"thrown"):
		_satchel.connect(&"thrown", _on_satchel_thrown)


func _on_satchel_thrown(charge: Node3D) -> void:
	if charge == null:
		return
	if bool(charge.get(&"is_stuck")):
		_on_charge_stuck(charge)
	elif charge.has_signal(&"stuck_to"):
		charge.connect(&"stuck_to", _on_charge_stuck.bind(charge).unbind(2), CONNECT_ONE_SHOT)


func _on_charge_stuck(charge: Node3D) -> void:
	var player: Node3D = _player()
	if player != null and is_instance_valid(charge) \
			and charge.global_position.distance_to(player.global_position) <= BLAST_RANGE_M:
		if try_show(&"blast"):
			return
	try_show(&"satchel")
