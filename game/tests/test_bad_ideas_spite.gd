extends RefCounted
## #1071: the Spite class (Dead Weight, Paper Skin): unlock order, the two effects, the badge and
## the level card. Uses the real `BadIdeas` autoload (the Health and Breakable nodes look it up there)
## with its own save and Progress, restored afterwards.

const PLAYER := "res://player/player.tscn"
const BreakableScript := preload("res://systems/breakable/breakable.gd")
const RowScript := preload("res://ui/menu/level_row_button.gd")
const SAVE := "user://test_bad_ideas_spite.json"
const PROGRESS := "user://test_bad_ideas_spite_progress.cfg"
const L1 := &"level_1"
const L2 := &"level_2"

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _ideas() -> Node:
	return _tree().root.get_node("BadIdeas")


## Points the autoload at a fresh save and a Progress where level_1 is finished, level_2 is not.
func _begin(level: StringName) -> Node:
	# the runner adds autoloads lazily: let BadIdeas._ready (load_state, signals) run first
	await _tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	var bi: Node = _ideas()
	bi.set("autosave", false)
	bi.set("save_path", SAVE)
	bi.call("reset")
	var progress := Progress.new(PROGRESS)
	progress.call("_on_level_completed", L1, 12.0)
	bi.set("progress", progress)
	bi.call("set_level", level)
	return bi


func _end() -> void:
	var bi: Node = _ideas()
	for id: StringName in bi.call("active"):
		bi.call("set_active", id, false)
	bi.set("mercy_ids", [] as Array[StringName])
	bi.set("progress", null)
	bi.set("level_id", &"")
	bi.set("autosave", true)
	bi.set("save_path", bi.get("HEADLESS_SAVE_PATH"))
	bi.call("load_state")
	if _world != null:
		_world.get_parent().remove_child(_world)
		_world.free()
		_world = null


func _contraband(bi: Node, count: int) -> void:
	for i: int in count:
		bi.call("on_contraband", L1, StringName("c%d" % i))


func _ticks(count: int) -> void:
	for i: int in count:
		await _tree().physics_frame


func _spawn_world() -> void:
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_player.position = Vector3(0, 0, -8)
	_world.add_child(_player)
	_tree().root.add_child(_world)
	await _ticks(10)


func _prop(kind: String, at: Vector3) -> Node:
	var prop: StaticBody3D = BreakableScript.new()
	prop.set(&"kind", kind)
	prop.set(&"use_kit_art", false)
	prop.set(&"marked", true)
	prop.name = "%s_%d" % [kind, _world.get_child_count()]
	prop.position = at
	_world.add_child(prop)
	return prop


func _pickups() -> Array:
	var found: Array = []
	for child: Node in _world.get_children():
		if child is Area3D and child.get(&"pickup_kind") != null:
			found.append(child)
	return found


func test_locked_until_the_6th_and_7th_contraband() -> void:
	var bi: Node = await _begin(L1)
	_contraband(bi, 5)
	if bi.call("unlocked", &"dead_weight"):
		fail("dead_weight unlocked with 5 Contraband")
	if bi.call("set_active", &"dead_weight", true):
		fail("a locked Dead Weight could be switched on")
	_contraband(bi, 6)
	if not bi.call("unlocked", &"dead_weight"):
		fail("dead_weight still locked after the 6th Contraband")
	if bi.call("unlocked", &"paper_skin"):
		fail("paper_skin unlocked with 6 Contraband")
	_contraband(bi, 7)
	if not bi.call("unlocked", &"paper_skin"):
		fail("paper_skin still locked after the 7th Contraband")
	_end()


func test_no_effect_on_an_unfinished_level() -> void:
	var bi: Node = await _begin(L2)
	_contraband(bi, 7)
	bi.call("set_active", &"paper_skin", true)
	bi.call("set_active", &"dead_weight", true)
	if bi.call("applies", &"paper_skin") or bi.call("applies", &"dead_weight"):
		fail("a Spite idea applied on an unfinished level")
	await _spawn_world()
	var hp: float = _player.get_node("Health").get("health")
	if not is_equal_approx(hp, Tune.data.player_max_health):
		fail("health %s on an unfinished level, expected %s" % [hp, Tune.data.player_max_health])
	_prop("crate", Vector3(6, 0, 0))
	_end()


func test_dead_weight_drops_nothing_but_salvage_counts() -> void:
	var bi: Node = await _begin(L1)
	_contraband(bi, 7)
	await _spawn_world()
	_player.get_node("Health").call("apply_damage", 70.0, null)  # under 50 HP: a plain crate would drop health
	for kind: String in ["crate", "cover_crate"]:
		bi.call("set_active", &"dead_weight", false)
		BreakableScript.reset_arena_budget()
		var control: Node = _prop(kind, Vector3(6, 0, 0))
		await _ticks(1)
		control.call(&"apply_damage", 50.0, _player)
		await _ticks(2)
		if kind == "crate" and _pickups().is_empty():
			fail("control crate dropped nothing, so the Dead Weight check proves nothing")
		for p: Node in _pickups():
			p.free()
		bi.call("set_active", &"dead_weight", true)
		var prop: Node = _prop(kind, Vector3(6, 0, 3))
		var broke: Array = [false]
		prop.connect(&"broken", func(_p: Node) -> void: broke[0] = true)
		await _ticks(1)
		if not bi.call("applies", &"dead_weight"):
			fail("Dead Weight does not apply on a finished level: active %s level %s" % [bi.call("active"), bi.call("current_level")])
		for hit: int in prop.call(&"hits_left"):
			prop.call(&"apply_damage", 50.0, _player)
			await _ticks(2)
		if not broke[0]:
			fail("%s did not break with Dead Weight on (Salvage would not count)" % kind)
		if not _pickups().is_empty():
			fail("%s dropped a pickup with Dead Weight on" % kind)
	_end()


