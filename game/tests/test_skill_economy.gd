extends RefCounted
## DESIGN.md → Progression (D-005): the skill point economy. 27 points in all, the guaranteed totals
## (L2 4, L3 8, boss 13, #1507), 15 of 18 nodes affordable, four tool-free nodes in Level 1 and the
## Rage nodes opening with Arena 2's Rage. Reads `SkillTree` data and a fresh `Skills` node on a temp save
## (no real save). `test_skill_tree_rules.gd` pins costs and fork rules; this file pins the totals.

const SkillsScript := preload("res://autoload/skills.gd")
const SkillTreeScript := preload("res://core/skill_tree.gd")
const TEST_PATH := "user://skill_economy_test.cfg"

const DESIGN_TOTAL := 27
## #1507 removed Levels 4 and 5 from the flow, and with them `FeatTracker`'s Herald (L4) and no-death (L5)
## feats: nothing can pay them until a follow-up moves them, so a run tops out 2 short of DESIGN_TOTAL.
const UNMOVED_FEATS := 2
## The arenas of each level (DESIGN "Levels: 3 levels + the boss"), by their ids.
const LEVEL_ARENAS: Array = [
	[&"l1_a1_dry_cistern", &"l1_a2_windmill_basin", &"l2_a1_crusher_pit"],
	[&"l2_a2_hanging_derrick", &"l3_a1_slanted_bazaar", &"l3_a2_overpass_plaza"],
	[&"l4_a1_checkpoint_rampart", &"l4_a2_killing_yard", &"l5_a1_furnace_foundry"],
]
const DESIGN_NODES := 18
const DESIGN_AFFORDABLE := 15
const DESIGN_TOOL_FREE_L1 := 4
## Guaranteed points on entering L2, L3 and the boss.
const DESIGN_GUARANTEED := [4, 8, 13]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree_live() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if not tree.root.is_inside_tree():
		await tree.process_frame


func _spawn() -> Node:
	DirAccess.remove_absolute(TEST_PATH)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", TEST_PATH)
	(Engine.get_main_loop() as SceneTree).root.add_child(skills)
	return skills


func _drop(node: Node) -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(node)
	node.free()
	DirAccess.remove_absolute(TEST_PATH)


## The arena ids of one level (1..3).
func _arenas_of(level: int) -> Array:
	return LEVEL_ARENAS[level - 1]


## Every built source of one level pays through the same handlers the signals call: arenas, level
## finish, fun layer (first Ledger Mark, and the second one in L1 and L2) and the level's feat.
func _pay_level(s: Node, level: int) -> void:
	var level_id := StringName("level_%d" % level)
	for arena: StringName in _arenas_of(level):
		s.call(&"_on_arena_cleared", arena)
	s.call(&"_on_ledger_first_mark", level_id, &"salvage")
	s.call(&"_on_ledger_mark_completed", level_id, &"salvage")
	s.call(&"_on_ledger_mark_completed", level_id, &"remnants")
	s.call(&"award", StringName("feat:" + String(level_id)), 1)
	s.call(&"_on_level_completed", level_id, 60.0)


func test_every_source_adds_up_to_27_points() -> void:
	await _tree_live()
	var s: Node = _spawn()
	for level: int in range(1, 4):
		_pay_level(s, level)
	s.call(&"_on_boss_defeated")
	var built: int = int(s.call(&"points_earned"))
	if built != DESIGN_TOTAL - UNMOVED_FEATS:
		fail("all sources pay %d, expected %d" % [built, DESIGN_TOTAL - UNMOVED_FEATS])
	_drop(s)


func test_arenas_pay_3_3_3_and_levels_pay_1_1_2() -> void:
	var want_levels: Array[int] = [1, 1, 2]
	var arena_sum: int = 0
	for level: int in range(1, 4):
		var got: int = 0
		for arena: StringName in _arenas_of(level):
			got += SkillTreeScript.arena_points(arena)
		arena_sum += got
		if got != 3:
			fail("level %d arenas pay %d, design says 3" % [level, got])
		var lv: int = SkillTreeScript.level_points(StringName("level_%d" % level))
		if lv != want_levels[level - 1]:
			fail("level %d finish pays %d, design says %d" % [level, lv, want_levels[level - 1]])
	if arena_sum != 9:
		fail("arenas pay %d in all, design says 9" % arena_sum)


func test_guaranteed_totals_on_entering_each_level_and_the_boss() -> void:
	await _tree_live()
	var s: Node = _spawn()
	var seen: Array[int] = []
	# Guaranteed = arenas + level finish only; feats and the fun layer are not counted on.
	for level: int in range(1, 4):
		for arena: StringName in _arenas_of(level):
			s.call(&"_on_arena_cleared", arena)
		s.call(&"_on_level_completed", StringName("level_%d" % level), 60.0)
		seen.append(int(s.call(&"points_earned")))
	for i: int in DESIGN_GUARANTEED.size():
		if seen[i] != DESIGN_GUARANTEED[i]:
			fail("guaranteed checkpoint %d is %d, design says %d" % [i, seen[i], DESIGN_GUARANTEED[i]])
	_drop(s)


func test_27_points_buy_exactly_15_of_18_nodes() -> void:
	var ids: Array[StringName] = []
	for def: Dictionary in SkillTreeScript.NODES:
		ids.append(def["id"])
	if ids.size() != DESIGN_NODES:
		fail("expected %d nodes, got %d" % [DESIGN_NODES, ids.size()])
		return
	var best: int = _max_nodes(0, 0, ids, {})
	if best != DESIGN_AFFORDABLE:
		fail("27 points buy %d nodes, design says %d" % [best, DESIGN_AFFORDABLE])


