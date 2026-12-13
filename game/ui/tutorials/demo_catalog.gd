extends RefCounted
## The Tutorials entries and every demo script (`demo_stage.gd` reads them). A skill's demo id is
## `skill_<id>`: a shared move with that skill switched on.

const SECTIONS: Array[String] = ["BASICS", "WEAPONS", "TOOLS", "RAGE AND PARRY"]

## `keys` are [action, verb] pairs, shown with the player's bindings and device. `tool` gates the entry.
const ENTRIES: Array[Dictionary] = [
	{"id": &"move", "section": "BASICS", "title": "Move and jump", "tool": &"",
		"keys": [[&"move_forward", "Forward"], [&"move_left", "Left"], [&"move_right", "Right"], [&"jump", "Jump"]],
		"text": "Keep moving: a standing target is an easy one. You can steer in the air."},
	{"id": &"weakpoint", "section": "BASICS", "title": "Weakpoints", "tool": &"",
		"keys": [[&"fire", "Fire"]],
		"text": "Amber spots take far more damage. A weakpoint kill pays out ammo and Rage."},
	{"id": &"pistol", "section": "WEAPONS", "title": "Pistol", "tool": &"",
		"keys": [[&"mode_pistol", "Pistol"], [&"fire", "Fire"]],
		"text": "Precise, one shot per press. Put it in the amber."},
	{"id": &"rifle", "section": "WEAPONS", "title": "Rifle", "tool": &"",
		"keys": [[&"mode_rifle", "Rifle"], [&"fire", "Hold to fire"], [&"reload", "Reload"]],
		"text": "Hold the trigger for steady fire at range. It draws on reserve ammo."},
	{"id": &"volley", "section": "WEAPONS", "title": "Volley gun", "tool": &"volley",
		"keys": [[&"mode_volley", "Volley gun"], [&"fire", "Fire"]],
		"text": "A spread of pellets, brutal up close and weak far off."},
	{"id": &"switch", "section": "WEAPONS", "title": "Switching and reloading", "tool": &"",
		"keys": [[&"mode_next", "Next mode"], [&"mode_prev", "Previous mode"], [&"reload", "Reload"]],
		"text": "Each mode keeps its own magazine. A mode you put away reloads by itself."},
	{"id": &"grapple", "section": "TOOLS", "title": "Grapple", "tool": &"grapple",
		"keys": [[&"grapple", "Grapple"], [&"jump", "Let go"]],
		"text": "Look at a hook and pull yourself to it. Jump to let go early and keep the speed."},
	{"id": &"satchel", "section": "TOOLS", "title": "Satchel charge", "tool": &"satchel",
		"keys": [[&"satchel", "Throw, then detonate"]],
		"text": "Press once to throw, again to set it off. Blast yourself for a big jump: it never hurts you."},
	{"id": &"melee", "section": "RAGE AND PARRY", "title": "Melee", "tool": &"",
		"keys": [[&"parry", "Swing"]],
		"text": "A short swing for anything in your face. It staggers fodder."},
	{"id": &"parry", "section": "RAGE AND PARRY", "title": "Parry", "tool": &"",
		"keys": [[&"parry", "Parry"]],
		"text": "Swing just as a cyan attack lands. The attacker staggers and your magazine refills."},
	{"id": &"rage", "section": "RAGE AND PARRY", "title": "Rage", "tool": &"rage",
		"keys": [[&"rage", "Rage"], [&"fire", "Rage shot"]],
		"text": "Weakpoint hits and parries fill the bar. When it is full, unleash it for huge shots."},
	{"id": &"rage_moves", "section": "RAGE AND PARRY", "title": "Rage dash and Burst", "tool": &"rage",
		"keys": [[&"dash", "Dash"], [&"rage", "Burst"]],
		"text": "While raging, dash out of trouble and press Rage again for one shockwave."},
]

