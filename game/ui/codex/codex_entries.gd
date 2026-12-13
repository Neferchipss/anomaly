class_name CodexEntries
extends RefCounted
## #1953: every word of the enemy introductions and the Codex. EDIT THE TEXT HERE.
## Order here is the order of the Codex list. Health and weakpoint places are NOT typed here: they
## are read from `Tune.data` (`health` names the field) and the real enemy scene (`scene`).
## `weakpoints` words each weakpoint id found in that scene ("" = said by the line before it).
## The boss has no introduction card (`intro` false): it keeps its title card and gets a page.

const ENTRIES: Array[Dictionary] = [
	{
		"id": &"jackal_claw", "name": "JACKAL CLAW", "intro": true,
		"scene": "res://enemies/jackal_claw/jackal_claw.tscn", "health": &"jackal_claw_max_health",
		"line": "Pack fighter that runs straight at you and swipes twice.",
		"weakpoints": {&"mask": "The amber mask"},
		"beat": "Parry the cyan claws, then shoot the mask. Keep moving: they come in packs.",
	},
	{
		"id": &"jackal_pouncer", "name": "JACKAL POUNCER", "intro": true,
		"scene": "res://enemies/jackal_pouncer/jackal_pouncer.tscn", "health": &"pouncer_health",
		"line": "Crouches, flashes cyan and leaps at where you are.",
		"weakpoints": {&"bottle_left": "The two pressure bottles on its back", &"bottle_right": ""},
		"beat": "Sidestep or parry the leap. Burst a bottle while it is volatile.",
	},
	{
		"id": &"scrap_kite", "name": "SCRAP KITE", "intro": true,
		"scene": "res://enemies/scrap_kite/scrap_kite.tscn", "health": &"kite_health",
		"line": "Flies circles overhead and fires a harpoon.",
		"weakpoints": {&"lift_core": "The amber lift core"},
		"beat": "Shoot the core to bring it down, or parry the harpoon back at it.",
	},
	{
		"id": &"brute", "name": "BRUTE", "intro": true,
		"scene": "res://enemies/brute/brute.tscn", "health": &"brute_max_health",
		"line": "Heavy walking gun: gatling fire, charges, backhands and stomps.",
		"weakpoints": {&"feed_drum": "The shoulder feed drum", &"rear_tank": "The rear fuel tank"},
		"beat": "Break the drum to stop the gun, then get behind it and shoot the tank.",
	},
	{
		"id": &"herald", "name": "HERALD", "intro": true,
		"scene": "res://enemies/herald/herald.tscn", "health": &"herald_max_health",
		"line": "Stands back on stilts, drives the pack on and blasts you if you get close.",
		"weakpoints": {&"horn_crown": "The horn crown"},
		"beat": "Kill it first. Shoot the horns from range, or grapple in and finish it.",
	},
	{
		"id": &"boss_heart", "name": "THE HEART OF THE WRECK", "intro": false,
		"scene": "res://art/enemies/boss/boss_core_rigged_runtime.glb", "health": &"boss_iris_hp",
		"line": "The wreck's engine: piston arms, cables and a core behind armour.",
		"weakpoints": {&"valve": "The three valves, then the iris"},
		"beat": "Break the arm joints, climb, shoot the valves, cut the cables, then the iris.",
	},
]


static func find(id: StringName) -> Dictionary:
	for entry: Dictionary in ENTRIES:
		if entry["id"] == id:
			return entry
	return {}


## The introduction id of an enemy instanced from `path`, or empty.
static func id_for_scene(path: String) -> StringName:
	for entry: Dictionary in ENTRIES:
		if entry["intro"] and entry["scene"] == path:
			return entry["id"]
	return &""


## "Health 60" and "Weakpoint: ..." built from `Tune.data` and the ids read off the model.
static func facts(entry: Dictionary, weakpoint_ids: Array[StringName]) -> String:
	var words: Dictionary = entry["weakpoints"]
	var named: PackedStringArray = []
	for id: StringName in weakpoint_ids:
		var word: String = words.get(id, "")
		if word != "":
			named.append(word)
	return "Weakpoint: %s\nHealth: %d" % [", ".join(named), roundi(float(Tune.data.get(entry["health"])))]