func _max_nodes(owned: int, spent: int, ids: Array[StringName], memo: Dictionary) -> int:
	if memo.has(owned):
		return memo[owned]
	var best: int = 0
	for i: int in ids.size():
		if owned & (1 << i):
			continue
		var def: Dictionary = SkillTreeScript.get_def(ids[i])
		var cost: int = int(def["cost"])
		if spent + cost > DESIGN_TOTAL or not _legal(owned, def, ids):
			continue
		best = maxi(best, 1 + _max_nodes(owned | (1 << i), spent + cost, ids, memo))
	memo[owned] = best
	return best


## Row 2 needs a row-1 node in its column; a fork needs three owned in its column and its other side
## unowned (forks open, no tool gates).
func _legal(owned: int, def: Dictionary, ids: Array[StringName]) -> bool:
	var in_column: int = 0
	var row1: bool = false
	var other_side: bool = false
	for j: int in ids.size():
		if not (owned & (1 << j)):
			continue
		var other: Dictionary = SkillTreeScript.get_def(ids[j])
		if other["column"] != def["column"]:
			continue
		in_column += 1
		if int(other["row"]) == 1:
			row1 = true
		if other["id"] == def["fork_with"]:
			other_side = true
	var row: int = int(def["row"])
	if row == 2:
		return row1
	if row == SkillTreeScript.FORK_ROW:
		return in_column >= SkillTreeScript.FORK_NEEDS_OWNED and not other_side
	return true


## A player with no tools: ToolUnlocks says no to everything and Rage is off until its physics process is on.
func _fake_player() -> Node:
	var player := Node.new()
	player.add_to_group(&"player")
	var unlocks := Node.new()
	unlocks.name = &"ToolUnlocks"
	var script := GDScript.new()
	script.source_code = "extends Node\nfunc is_unlocked(_tool: StringName) -> bool:\n\treturn false\n"
	script.reload()
	unlocks.set_script(script)
	player.add_child(unlocks)
	var rage := Node.new()
	rage.name = &"Rage"
	rage.set_physics_process(false)
	player.add_child(rage)
	(Engine.get_main_loop() as SceneTree).root.add_child(player)
	return player


func _buyable(s: Node) -> Array[StringName]:
	var out: Array[StringName] = []
	for def: Dictionary in SkillTreeScript.NODES:
		if bool(s.call(&"can_buy", def["id"])):
			out.append(def["id"])
	return out


## Level 1, no tool, Rage off, every point in hand: the tool-free row-1 nodes and Chain Feed's
## row-2 gate leave quick_hands, scavenger and hang_time buyable, and Chain Feed once a row-1 is owned.
func test_level_1_without_tools_has_four_tool_free_nodes() -> void:
	await _tree_live()
	var s: Node = _spawn()
	var player: Node = _fake_player()
	s.call(&"award", &"t", DESIGN_TOTAL)
	var free_ids: Array[StringName] = []
	for def: Dictionary in SkillTreeScript.NODES:
		if def["needs_tool"] == &"" and int(def["row"]) < SkillTreeScript.FORK_ROW:
			free_ids.append(def["id"])
	if free_ids.size() != DESIGN_TOOL_FREE_L1:
		fail("%d tool-free nodes outside the forks, design says %d: %s" % [free_ids.size(), DESIGN_TOOL_FREE_L1, free_ids])
	# Buy the row-1 picks that are open; then every tool-free node has been buyable at some point.
	var bought: Array[StringName] = []
	for id: StringName in free_ids:
		if bool(s.call(&"can_buy", id)):
			s.call(&"buy", id)
			bought.append(id)
	if not bought.has(&"quick_hands") or not bought.has(&"hang_time"):
		fail("row-1 tool-free nodes must be buyable in Level 1, bought: %s" % [bought])
	# Opening picks leave Chain Feed (row 2, unlocked by a row-1 pick) buyable too: bought in the loop above
	# if order allowed, else buy it now.
	if not s.call(&"owns", &"chain_feed") and not bool(s.call(&"can_buy", &"chain_feed")):
		fail("chain_feed must be buyable once a Marksman row-1 node is owned")
	for id: StringName in free_ids:
		if not s.call(&"owns", id) and not bool(s.call(&"can_buy", id)):
			fail("tool-free node %s is not reachable in Level 1" % id)
	# No tool-gated node is buyable.
	for id: StringName in _buyable(s):
		if SkillTreeScript.get_def(id)["needs_tool"] != &"":
			fail("%s needs a tool but is buyable with none unlocked" % id)
	player.free()
	_drop(s)


func test_rage_nodes_open_when_arena_2_turns_rage_on() -> void:
	await _tree_live()
	var s: Node = _spawn()
	var player: Node = _fake_player()
	s.call(&"award", &"t", DESIGN_TOTAL)
	s.call(&"buy", &"quick_hands")  # a row-1 pick opens Cold Read (Marksman row 2)
	var rage_ids: Array[StringName] = [&"slow_burn", &"riposte", &"cold_read"]
	for id: StringName in rage_ids:
		if bool(s.call(&"can_buy", id)):
			fail("%s must stay locked while Rage is off" % id)
	(player.get_node(^"Rage") as Node).set_physics_process(true)
	for id: StringName in rage_ids:
		if not bool(s.call(&"can_buy", id)):
			fail("%s must be buyable once Rage is on" % id)
	player.free()
	_drop(s)
