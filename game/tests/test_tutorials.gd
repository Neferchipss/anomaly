extends RefCounted
## #1954: every Tutorials entry and every skill has a live demo that runs 5 s and changes nothing in
## the game; the page works with pad and keys.

const Catalog := preload("res://ui/tutorials/demo_catalog.gd")
const DEMO := preload("res://ui/tutorials/demo_player.tscn")
const SCREEN := preload("res://ui/tutorials/tutorials_screen.tscn")
const PAUSE := preload("res://ui/pause/pause_menu.tscn")
const SEEN := "user://test_tutorials_seen.cfg"
const PRIVATE := "user://test_tutorials_%s.cfg"

var _failed: Array[String] = []
var _heard: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_entry_and_skill_has_a_demo() -> void:
	for item: Dictionary in Catalog.ENTRIES:
		if Catalog.demo(item["id"]).is_empty():
			fail("no demo for entry %s" % item["id"])
	for def: Dictionary in SkillTree.NODES:
		var demo: Dictionary = Catalog.demo(Catalog.skill_demo_id(def["id"]))
		if demo.is_empty() or not (demo["skills"] as Array).has(def["id"]):
			fail("no demo with the skill on for %s" % def["id"])


## Runs all of them for a full loop behind a paused tree, as from the pause menu.
func test_demos_run_and_change_nothing() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var player: DemoPlayer = DEMO.instantiate()
	tree.root.add_child(player)
	Events.enemy_killed.connect(_hear)
	Events.hit_landed.connect(_hear_hit)
	# private save files: the headless ones are shared by every checkout on this machine
	var real_skills: String = Skills.save_path
	var real_ledger: String = Ledger.save_path
	var real_progress: Progress = Progress._shared
	Skills.save_path = PRIVATE % "skills"
	Ledger.save_path = PRIVATE % "ledger"
	Progress._shared = Progress.new(PRIVATE % "progress")  # its listener is the game's
	for file: String in ["skills", "ledger", "progress"]:
		if FileAccess.file_exists(PRIVATE % file):
			DirAccess.remove_absolute(PRIVATE % file)
	var owned: Array = Skills.owned_ids()
	var points: int = Skills.points_earned()
	var listeners: int = _listeners()
	tree.paused = true
	var ids: Array = []
	for item: Dictionary in Catalog.ENTRIES:
		ids.append(item["id"])
	for def: Dictionary in SkillTree.NODES:
		ids.append(Catalog.skill_demo_id(def["id"]))
	# the same 1/60 s physics step, four times as fast, so 31 loops don't take minutes
	var tick_rate: int = Engine.physics_ticks_per_second
	var max_steps: int = Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = tick_rate * 4
	Engine.max_physics_steps_per_frame = 32
	var hits: Dictionary = {}
	for id: StringName in ids:
		if not player.play(id):
			fail("%s did not start" % id)
			continue
		var damage: float = 0.0
		var frames: int = 0
		while player.loops == 0 and frames < 1200:
			# a demo's hit-stop sets the time scale back to 1
			if Engine.time_scale == 1.0:
				Engine.time_scale = 4.0
			await tree.physics_frame
			frames += 1
			damage = maxf(damage, _damage_in(player))
		if player.loops == 0:
			fail("%s did not reach its loop" % id)
		hits[id] = damage
		player.stop()
	# the moves must actually happen, not just play an empty stage
	for id: StringName in [&"pistol", &"rifle", &"volley", &"weakpoint", &"melee", &"satchel",
			&"rage", &"skill_domino", &"skill_deadeye"]:
		if float(hits.get(id, 0.0)) <= 0.0:
			fail("%s never damaged its target" % id)
	tree.paused = false
	Engine.physics_ticks_per_second = tick_rate
	Engine.max_physics_steps_per_frame = max_steps
	if not _heard.is_empty():
		fail("the game heard %d demo events" % _heard.size())
	if Skills.owned_ids() != owned or Skills.points_earned() != points:
		fail("skills changed")
	for file: String in ["skills", "ledger", "progress"]:
		if FileAccess.file_exists(PRIVATE % file):
			fail("a demo wrote the %s save" % file)
	if _listeners() != listeners:
		fail("Events listeners %d -> %d" % [listeners, _listeners()])
	if Input.is_action_pressed(&"fire") or Input.is_action_pressed(&"move_forward"):
		fail("an action stayed held")
	if Engine.time_scale != 1.0:
		fail("time scale left at %s" % Engine.time_scale)
	Events.enemy_killed.disconnect(_hear)
	Events.hit_landed.disconnect(_hear_hit)
	player.queue_free()
	Events.level_completed.disconnect(Progress._shared._on_level_completed)
	Progress._shared = real_progress
	Skills.save_path = real_skills
	Ledger.save_path = real_ledger