func test_paper_skin_caps_health_at_one_segment_and_restores() -> void:
	var bi: Node = await _begin(L1)
	_contraband(bi, 7)
	bi.call("set_active", &"paper_skin", true)
	await _spawn_world()
	var health: Node = _player.get_node("Health")
	if not is_equal_approx(health.get("health"), 25.0):
		fail("Paper Skin start health %s, expected 25" % health.get("health"))
	var announced: Array = []
	var on_changed := func(h: float, m: float) -> void: announced.append([h, m])
	Events.player_health_changed.connect(on_changed)
	health.call("apply_damage", 20.0, null)
	if not announced.is_empty() and not is_equal_approx(announced.back()[1], 25.0):
		fail("HUD max was %s, expected 25 (one segment)" % announced.back()[1])
	var pickup: Node = (load("res://pickups/health_large.tscn") as PackedScene).instantiate()
	_world.add_child(pickup)
	pickup.global_position = _player.global_position
	await _ticks(8)
	Events.player_health_changed.disconnect(on_changed)
	if not is_equal_approx(health.get("health"), 25.0):
		fail("a large health pickup left %s, expected 25" % health.get("health"))
	if not is_equal_approx(Tune.data.player_max_health, 100.0):
		fail("Tune.data.player_max_health changed to %s" % Tune.data.player_max_health)
	# switching it off lifts the cap at once, and a new level starts at 100
	bi.call("set_active", &"paper_skin", false)
	if not is_equal_approx(health.call("max_health"), 100.0):
		fail("cap after switching off: %s, expected 100" % health.call("max_health"))
	_world.get_parent().remove_child(_world)
	_world.free()
	_world = null
	await _spawn_world()
	if not is_equal_approx(_player.get_node("Health").get("health"), 100.0):
		fail("new level after switching off started at %s, expected 100" % _player.get_node("Health").get("health"))
	# leaving the level restores the rules too
	bi.call("set_active", &"paper_skin", true)
	bi.call("set_level", L2)
	if not is_equal_approx(_player.get_node("Health").call("max_health"), 100.0):
		fail("cap on an unfinished level: %s, expected 100" % _player.get_node("Health").call("max_health"))
	_end()


func test_completing_with_paper_skin_records_one_badge() -> void:
	var bi: Node = await _begin(L1)
	_contraband(bi, 7)
	bi.call("set_active", &"paper_skin", true)
	bi.call("applies", &"paper_skin")  # what the player's Health does at level start
	Events.level_completed.emit(L1, 30.0)
	Events.level_completed.emit(L1, 29.0)
	var got: Array[StringName] = bi.call("badges", L1)
	if got != [&"paper_skin"]:
		fail("badges after a Paper Skin finish: %s, expected [paper_skin] once" % [got])
	if not (bi.call("badges", L2) as Array).is_empty():
		fail("another level got a badge")
	# the badge is saved
	bi.call("save_state")
	bi.call("load_state")
	if (bi.call("badges", L1) as Array).size() != 1:
		fail("the badge did not survive a reload")
	_end()


func test_a_mercy_idea_or_no_idea_records_no_badge() -> void:
	var bi: Node = await _begin(L1)
	_contraband(bi, 7)
	bi.call("set_active", &"paper_skin", true)
	var stand_in := &"stand_in_mercy"
	bi.set("mercy_ids", [stand_in] as Array[StringName])
	(bi.get("_active") as Array).append(stand_in)
	bi.call("applies", &"paper_skin")
	Events.level_completed.emit(L1, 30.0)
	if not (bi.call("badges", L1) as Array).is_empty():
		fail("a Mercy idea was active but a badge was recorded")
	(bi.get("_active") as Array).erase(stand_in)
	bi.call("set_active", &"paper_skin", false)
	bi.call("applies", &"paper_skin")
	Events.level_completed.emit(L1, 30.0)
	if not (bi.call("badges", L1) as Array).is_empty():
		fail("a badge was recorded with no Spite idea on")
	_end()


func test_first_finish_never_earns_a_badge() -> void:
	var bi: Node = await _begin(L2)
	_contraband(bi, 7)
	bi.call("set_active", &"paper_skin", true)
	bi.call("applies", &"paper_skin")
	(bi.get("progress") as Object).call("_on_level_completed", L2, 40.0)  # Progress may hear it first
	Events.level_completed.emit(L2, 40.0)
	if not (bi.call("badges", L2) as Array).is_empty():
		fail("the first finish of a level earned a badge")
	_end()


func test_card_shows_the_badge_after_the_point_pip() -> void:
	var got: String = RowScript.format_card({"badges": [&"paper_skin", &"dead_weight"]})
	var want := "Salvage 0/12 · Remnants 0/5 · Secrets 0/2 · Contraband ▢ · ○ Point · ◆ Paper Skin · ◆ Dead Weight"
	if got != want:
		fail("card: want '%s', got '%s'" % [want, got])
