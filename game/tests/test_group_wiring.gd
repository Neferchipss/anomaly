extends RefCounted
## #1806: every group the game looks up by name has a file that adds nodes to it. The Upgrades terminal looked for
## group "player" and nothing joined it (#1682); tests passed because they joined their own stand-in. This test reads
## files as text and instances nothing.

## Paths that hold tests, tools, proof scenes and demos: lookups there are not the shipped game.
const SKIP_DIRS: Array[String] = ["/tests/", "/tools/", "/proof/", "/dev/", "/test/"]
const SKIP_ENDINGS: Array[String] = ["_proof.gd", "_demo.gd"]

## Group name -> the file that adds nodes to it. An entry nothing looks up any more is fine.
const JOINERS := {
	"arena_checkpoint_source": "res://levels/arena/arena.gd",
	"boss_stage": "res://levels/level5/l5_boss_heart.tscn",
	"brute": "res://enemies/brute/brute.gd",
	"camera_feel": "res://vfx/impact_feel/camera_feel.gd",
	"cover_crate": "res://systems/breakable/breakable.gd",
	"cover_drop": "res://systems/breakable/breakable.gd",
	"death_screen": "res://ui/death/death_screen.tscn",
	"end_card": "res://ui/level_clear/level_clear_screen.gd",
	"enemies": "res://enemies/jackal_claw/jackal_claw.gd",
	"enemy": "res://enemies/base/enemy_base.gd",
	"enemy_intro": "res://ui/codex/enemy_intro.gd",
	"fuse_bank": "res://levels/level5/l5_c5a_breach_intake.tscn",
	"grapple_ability": "res://player/abilities/grapple.gd",
	"grapple_point": "res://levels/props/grapple_point.gd",
	"hud": "res://ui/hud/hud.gd",
	"input_device": "res://ui/hud/input_device.gd",
	"jackal_claw": "res://enemies/jackal_claw/jackal_claw.gd",
	"jackal_pouncer": "res://enemies/jackal_pouncer/jackal_pouncer.gd",
	"lesson_prompt": "res://ui/hud/lesson_prompt.gd",
	"parry_ability": "res://player/abilities/parry.gd",
	"parryable_attack": "res://combat/parryable_attack.gd",
	"pause_menu": "res://ui/pause/pause_menu.gd",
	"piston": "res://levels/level5/l5_c5a_breach_intake.tscn",
	"player": "res://player/player.tscn",
	"player_health": "res://player/player_health.gd",
	"scrap_kite": "res://enemies/scrap_kite/scrap_kite.gd",
	"shudder_rib": "res://levels/level5/l5_c5b_spine_catwalk.tscn",
	"siphon_cable": "res://levels/level5/l5_c5a_breach_intake.tscn",
}

## Groups whose joiner is known to be missing, with the issue that wires it (0: found here, no issue yet). The test
## prints a NOTE for these instead of failing, while their joiner file still lacks the group.
const PENDING := {"player": 1682}

var _failed: Array[String] = []
var _lookup := RegEx.create_from_string(
		"(?:get_first_node_in_group|get_nodes_in_group|is_in_group)\\(\\s*&?\"([A-Za-z0-9_]+)\"")


func fail(msg: String) -> void:
	_failed.append(msg)


static func _skipped(path: String) -> bool:
	for dir: String in SKIP_DIRS:
		if dir in path:
			return true
	for ending: String in SKIP_ENDINGS:
		if path.ends_with(ending):
			return true
	return false


static func _shipped_scripts(dir: String, out: Array[String]) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	da.include_hidden = false
	for sub: String in da.get_directories():
		if sub.begins_with("."):
			continue
		_shipped_scripts(dir.path_join(sub), out)
	for file: String in da.get_files():
		var path := dir.path_join(file)
		if file.ends_with(".gd") and not _skipped(path):
			out.append(path)


## Literal group name -> the first file that looks it up, for every script in `sources` (path -> text).
func _looked_up(sources: Dictionary) -> Dictionary:
	var found := {}
	for path: String in sources:
		for m: RegExMatch in _lookup.search_all(sources[path]):
			var group := m.get_string(1)
			if not found.has(group):
				found[group] = path
	return found


