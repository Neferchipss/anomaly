class_name SkillTree
extends RefCounted
## D-005 skill tree data (proposal A §1 and §3), contract `skills` (#5). Pure data: `Skills` owns the state.
## Node effects live in the lanes that own the behaviour; they ask `Skills.owns(id)` when the trigger fires.

const MARKSMAN := &"marksman"
const SKYLINE := &"skyline"
const REDLINE := &"redline"
const COLUMNS: Array[StringName] = [MARKSMAN, SKYLINE, REDLINE]

## Row 3 is the either/or fork.
const FORK_ROW := 3
## A fork needs this many owned nodes in its column.
const FORK_NEEDS_OWNED := 3

## Cost by row: row 1 = 1, row 2 = 2, fork = 3.
const NODES: Array[Dictionary] = [
	{"id": &"quick_hands", "column": MARKSMAN, "row": 1, "cost": 1, "needs_tool": &"", "fork_with": &""},
	{"id": &"scavenger", "column": MARKSMAN, "row": 1, "cost": 1, "needs_tool": &"", "fork_with": &""},
	{"id": &"chain_feed", "column": MARKSMAN, "row": 2, "cost": 2, "needs_tool": &"", "fork_with": &""},
	{"id": &"cold_read", "column": MARKSMAN, "row": 2, "cost": 2, "needs_tool": &"rage", "fork_with": &""},
	{"id": &"deadeye", "column": MARKSMAN, "row": 3, "cost": 3, "needs_tool": &"", "fork_with": &"domino"},
	{"id": &"domino", "column": MARKSMAN, "row": 3, "cost": 3, "needs_tool": &"", "fork_with": &"deadeye"},
	{"id": &"hang_time", "column": SKYLINE, "row": 1, "cost": 1, "needs_tool": &"", "fork_with": &""},
	{"id": &"quick_winch", "column": SKYLINE, "row": 1, "cost": 1, "needs_tool": &"grapple", "fork_with": &""},
	{"id": &"wind_loader", "column": SKYLINE, "row": 2, "cost": 2, "needs_tool": &"grapple", "fork_with": &""},
	{"id": &"return_charge", "column": SKYLINE, "row": 2, "cost": 2, "needs_tool": &"satchel", "fork_with": &""},
	{"id": &"comet", "column": SKYLINE, "row": 3, "cost": 3, "needs_tool": &"grapple", "fork_with": &"hawk"},
	{"id": &"hawk", "column": SKYLINE, "row": 3, "cost": 3, "needs_tool": &"grapple", "fork_with": &"comet"},
	{"id": &"slow_burn", "column": REDLINE, "row": 1, "cost": 1, "needs_tool": &"rage", "fork_with": &""},
	{"id": &"riposte", "column": REDLINE, "row": 1, "cost": 1, "needs_tool": &"rage", "fork_with": &""},
	{"id": &"blood_rush", "column": REDLINE, "row": 2, "cost": 2, "needs_tool": &"rage", "fork_with": &""},
	{"id": &"aftershock", "column": REDLINE, "row": 2, "cost": 2, "needs_tool": &"rage", "fork_with": &""},
	{"id": &"second_round", "column": REDLINE, "row": 3, "cost": 3, "needs_tool": &"rage", "fork_with": &"embers"},
	{"id": &"embers", "column": REDLINE, "row": 3, "cost": 3, "needs_tool": &"rage", "fork_with": &"second_round"},
]

## Skill points for clearing each arena. A §1 pays 2/2/2/2/1 points per level over 9 arenas
## (L1-L4 have two arenas, L5 one), so each arena pays 1 and the boss pays 0.
## Every arena id the levels use today; test arenas pay nothing. Use `arena_points()`, which also
## covers `l<level>_a<n>_*` arenas that are not built yet.
const ARENA_POINTS: Dictionary[StringName, int] = {
	&"l1_a1_dry_cistern": 1,
	&"l1_a2_windmill_basin": 1,
	&"l2_a1_crusher_pit": 1,
	&"l2_a2_hanging_derrick": 1,
	&"l3_a1_slanted_bazaar": 1,
	&"l3_a2_overpass_plaza": 1,
	&"l4_a1_checkpoint_rampart": 1,
	&"l4_a2_killing_yard": 1,
	&"l5_a1_furnace_foundry": 1,
	&"arena_demo": 0,
	&"m2_arena": 0,
}
const POINTS_PER_ARENA := 1

## Skill points for finishing a level (DESIGN.md Levels, #1507: L1 1, L2 1, L3 2; the boss pays its own 4).
const LEVEL_POINTS: Dictionary[StringName, int] = {
	&"level_1": 1,
	&"level_2": 1,
	&"level_3": 2,
}

## The level whose start opens the forks (A §3).
const FORKS_OPEN_FROM_LEVEL := 3

static var _index: Dictionary = {}


## The node's definition, or an empty Dictionary for an unknown id.
static func get_def(id: StringName) -> Dictionary:
	if _index.is_empty():
		for def: Dictionary in NODES:
			_index[def["id"]] = def
	return _index.get(id, {})


static func ids_in_column(column: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for def: Dictionary in NODES:
		if def["column"] == column:
			out.append(def["id"])
	return out


## Points for clearing `arena_id`: the table, else 1 for an unbuilt `l1_a..l5_a..` arena, else 0.
static func arena_points(arena_id: StringName) -> int:
	if ARENA_POINTS.has(arena_id):
		return ARENA_POINTS[arena_id]
	return POINTS_PER_ARENA if level_of_arena(arena_id) > 0 else 0


static func level_points(level_id: StringName) -> int:
	return LEVEL_POINTS.get(level_id, 0)


## 1..5 for arena ids shaped `l<level>_a<n>...`, else 0.
static func level_of_arena(arena_id: StringName) -> int:
	var s: String = String(arena_id)
	if s.length() > 3 and s[0] == "l" and s[1].is_valid_int() and s[2] == "_" and s[3] == "a":
		var level: int = s[1].to_int()
		return level if level >= 1 and level <= 5 else 0
	return 0
