extends RefCounted
## #889: every UI sound id plays its recorded file, from the real screen that triggers it, and two plays
## in a row pick different takes when there is more than one.

const UI_SFX_PATH := "res://audio/ui/ui_sfx.gd"
const DIR := "res://audio/sfx/ui"
const SKILLS_PATH := "user://sfx_ui_test_skills.cfg"

## id -> [minimum takes, target seconds from SFX-LIST.md]
const IDS: Dictionary = {
	&"plate_focus": [1, 0.45], &"plate_press": [1, 0.35], &"weld": [1, 2.6], &"name_slam": [2, 2.0], &"back": [1, 0.2], &"start_game": [1, 0.7],
	&"slider_tick": [2, 0.05], &"toggle_on": [1, 0.12], &"toggle_off": [1, 0.12],
	&"pause_open": [1, 0.35], &"pause_close": [1, 0.3], &"death_screen": [1, 1.5],
	&"level_clear_sting": [1, 2.5], &"tally_tick": [2, 0.06], &"new_best": [1, 0.8],
	&"skill_buy": [1, 0.45], &"skill_refund": [1, 0.4], &"skill_denied": [1, 0.2],
	&"skill_point_earned": [1, 0.55], &"upgrades_open": [1, 0.4], &"ledger_page": [1, 0.45],
	&"story_caption": [1, 0.3], &"hud_ammo_low": [1, 0.2],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in range(count):
		await _tree().process_frame


func _ui() -> Node:
	if not ResourceLoader.exists(UI_SFX_PATH):
		fail("%s does not exist" % UI_SFX_PATH)
		return null
	var ui: Node = load(UI_SFX_PATH).call(&"shared")
	await _frames()
	return ui


func _count(ui: Node, id: StringName) -> int:
	return int((ui.get(&"play_counts") as Dictionary).get(id, 0))


func _is_file(stream: AudioStream, id: StringName) -> bool:
	return stream is AudioStreamOggVorbis and stream.get_length() > 0.0 \
			and (stream.resource_path.contains("/sfx_ui_%s_" % id) or stream.resource_path.is_empty())


## Runs `trigger` and checks `id` played once more, on the UI bus, from its recorded file.
func _expect(ui: Node, id: StringName, trigger: Callable, what: String) -> void:
	var before: int = _count(ui, id)
	trigger.call()
	await _frames()
	if _count(ui, id) <= before:
		fail("%s: did not play %s" % [what, id])
		return
	var player: AudioStreamPlayer = ui.call(&"get_player", id)
	if not _is_file(player.stream, id):
		fail("%s: %s stream is not its recorded file (%s)" % [what, id, player.stream])
	if String(player.bus) != "UI":
		fail("%s: %s on bus %s" % [what, id, player.bus])
	if player.pitch_scale < 0.85 or player.pitch_scale > 1.19:
		fail("%s: %s pitch %.3f" % [what, id, player.pitch_scale])


func _spawn(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	_tree().root.add_child(node)
	return node


func _drop(node: Node) -> void:
	if is_instance_valid(node):
		node.get_parent().remove_child(node)
		node.free()
	_tree().paused = false


func test_files_exist_load_and_fit_their_length() -> void:
	for id: StringName in IDS:
		var found: int = 0
		for n: int in range(1, 9):
			var path: String = "%s/sfx_ui_%s_%02d.ogg" % [DIR, id, n]
			if not FileAccess.file_exists(path):
				continue
			found += 1
			var stream: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) \
					else AudioStreamOggVorbis.load_from_file(path)
			if stream == null:
				fail("%s does not load as an AudioStream" % path)
			elif stream.get_length() <= 0.02 or stream.get_length() > float(IDS[id][1]) + 0.01:
				fail("%s length %.3f s, target %.2f" % [path, stream.get_length(), IDS[id][1]])
		if found < int(IDS[id][0]):
			fail("%s has %d takes, expected at least %d" % [id, found, IDS[id][0]])


func test_two_plays_in_a_row_pick_different_takes() -> void:
	var ui: Node = await _ui()
	if ui == null:
		return
	var script: GDScript = load(UI_SFX_PATH)
	for id: StringName in IDS:
		if int(IDS[id][0]) < 2:
			continue
		var previous: AudioStream = null
		for i: int in range(12):
			script.call(&"play", id)
			var stream: AudioStream = (ui.call(&"get_player", id) as AudioStreamPlayer).stream
			if stream == previous:
				fail("%s played the same take twice in a row" % id)
				break
			previous = stream


func test_player_keeps_playing_while_the_tree_is_paused() -> void:
	var ui: Node = await _ui()
	if ui != null and ui.process_mode != Node.PROCESS_MODE_ALWAYS:
		fail("UiSfx must run while the tree is paused")


func test_pause_menu_sounds() -> void:
	var ui: Node = await _ui()
	if ui == null:
		return
	var menu: Node = _spawn("res://ui/pause/pause_menu.tscn")
	await _frames()
	var hovers: int = _count(ui, &"plate_focus")
	await _expect(ui, &"pause_open", func() -> void: menu.call(&"pause"), "pause")
	if _count(ui, &"plate_focus") != hovers:
		fail("opening the pause menu ticked a hover on top of its own sound")
	var button: Button = menu.get_node("%OptionsButton")
	await _expect(ui, &"plate_focus", func() -> void: button.grab_focus(), "focus moves to a button")
	await _expect(ui, &"plate_press", func() -> void: button.pressed.emit(), "press Options")
	var options: Node = menu.get_node("%OptionsMenu")
	var controls: Dictionary = options.get(&"_controls")
	var slider: HSlider = controls[&"mouse_sensitivity"]
	var settings: Object = options.get(&"settings")
	var was: float = slider.value
	await _expect(ui, &"slider_tick", func() -> void: slider.value = was + slider.step, "slider step")
	settings.call(&"set_value", &"mouse_sensitivity", was)
	var gore: Button = controls[&"gore"]
	var gore_was: bool = settings.call(&"get_value", &"gore")
	settings.call(&"set_value", &"gore", false)
	await _expect(ui, &"toggle_on", func() -> void: gore.pressed.emit(), "toggle on")
	await _expect(ui, &"toggle_off", func() -> void: gore.pressed.emit(), "toggle off")
	settings.call(&"set_value", &"gore", gore_was)
	await _expect(ui, &"back", func() -> void: options.call(&"close"), "close Options")
	await _expect(ui, &"pause_close", func() -> void: menu.call(&"resume"), "resume")
	_drop(menu)


func test_death_screen_sounds() -> void:
	var ui: Node = await _ui()
	if ui == null:
		return
	var screen: Node = _spawn("res://ui/death/death_screen.tscn")
	await _expect(ui, &"death_screen", func() -> void: screen.call(&"open"), "death screen opens")
	var menu_button: Button = screen.get_node("%MainMenuButton")
	await _expect(ui, &"plate_focus", func() -> void: menu_button.grab_focus(), "death screen focus")
	screen.call(&"close")
	_drop(screen)


func test_level_clear_sounds() -> void:
	var ui: Node = await _ui()
	if ui == null:
		return
	var screen: Node = _spawn("res://ui/level_clear/level_clear_screen.tscn")
	screen.set(&"allow_scene_change", false)
	var stamps: int = _count(ui, &"new_best")
	var ticks: int = _count(ui, &"tally_tick")
	var source := Node.new()
	var script := GDScript.new()
	script.source_code = "extends Node\nfunc get_level(_id):\n\treturn {\"mark_done\": true, \"marks\": {}, \"salvage\": 1, \"salvage_total\": 12, \"remnants\": 0, \"remnants_total\": 5, \"secrets\": 0, \"secrets_total\": 2}\n"
	script.reload()
	source.set_script(script)
	screen.set(&"ledger", source)
	await _expect(ui, &"level_clear_sting", func() -> void: screen.call(&"open", &"level_1", 0.001), "level clear")
	await _tree().create_timer(1.1, true, false, true).timeout
	if screen.get_node("%NewBestLabel").visible and _count(ui, &"new_best") <= stamps:
		fail("NEW BEST showed without its stamp")
	if _count(ui, &"tally_tick") < ticks + 2:
		fail("the Ledger strip typed in without ticks")
	source.free()
	_drop(screen)


func test_upgrades_screen_sounds() -> void:
	var ui: Node = await _ui()
	if ui == null:
		return
	DirAccess.remove_absolute(SKILLS_PATH)
	var skills: Node = load("res://autoload/skills.gd").new()
	skills.set(&"save_path", SKILLS_PATH)
	_tree().root.add_child(skills)
	skills.call(&"award", &"test", 3)
	var screen: Node = (load("res://ui/skills/upgrades_screen.tscn") as PackedScene).instantiate()
	screen.set(&"skills", skills)
	_tree().root.add_child(screen)
	await _expect(ui, &"upgrades_open", func() -> void: screen.call(&"open"), "upgrades open")
	var sfx: Node = screen.get(&"sfx")
	for step: Array in [[&"buy", "quick_hands"], [&"refund", "RefundButton"], [&"denied", "RefundButton"]]:
		var button: Button = screen.call(&"card", &"quick_hands") if step[1] == "quick_hands" else screen.get_node("%RefundButton")
		var before: int = int((sfx.get(&"play_counts") as Dictionary).get(step[0], 0))
		button.pressed.emit()
		await _frames()
		var player: AudioStreamPlayer = sfx.call(&"get_player", step[0])
		if int((sfx.get(&"play_counts") as Dictionary).get(step[0], 0)) != before + 1:
			fail("upgrades %s did not play" % step[0])
		elif not _is_file(player.stream, &"weld" if step[0] == &"buy" else StringName("skill_%s" % step[0])):
			fail("upgrades %s plays the synth, not the file (%s)" % [step[0], player.stream.resource_path])
	await _expect(ui, &"back", func() -> void: screen.call(&"close"), "upgrades close")
	_drop(screen)
	_drop(skills)
	DirAccess.remove_absolute(SKILLS_PATH)


func test_skill_point_award_plays_in_a_level_hud() -> void:
	var ui: Node = await _ui()
	if ui == null:
		return
	var hud: Node = _spawn("res://ui/hud/hud.tscn")
	await _frames()
	await _expect(ui, &"skill_point_earned", func() -> void: Events.skill_point_awarded.emit(&"test:sfx", 1),
			"skill point awarded")
	# 12-round pistol: 6 rounds is healthy, then down to 1 crosses the low line once.
	Events.weapon_mode_changed.emit(&"pistol")
	Events.ammo_changed.emit(&"pistol", int(Tune.data.pistol_mag_size), -1)
	var before: int = _count(ui, &"hud_ammo_low")
	await _expect(ui, &"hud_ammo_low", func() -> void: Events.ammo_changed.emit(&"pistol", 1, -1), "low ammo")
	Events.ammo_changed.emit(&"pistol", 0, -1)
	await _frames()
	if _count(ui, &"hud_ammo_low") != before + 1:
		fail("the low-ammo tick repeats on every shot")
	var captions: Node = hud.find_child("StoryCaptions", true, false)
	if captions == null:
		fail("hud.tscn has no StoryCaptions")
	else:
		await _expect(ui, &"story_caption", func() -> void: captions.call(&"_enqueue", "sfx_test", "A caption."),
				"story caption")
	_drop(hud)


func test_main_menu_sounds() -> void:
	var ui: Node = await _ui()
	if ui == null:
		return
	var menu: Node = (load("res://ui/menu/main_menu.tscn") as PackedScene).instantiate()
	menu.set(&"allow_scene_change", false)
	menu.set(&"allow_quit", false)
	var hovers: int = _count(ui, &"plate_focus")
	_tree().root.add_child(menu)
	await _frames()
	if _count(ui, &"plate_focus") != hovers:
		fail("the title menu ticked a hover just by appearing")
	var play: Button = menu.get_node("%PlayButton")
	await _expect(ui, &"start_game", func() -> void: play.pressed.emit(), "PLAY")
	menu.call(&"open_levels")
	await _frames()
	var rows: Array = menu.get(&"_level_rows")
	var ledger_button: Button = rows[0].get(&"ledger_button")
	await _expect(ui, &"ledger_page", func() -> void: ledger_button.pressed.emit(), "Ledger page opens")
	var page: Node = menu.get(&"_ledger_page")
	await _expect(ui, &"back", func() -> void: page.call(&"close"), "Ledger page closes")
	var back: Button = menu.get_node("%LevelsBackButton")
	await _expect(ui, &"back", func() -> void: back.pressed.emit(), "Levels back")
	_drop(menu)