## Problems with the lookups: a group with no joiner listed, or a listed joiner that does not add the group.
## `read` maps a joiner path to its text ("" when missing). Pending groups land in `notes` instead.
func _problems(looked_up: Dictionary, joiners: Dictionary, pending: Dictionary, read: Callable,
		notes: Array[String]) -> Array[String]:
	var out: Array[String] = []
	var names := looked_up.keys()
	names.sort()
	for group: String in names:
		if not joiners.has(group):
			out.append("group %s is looked up but has no joiner listed (looked up in %s)" % [group, looked_up[group]])
			continue
		var path: String = joiners[group]
		var text: String = read.call(path)
		var joins := text.contains("\"%s\"" % group) and (text.contains("add_to_group") or text.contains("groups="))
		if joins:
			continue
		if pending.has(group):
			notes.append("NOTE: group %s is looked up (in %s) but %s does not join it yet (issue #%d)"
					% [group, looked_up[group], path, pending[group]])
		else:
			out.append("group %s: %s does not add nodes to it (looked up in %s)" % [group, path, looked_up[group]])
	return out


static func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


func test_every_looked_up_group_has_a_joiner() -> void:
	var paths: Array[String] = []
	_shipped_scripts("res://", paths)
	if paths.size() < 50:
		fail("found only %d game scripts under res://; the scan is broken" % paths.size())
		return
	var sources := {}
	for path: String in paths:
		sources[path] = _read(path)
	var looked_up := _looked_up(sources)
	if not looked_up.has("player"):
		fail("the scan found no lookup of group player; the pattern is broken")
	var notes: Array[String] = []
	for problem: String in _problems(looked_up, JOINERS, PENDING, _read, notes):
		fail(problem)
	for note: String in notes:
		print(note)


func test_a_lookup_with_no_joiner_is_reported() -> void:
	var sources := {
		"res://made_up/a.gd": "func _ready() -> void:\n\tget_tree().get_first_node_in_group(&\"made_up_group\")\n",
		"res://made_up/b.gd": "func f(n: Node) -> bool:\n\treturn n.is_in_group(&\"made_up_joined\")\n",
		"res://made_up/c.gd": "func g() -> Array:\n\treturn get_tree().get_nodes_in_group(&\"made_up_wrong\")\n",
	}
	var files := {
		"res://made_up/joiner.gd": "func _ready() -> void:\n\tadd_to_group(&\"made_up_joined\")\n",
		"res://made_up/other.gd": "func _ready() -> void:\n\tadd_to_group(&\"something_else\")\n",
	}
	var joiners := {"made_up_joined": "res://made_up/joiner.gd", "made_up_wrong": "res://made_up/other.gd"}
	var read := func(path: String) -> String: return files.get(path, "")
	var looked_up := _looked_up(sources)
	if looked_up.keys().size() != 3:
		fail("expected 3 looked-up groups from the made-up files, got %s" % [looked_up.keys()])
	var notes: Array[String] = []
	var problems := _problems(looked_up, joiners, {}, read, notes)
	var text := "\n".join(problems)
	if not text.contains("group made_up_group is looked up but has no joiner listed"):
		fail("a lookup with no joiner was not reported: %s" % [problems])
	if not text.contains("group made_up_wrong: res://made_up/other.gd does not add nodes to it"):
		fail("a joiner that does not add the group was not reported: %s" % [problems])
	if text.contains("made_up_joined"):
		fail("a properly joined group was reported: %s" % [problems])
	# The same missing joiner listed as pending is a note, not a failure.
	notes.clear()
	problems = _problems(looked_up, joiners.merged({"made_up_group": "res://made_up/other.gd"}),
			{"made_up_group": 0}, read, notes)
	if "\n".join(problems).contains("made_up_group") or notes.size() != 1:
		fail("a pending group should print one note and not fail: problems %s, notes %s" % [problems, notes])