func test_page_keys_pad_lock_and_new() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if FileAccess.file_exists(SEEN):
		DirAccess.remove_absolute(SEEN)
	var screen: TutorialsScreen = SCREEN.instantiate()
	screen.seen_path = SEEN
	tree.root.add_child(screen)
	var tools: Dictionary = (Skills.get(&"_tools_given") as Dictionary).duplicate()
	Skills.set(&"_tools_given", {&"grapple": true})
	screen.open()
	await tree.process_frame
	if not screen.is_locked(&"satchel") or not screen.button_for(&"satchel").text.contains("LOCKED"):
		fail("a tool the player lacks is not listed as locked")
	if not screen.button_for(&"grapple").text.contains("NEW"):
		fail("a newly unlocked entry is not marked NEW")
	screen.button_for(&"grapple").grab_focus()
	var demo: DemoPlayer = screen.get_node("%Demo")
	if demo.demo_id != &"grapple":
		fail("focus did not start the entry's demo")
	var keys: String = (screen.get_node("%Keys") as Label).text
	if not keys.contains(InputGlyphs.get_action_label(&"grapple", false)):
		fail("keyboard keys missing: %s" % keys)
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_DPAD_DOWN
	press.pressed = true
	tree.root.push_input(press)
	await tree.process_frame
	var pad_keys: String = (screen.get_node("%Keys") as Label).text
	var focused: Control = tree.root.gui_get_focus_owner()
	if focused != screen.button_for(&"satchel"):
		fail("d-pad down did not move to the next entry")
	screen.button_for(&"grapple").grab_focus()
	pad_keys = (screen.get_node("%Keys") as Label).text
	if not pad_keys.contains(InputGlyphs.get_action_label(&"grapple", true)):
		fail("pad keys missing: %s" % pad_keys)
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	tree.root.push_input(back)
	if screen.is_open() or demo.is_playing():
		fail("pad B did not close the page and stop the demo")
	screen.open()
	if screen.button_for(&"grapple").text.contains("NEW"):
		fail("NEW came back after the entry was seen")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	tree.root.push_input(escape)
	if screen.is_open():
		fail("Escape did not close the page")
	Skills.set(&"_tools_given", tools)
	screen.queue_free()
	DirAccess.remove_absolute(SEEN)


func test_pause_menu_opens_it_and_resume_stops_it() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var pause: PauseMenu = PAUSE.instantiate()
	tree.root.add_child(pause)
	pause.pause()
	(pause.get_node("%TutorialsButton") as Button).pressed.emit()
	var screen: TutorialsScreen = pause.get_node("%TutorialsScreen")
	if not screen.is_open():
		fail("the pause menu's TUTORIALS button did not open the page")
	pause.resume()
	if screen.is_open() or (screen.get_node("%Demo") as DemoPlayer).is_playing():
		fail("resume left the demo running")
	pause.queue_free()
	await tree.process_frame


func _hear(_a: Node, _b: bool) -> void:
	_heard.append(1)


func _hear_hit(_a: Node, _b: Vector3, _c: Vector3, _d: float, _e: bool, _f: bool) -> void:
	_heard.append(1)


func _damage_in(player: DemoPlayer) -> float:
	var total: float = 0.0
	if player.stage() == null:
		return total
	for target: Node in player.stage().get(&"targets"):
		var health: Damageable = Damageable.find_on(target)
		total += health.max_health - health.health
	return total


func _listeners() -> int:
	var total: int = 0
	for info: Dictionary in (Events.get_script() as Script).get_script_signal_list():
		total += Events.get_signal_connection_list(info["name"]).size()
	return total
