extends RefCounted
## D-005 design numbers (DESIGN.md → Progression): every skill-tree upgrade's tuning value and the
## tree's shape, read from the live `Tune.data` and `SkillTree.NODES`. If a later tuning pass moves one
## of these, this test fails: change the design first, then the number, then this table.

## Field → design value for the numbers on Tune.data (`tuning.tres`).
const FLOAT_FIELDS := {
	"skill_quick_hands_window_s": 1.5,
	"skill_quick_hands_switch_s": 0.2,
	"skill_cold_read_rage_mult": 1.5,
	"skill_domino_radius_m": 3.0,
	"skill_domino_stagger_s": 0.6,
	"skill_hang_time_s": 0.25,
	"skill_quick_winch_relock_s": 0.8,
	"skill_wind_loader_reload_s": 0.8,
	"skill_return_charge_limit_s": 15.0,
	"skill_comet_radius_m": 4.0,
	"skill_comet_knockdown_s": 0.8,
	"skill_comet_cooldown_s": 4.0,
	"skill_hawk_volley_range_m": 9.5,
	"skill_slow_burn_drain_delay_s": 10.0,
	"skill_riposte_parry_gain": 12.0,
	"skill_aftershock_burst_radius_m": 10.0,
	"skill_aftershock_cable_snap_s": 6.0,
	"skill_second_round_damage": 100.0,
	"skill_embers_restart": 30.0,
}

## Field → design value for the whole-number fields on Tune.data.
const INT_FIELDS := {
	"skill_scavenger_rifle_rounds": 25,
	"skill_scavenger_volley_shells": 5,
	"skill_deadeye_streak_needed": 3,
	"skill_deadeye_pierce_count": 3,
	"skill_embers_kills": 3,
}

## Node id → [column, row, needs_tool, fork_with]. The full D-005 tree, 18 nodes.
const TREE := {
	&"quick_hands": [&"marksman", 1, &"", &""],
	&"scavenger": [&"marksman", 1, &"", &""],
	&"chain_feed": [&"marksman", 2, &"", &""],
	&"cold_read": [&"marksman", 2, &"rage", &""],
	&"deadeye": [&"marksman", 3, &"", &"domino"],
	&"domino": [&"marksman", 3, &"", &"deadeye"],
	&"hang_time": [&"skyline", 1, &"", &""],
	&"quick_winch": [&"skyline", 1, &"grapple", &""],
	&"wind_loader": [&"skyline", 2, &"grapple", &""],
	&"return_charge": [&"skyline", 2, &"satchel", &""],
	&"comet": [&"skyline", 3, &"grapple", &"hawk"],
	&"hawk": [&"skyline", 3, &"grapple", &"comet"],
	&"slow_burn": [&"redline", 1, &"rage", &""],
	&"riposte": [&"redline", 1, &"rage", &""],
	&"blood_rush": [&"redline", 2, &"rage", &""],
	&"aftershock": [&"redline", 2, &"rage", &""],
	&"second_round": [&"redline", 3, &"rage", &"embers"],
	&"embers": [&"redline", 3, &"rage", &"second_round"],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)


func test_float_upgrade_numbers_match_design() -> void:
	await Engine.get_main_loop().process_frame
	for field: String in FLOAT_FIELDS:
		var want: float = FLOAT_FIELDS[field]
		var got: float = float(Tune.data.get(field))
		_check(is_equal_approx(got, want), "%s is %s, design says %s" % [field, got, want])


func test_int_upgrade_numbers_match_design() -> void:
	await Engine.get_main_loop().process_frame
	for field: String in INT_FIELDS:
		var want: int = INT_FIELDS[field]
		var got: int = int(Tune.data.get(field))
		_check(got == want, "%s is %s, design says %s" % [field, got, want])


func test_tree_has_18_nodes_six_per_column() -> void:
	await Engine.get_main_loop().process_frame
	_check(SkillTree.NODES.size() == 18, "NODES has %s nodes, design says 18" % SkillTree.NODES.size())
	for column: StringName in SkillTree.COLUMNS:
		var n: int = SkillTree.ids_in_column(column).size()
		_check(n == 6, "column %s has %s nodes, design says 6" % [column, n])


func test_node_ids_columns_rows_and_costs_match_design() -> void:
	await Engine.get_main_loop().process_frame
	var seen: Dictionary = {}
	for def: Dictionary in SkillTree.NODES:
		var id: StringName = def["id"]
		seen[id] = true
		_check(TREE.has(id), "unexpected node %s" % id)
		if not TREE.has(id):
			continue
		var want: Array = TREE[id]
		_check(def["column"] == want[0], "%s is in column %s, design says %s" % [id, def["column"], want[0]])
		_check(def["row"] == want[1], "%s is row %s, design says %s" % [id, def["row"], want[1]])
		_check(def["cost"] == want[1], "%s costs %s, design says %s (cost equals row)" % [id, def["cost"], want[1]])
	for id: StringName in TREE:
		_check(seen.has(id), "node %s is missing from NODES" % id)


func test_needs_tool_and_forks_match_design() -> void:
	await Engine.get_main_loop().process_frame
	for def: Dictionary in SkillTree.NODES:
		var id: StringName = def["id"]
		if not TREE.has(id):
			continue
		var want: Array = TREE[id]
		_check(def["needs_tool"] == want[2], "%s needs_tool is '%s', design says '%s'" % [id, def["needs_tool"], want[2]])
		_check(def["fork_with"] == want[3], "%s fork_with is '%s', design says '%s'" % [id, def["fork_with"], want[3]])


func test_fork_gates_match_design() -> void:
	await Engine.get_main_loop().process_frame
	_check(SkillTree.FORKS_OPEN_FROM_LEVEL == 3, "FORKS_OPEN_FROM_LEVEL is %s, design says 3" % SkillTree.FORKS_OPEN_FROM_LEVEL)
	_check(SkillTree.FORK_NEEDS_OWNED == 3, "FORK_NEEDS_OWNED is %s, design says 3" % SkillTree.FORK_NEEDS_OWNED)


func test_full_row_one_and_two_plus_one_fork_side_costs_27_for_15_nodes() -> void:
	await Engine.get_main_loop().process_frame
	var nodes := 0
	var points := 0
	for def: Dictionary in SkillTree.NODES:
		if int(def["row"]) <= 2:
			nodes += 1
			points += int(def["cost"])
	_check(nodes == 12, "rows 1-2 hold %s nodes, design says 12" % nodes)
	_check(points == 18, "rows 1-2 cost %s points, design says 18" % points)
	# One side of each fork: the first fork node of each column.
	for column: StringName in SkillTree.COLUMNS:
		var fork_pick: Dictionary = {}
		for def: Dictionary in SkillTree.NODES:
			if def["column"] == column and int(def["row"]) == SkillTree.FORK_ROW and fork_pick.is_empty():
				fork_pick = def
		nodes += 1
		points += int(fork_pick.get("cost", 0))
	_check(nodes == 15, "full buy is %s nodes, design says 15" % nodes)
	_check(points == 27, "full buy costs %s points, design says 27" % points)
