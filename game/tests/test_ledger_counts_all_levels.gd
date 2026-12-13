extends RefCounted
## #1077, #1517: every assembled level holds what the Ledger counts for it: that many marked Salvage, the
## Remnants the Ledger page lists, that many Secrets (tool and open) and its Contraband.

const Catalog := preload("res://pickups/remnant/remnant_catalog.gd")
const SCENES: Dictionary = {
	&"level_1": "res://levels/level1/level_1.tscn",
	&"level_2": "res://levels/level2/level_2.tscn",
	&"level_3": "res://levels/level3/level_3.tscn",
}
const CONTRABAND: Dictionary = {&"level_1": 1, &"level_2": 0, &"level_3": 1}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## What is wrong in one assembled level: part name -> description. Empty = complete.
static func audit(root: Node, level: StringName, ledger: Node) -> Dictionary:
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
	var data: Dictionary = ledger.call(&"get_level", level)
	var salvage_ids: Dictionary = {}
	for b: Breakable in marked:
		salvage_ids[b.prop_id if b.prop_id != &"" else StringName(b.name)] = true # same fallback as Breakable
	if marked.size() != int(data["salvage_total"]) or salvage_ids.size() != marked.size():
		problems["salvage"] = "%d marked, %d distinct ids, the Ledger counts %d" % [marked.size(), salvage_ids.size(), data["salvage_total"]]
	var remnant_ids: Array = []
	var foreign: Array = []
	for r: RemnantPickup in remnants:
		remnant_ids.append(String(r.remnant_id))
		var entry: Dictionary = Catalog.CATALOG.get(r.remnant_id, {})
		if entry.is_empty() or entry["level_id"] != level:
			foreign.append(r.remnant_id)
	var listed: Array = []
	for id: StringName in data["remnant_ids"]:
		listed.append(String(id))
	remnant_ids.sort()
	listed.sort()
	if remnant_ids != listed or remnants.size() != int(data["remnants_total"]) or not foreign.is_empty():
		problems["remnants"] = "level has %s, Ledger lists %s (total %d), foreign %s" % [remnant_ids, listed, data["remnants_total"], foreign]
	var tools: int = 0
	for p: SecretPocket in pockets:
		if p.tool != &"":
			tools += 1
	if pockets.size() != int(data["secrets_total"]) or tools != int(data["tool_secrets_total"]):
		problems["secrets"] = "%d pockets (%d tool), the Ledger counts %d (%d tool)" % [pockets.size(), tools, data["secrets_total"], data["tool_secrets_total"]]
	if contraband.size() != int(CONTRABAND[level]):
		problems["contraband"] = "%d in the level, expected %d" % [contraband.size(), CONTRABAND[level]]
	return problems


func _load_level(level: StringName) -> Node:
	var inst: Node = (load(SCENES[level]) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(inst)
	return inst


func _free_level(inst: Node) -> void:
	inst.get_parent().remove_child(inst)
	inst.free()


func test_every_level_holds_what_the_ledger_counts() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var ledger: Node = tree.root.get_node(^"Ledger")
	for level: StringName in Progress.LEVELS:
		if level == &"boss":
			continue # the boss has no Ledger page (#1507)
		var inst: Node = _load_level(level)
		await tree.physics_frame
		var problems: Dictionary = audit(inst, level, ledger)
		_free_level(inst)
		for part: String in problems:
			fail("%s: %s is wrong (%s)" % [level, part, problems[part]])


func test_audit_catches_a_foreign_remnant_and_an_extra_prop() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var ledger: Node = tree.root.get_node(^"Ledger")
	var inst: Node = _load_level(&"level_2")
	await tree.physics_frame
	if not audit(inst, &"level_2", ledger).is_empty():
		fail("fixture base (level 2) should be clean")
	var extra := Breakable.new()
	extra.marked = true
	extra.prop_id = &"fixture_extra"
	inst.add_child(extra)
	if not audit(inst, &"level_2", ledger).has("salvage"):
		fail("an extra marked prop must fail the audit")
	inst.remove_child(extra)
	extra.free()
	var remnant: RemnantPickup = null
	var stack: Array = [inst]
	while not stack.is_empty() and remnant == null:
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is RemnantPickup:
			remnant = n
	remnant.remnant_id = &"l1_boot"
	if not audit(inst, &"level_2", ledger).has("remnants"):
		fail("a Remnant id from another level must fail the audit")
	_free_level(inst)
