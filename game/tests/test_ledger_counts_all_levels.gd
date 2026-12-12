extends RefCounted
## #1077: every level's Ledger scene holds what the Ledger counts: 12 marked Salvage, 5 Remnants of
## its own level, 2 Secrets (one padlock, one with a tool) and 1 Contraband in the Tool Secret.

const Catalog := preload("res://pickups/remnant/remnant_catalog.gd")
const SCENES: Dictionary = {
	&"level_1": "res://levels/level1/l1_ledger.tscn",
	&"level_2": "res://levels/level2/l2_ledger.tscn",
	&"level_3": "res://levels/level3/l3_ledger_layer.tscn",
	&"level_4": "",
	&"level_5": "res://levels/level5/l5_ledger_layer.tscn",
}
## What is missing today, with the issue that adds it: that task deletes its lines.
const KNOWN_MISSING: Dictionary = {
	&"level_4": ["salvage", "remnants", "secrets", "tool_secret", "contraband"], # #664 (no Ledger scene yet)
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## What is wrong in one Ledger scene: part name -> description. Empty = complete.
static func audit(root: Node, level: StringName, used_contraband: Dictionary) -> Dictionary:
	var problems: Dictionary = {}
	var marked: Array = []
	var remnants: Array = []
	var pockets: Array = []
	var contraband: Array = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Breakable:
			if (n as Breakable).marked:
				marked.append(n)
		elif n is RemnantPickup:
			remnants.append(n)
		elif n is SecretPocket:
			pockets.append(n)
		elif n.get(&"contraband_id") != null:
			contraband.append(n)
	var salvage_ids: Dictionary = {}
	for b: Breakable in marked:
		salvage_ids[b.prop_id if b.prop_id != &"" else StringName(b.name)] = true # same fallback as Breakable
	if marked.size() != 12 or salvage_ids.size() != 12:
		problems["salvage"] = "%d marked, %d distinct ids" % [marked.size(), salvage_ids.size()]
	var remnant_ids: Dictionary = {}
	var foreign: Array = []
	for r: RemnantPickup in remnants:
		remnant_ids[r.remnant_id] = true
		var entry: Dictionary = Catalog.CATALOG.get(r.remnant_id, {})
		if entry.is_empty() or entry["level_id"] != level:
			foreign.append(r.remnant_id)
	if remnants.size() != 5 or remnant_ids.size() != 5 or not foreign.is_empty():
		problems["remnants"] = "%d pickups, %d distinct, not of %s: %s" % [remnants.size(), remnant_ids.size(), level, str(foreign)]
	var tools: int = 0
	for p: SecretPocket in pockets:
		if p.tool != &"":
			tools += 1
	if pockets.size() - tools != 1:
		problems["secrets"] = "%d open Secrets (want 1 padlock)" % (pockets.size() - tools)
	if tools != 1:
		problems["tool_secret"] = "%d tool Secrets (want 1)" % tools
	var ids: Array = contraband.map(func(c: Node) -> Variant: return c.get(&"contraband_id"))
	var bad: bool = ids.size() != 1 or String(ids[0]) == ""
	if not bad and used_contraband.has(ids[0]):
		bad = true
	if bad:
		problems["contraband"] = "ids %s" % str(ids)
	else:
		used_contraband[ids[0]] = level
	return problems


func _cell(problems: Dictionary, keys: Array) -> String:
	for k: String in keys:
		if problems.has(k):
			return "MISSING"
	return "ok"


func test_every_level_has_its_full_ledger() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var used: Dictionary = {}
	print("[#1077] level    salvage remnants secrets contraband")
	for level: StringName in Progress.LEVELS:
		if level == &"boss":
			continue # the boss has no Ledger page (#1507)
		var path: String = SCENES.get(level, "")
		var problems: Dictionary = {}
		if path == "" or not ResourceLoader.exists(path):
			problems = {"salvage": "no scene", "remnants": "no scene", "secrets": "no scene", "tool_secret": "no scene", "contraband": "no scene"}
		else:
			var inst: Node = (load(path) as PackedScene).instantiate()
			tree.root.add_child(inst)
			problems = audit(inst, level, used)
			tree.root.remove_child(inst)
			inst.free()
		print("[#1077] %-8s %-7s %-8s %-7s %s" % [level, _cell(problems, ["salvage"]), _cell(problems, ["remnants"]), _cell(problems, ["secrets", "tool_secret"]), _cell(problems, ["contraband"])])
		var known: Array = KNOWN_MISSING.get(level, [])
		for part: String in problems:
			if not known.has(part):
				fail("%s: %s is wrong (%s)" % [level, part, problems[part]])
		for part: String in known:
			if not problems.has(part):
				fail("%s: %s is no longer missing, delete it from KNOWN_MISSING" % [level, part])


func test_audit_catches_foreign_remnant_and_a_13th_prop() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var inst: Node = (load(SCENES[&"level_3"]) as PackedScene).instantiate()
	tree.root.add_child(inst)
	if not audit(inst, &"level_3", {}).is_empty():
		fail("fixture base (level 3) should be clean")
	var extra := Breakable.new()
	extra.marked = true
	extra.prop_id = &"fixture_13th"
	inst.add_child(extra)
	if not audit(inst, &"level_3", {}).has("salvage"):
		fail("a 13th marked prop must fail the audit")
	inst.remove_child(extra)
	extra.free()
	var remnant: RemnantPickup = null
	var stack: Array = [inst]
	while not stack.is_empty() and remnant == null:
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is RemnantPickup:
			remnant = n
	var old_id: StringName = remnant.remnant_id
	remnant.remnant_id = &"l2_spoon"
	if not audit(inst, &"level_3", {}).has("remnants"):
		fail("a Remnant id from another level must fail the audit")
	remnant.remnant_id = old_id
	tree.root.remove_child(inst)
	inst.free()