const AHEAD := Vector3(0.0, 0.0, -8.0)
const NEAR := Vector3(0.0, 0.0, -2.0)

static var _demos: Dictionary = {}


## The demo for an entry id or `skill_<id>`; empty for an unknown one.
static func demo(id: StringName) -> Dictionary:
	if _demos.is_empty():
		_build()
	return _demos.get(id, {})


static func entry(id: StringName) -> Dictionary:
	for item: Dictionary in ENTRIES:
		if item["id"] == id:
			return item
	return {}


static func skill_demo_id(skill: StringName) -> StringName:
	return StringName("skill_" + String(skill))


static func _build() -> void:
	var head := [0.2, &"aim", ["head", 0]]
	var shoot := [head, [0.9, &"tap", &"fire"], [1.6, &"tap", &"fire"], [2.3, &"tap", &"fire"]]
	var three: Array = [[Vector3(-2.0, 0.0, -8.0), 60.0], [Vector3(0.0, 0.0, -9.0), 60.0],
			[Vector3(2.0, 0.0, -8.0), 60.0]]
	var kills: Array = [
		[0.2, &"aim", ["head", 0]], [0.8, &"tap", &"fire"],
		[1.3, &"aim", ["head", 1]], [1.9, &"tap", &"fire"],
		[2.4, &"aim", ["head", 2]], [3.0, &"tap", &"fire"],
	]
	_demos[&"move"] = {"steps": [
		[0.1, &"hold", &"move_forward", 2.0], [1.0, &"tap", &"jump"],
		[2.2, &"hold", &"move_left", 0.8], [3.1, &"hold", &"move_right", 1.4], [3.6, &"tap", &"jump"],
	]}
	_demos[&"weakpoint"] = {"targets": [[AHEAD, 500.0]], "steps": [
		[0.2, &"aim", ["body", 0]], [0.8, &"tap", &"fire"], [1.4, &"tap", &"fire"],
		[2.2, &"aim", ["head", 0]], [2.9, &"tap", &"fire"], [3.6, &"tap", &"fire"],
	]}
	_demos[&"pistol"] = {"targets": [[AHEAD, 500.0]], "steps": shoot}
	_demos[&"rifle"] = {"targets": [[AHEAD, 1000.0]], "steps": [
		[0.1, &"tap", &"mode_rifle"], head, [0.9, &"hold", &"fire", 1.6], [3.0, &"tap", &"reload"],
	]}
	_demos[&"volley"] = {"targets": [[Vector3(0.0, 0.0, -4.0), 800.0]], "steps": [
		[0.1, &"tap", &"mode_volley"], head, [1.2, &"tap", &"fire"], [2.6, &"tap", &"fire"],
	]}
	_demos[&"switch"] = {"targets": [[AHEAD, 2000.0]], "steps": [
		head, [0.6, &"tap", &"fire"], [1.1, &"tap", &"mode_rifle"], [1.6, &"hold", &"fire", 0.5],
		[2.3, &"tap", &"mode_volley"], [2.9, &"tap", &"fire"], [3.4, &"tap", &"reload"],
	]}
	var hook: Array = [Vector3(0.0, 6.0, -14.0)]
	_demos[&"grapple"] = {"grapple": hook, "steps": [
		[0.1, &"aim", hook[0]], [0.8, &"tap", &"grapple"], [1.2, &"aim", Vector3(0.0, 2.0, -28.0)],
	]}
	_demos[&"satchel"] = {"targets": [[Vector3(1.0, 0.0, -4.0), 60.0]], "steps": [
		[0.1, &"aim", Vector3(0.0, 0.0, -2.0)], [0.7, &"tap", &"satchel"],
		[1.5, &"tap", &"satchel"], [1.7, &"aim", Vector3(1.0, 0.0, -10.0)],
	]}
	_demos[&"melee"] = {"targets": [[NEAR, 500.0]], "steps": [
		[0.1, &"aim", ["body", 0]], [0.8, &"tap", &"parry"], [2.0, &"tap", &"parry"],
		[3.2, &"tap", &"parry"],
	]}
	_demos[&"parry"] = {"targets": [[Vector3(0.0, 0.0, -5.0), 500.0]], "steps": [
		[0.1, &"aim", ["body", 0]], [0.6, &"lunge", 0], [1.4, &"tap", &"parry"],
		[2.2, &"aim", ["head", 0]], [2.6, &"tap", &"fire"], [3.2, &"tap", &"fire"],
	]}
	_demos[&"rage"] = {"targets": three, "steps": [
		[0.1, &"rage"], [0.2, &"aim", ["head", 0]], [0.7, &"tap", &"rage"],
		[1.4, &"tap", &"fire"], [1.9, &"aim", ["head", 1]], [2.5, &"tap", &"fire"],
		[3.0, &"aim", ["head", 2]], [3.6, &"tap", &"fire"],
	]}
	var burst_targets: Array = [[Vector3(-2.0, 0.0, -5.0), 500.0], [Vector3(2.0, 0.0, -5.0), 500.0],
			[Vector3(0.0, 0.0, -6.5), 500.0]]
	_demos[&"rage_moves"] = {"targets": burst_targets, "steps": [
		[0.1, &"rage"], [0.3, &"tap", &"rage"], [0.9, &"hold", &"move_forward", 0.3],
		[1.0, &"tap", &"dash"], [2.2, &"tap", &"rage"],
	]}

	# Skills: the move each one changes, with the skill on.
	_skill(&"quick_hands", {"targets": three, "steps": [
		[0.2, &"aim", ["head", 0]], [0.8, &"tap", &"fire"], [1.0, &"tap", &"mode_rifle"],
		[1.3, &"aim", ["head", 1]], [1.5, &"hold", &"fire", 0.8], [2.6, &"tap", &"mode_pistol"],
		[2.8, &"aim", ["head", 2]], [3.2, &"tap", &"fire"],
	]})
	_skill(&"scavenger", {"targets": three, "steps": kills})
	_skill(&"chain_feed", {"targets": three, "steps": kills})
	_skill(&"cold_read", {"targets": [[NEAR * 2.0, 2000.0]], "steps": [
		[0.1, &"aim", ["body", 0]], [0.4, &"lunge", 0], [1.2, &"tap", &"parry"],
		[1.7, &"aim", ["head", 0]], [2.0, &"tap", &"fire"], [2.4, &"tap", &"fire"],
		[2.8, &"tap", &"fire"],
	]})
	var line: Array = [[Vector3(0.0, 0.0, -7.0), 2000.0], [Vector3(0.0, 0.0, -10.0), 60.0],
			[Vector3(0.0, 0.0, -13.0), 60.0]]
	_skill(&"deadeye", {"targets": line, "steps": [
		head, [0.8, &"tap", &"fire"], [1.4, &"tap", &"fire"], [2.0, &"tap", &"fire"],
		[2.8, &"tap", &"fire"],
	]})
	_skill(&"domino", {"targets": [[Vector3(0.0, 0.0, -7.0), 60.0], [Vector3(-1.8, 0.0, -7.5), 500.0],
			[Vector3(1.8, 0.0, -7.5), 500.0]], "steps": [head, [1.2, &"tap", &"fire"]]})
	_skill(&"hang_time", {"targets": [[AHEAD, 2000.0]], "steps": [
		head, [0.8, &"tap", &"jump"], [1.35, &"tap", &"fire"], [2.6, &"tap", &"jump"],
		[3.15, &"tap", &"fire"],
	]})
	_skill(&"quick_winch", {"grapple": hook, "steps": [
		[0.1, &"aim", hook[0]], [0.6, &"tap", &"grapple"], [1.0, &"tap", &"jump"],
		[2.3, &"aim", hook[0]], [2.9, &"tap", &"grapple"],
	]})
	_skill(&"wind_loader", {"grapple": hook, "targets": [[Vector3(3.0, 0.0, -20.0), 2000.0]], "steps": [
		[0.1, &"tap", &"mode_rifle"], [0.6, &"hold", &"fire", 0.8], [1.5, &"tap", &"mode_pistol"],
		[1.7, &"aim", hook[0]], [2.1, &"tap", &"grapple"], [3.5, &"tap", &"mode_rifle"],
	]})
	var blast: Array = [
		[0.1, &"aim", Vector3(0.0, 0.0, -1.5)], [0.6, &"tap", &"satchel"],
		[1.3, &"tap", &"satchel"], [1.5, &"aim", ["head", 0]], [1.75, &"tap", &"fire"],
		[2.3, &"tap", &"fire"],
	]
	_skill(&"return_charge", {"targets": [[AHEAD, 60.0]], "steps": blast})
	_skill(&"comet", {"grapple": [Vector3(0.0, 4.0, -10.0)],
			"targets": [[Vector3(-1.5, 0.0, -12.0), 500.0], [Vector3(1.5, 0.0, -12.0), 500.0]],
			"steps": [[0.1, &"aim", Vector3(0.0, 4.0, -10.0)], [0.7, &"tap", &"grapple"],
			[1.4, &"aim", Vector3(0.0, 0.0, -14.0)]]})
	_skill(&"hawk", {"grapple": hook, "targets": [[Vector3(0.0, 0.0, -18.0), 2000.0]], "steps": [
		[0.1, &"tap", &"mode_rifle"], [0.2, &"aim", hook[0]], [0.9, &"tap", &"grapple"],
		[1.2, &"aim", ["head", 0]], [1.3, &"hold", &"fire", 1.4],
	]})
	_skill(&"slow_burn", {"targets": [[AHEAD, 2000.0]], "steps": [
		head, [0.8, &"tap", &"fire"], [1.4, &"tap", &"fire"], [2.0, &"tap", &"fire"],
	]})
	_skill(&"riposte", {"targets": [[Vector3(0.0, 0.0, -5.0), 500.0]], "steps": [
		[0.1, &"aim", ["body", 0]], [0.6, &"lunge", 0], [1.4, &"tap", &"parry"],
		[2.8, &"lunge", 0], [3.6, &"tap", &"parry"],
	]})
	_skill(&"blood_rush", {"targets": three, "steps": [
		[0.1, &"rage"], [0.2, &"aim", ["head", 1]], [0.4, &"tap", &"rage"], [0.9, &"tap", &"dash"],
		[1.3, &"tap", &"fire"], [1.6, &"tap", &"dash"], [2.0, &"aim", ["head", 0]],
		[2.5, &"tap", &"fire"], [2.8, &"tap", &"dash"],
	]})
	var wide: Array = [[Vector3(-5.0, 0.0, -6.0), 500.0], [Vector3(5.0, 0.0, -6.0), 500.0],
			[Vector3(0.0, 0.0, -9.0), 500.0]]
	_skill(&"aftershock", {"targets": wide, "steps": [
		[0.1, &"rage"], [0.3, &"tap", &"rage"], [1.5, &"tap", &"rage"],
	]})
	_skill(&"second_round", {"targets": three, "steps": _rage_kills()})
	_skill(&"embers", {"targets": three, "steps": _rage_kills()})


static func _rage_kills() -> Array:
	return [
		[0.1, &"rage"], [0.2, &"aim", ["head", 0]], [0.4, &"tap", &"rage"],
		[0.9, &"tap", &"fire"], [1.3, &"aim", ["head", 1]], [1.9, &"tap", &"fire"],
		[2.3, &"aim", ["head", 2]], [2.9, &"tap", &"fire"],
	]


static func _skill(skill: StringName, data: Dictionary) -> void:
	data["skills"] = [skill]
	_demos[skill_demo_id(skill)] = data
