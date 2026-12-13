extends RefCounted
## DESIGN.md body vs its "Decided 2026-12-11" block (#1446): the block wins, so wording it retired
## must not reappear in the text above it, where a worker would read it first.

const DOC := "../design/DESIGN.md"
const DECIDED_HEADING := "## Decided 2026-12-11"
const RETIRED: Array[String] = [
	"harder difficulty", "harder-difficulty", "difficulty settings", "heartbeat", "stinger",
	"petal saw", "clears saws", "waits until fired", "two parries", "pays no skill points",
	"boss pays nothing",
]
## The one sentence that may name a retired idea, because it states the decision.
const ALLOWED := "No harder difficulty."

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_body_matches_decided_rules() -> void:
	var path: String = ProjectSettings.globalize_path("res://").path_join(DOC).simplify_path()
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
	var found_heading := false
	var death_row := 0
	for i: int in lines.size():
		if lines[i].begins_with(DECIDED_HEADING):
			found_heading = true
			break
		var line: String = lines[i].replace(ALLOWED, "").to_lower()
		for phrase: String in RETIRED:
			if line.contains(phrase):
				fail("DESIGN.md line %d: retired wording \"%s\"" % [i + 1, phrase])
		if lines[i].begins_with("| Death |"):
			death_row = i + 1
			if not line.contains("50%"):
				fail("DESIGN.md line %d: the Death row lacks the 50%% health floor" % death_row)
	if not found_heading:
		fail("DESIGN.md: heading \"%s\" not found" % DECIDED_HEADING)
	if death_row == 0:
		fail("DESIGN.md: no Death row above the Decided block")
