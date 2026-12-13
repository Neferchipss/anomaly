extends RefCounted
## #1850: the player guide states the health rules, the Rage drain and where the skill terminals are.

const GUIDE_PATH := "res://HOW-TO-PLAY.md"
const Guide := preload("res://tests/test_how_to_play.gd")

var _failed: Array[String] = []


func fail(message: String) -> void:
	_failed.append(message)


func _guide_text() -> String:
	return FileAccess.get_file_as_string(GUIDE_PATH).replace("\r\n", "\n")


func test_terminals_are_not_listed_by_the_old_level_numbers() -> void:
	var text := _guide_text()
	if text.contains("Levels 2, 4 and 5"):
		fail("the guide still says 'Levels 2, 4 and 5'; the game has 3 levels")
	if not Guide._section(text, "## Skill terminals").contains("In each of the 3 levels"):
		fail("'Skill terminals' should say 'In each of the 3 levels'")


func test_health_section_states_the_pickup_numbers() -> void:
	var text := _guide_text()
	if not text.split("\n").has("## Health"):
		fail("the guide has no '## Health' section")
		return
	var health := Guide._section(text, "## Health")
	for heal: float in [Tune.data.health_small_heal, Tune.data.health_large_heal]:
		if not health.contains(Guide._num(heal)):
			fail("'Health' should state the %s heal: %s" % [Guide._num(heal), health])


func test_rage_section_states_the_drain() -> void:
	var rage := Guide._section(_guide_text(), "## Rage")
	for want: String in [
		"%s seconds without gaining" % Guide._num(Tune.data.rage_drain_delay_s),
		"never drains below %s" % Guide._num(Tune.data.rage_drain_floor),
	]:
		if not rage.contains(want):
			fail("'Rage' should say '%s'" % want)
