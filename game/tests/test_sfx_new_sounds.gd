extends RefCounted
## #2066: the perfect-parry bell, the parry arm, the name slam and the scrap-metal UI sounds. Each
## event plays exactly one new sound, on the right bus, and the UI ones also while the tree is paused.

const PLAYER := preload("res://player/player.tscn")
const COMBAT_AUDIO := preload("res://audio/combat_audio.tscn")
const AttackScript := preload("res://combat/parryable_attack.gd")

var _failed: Array[String] = []
var _heard: Array[StringName] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fail(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


func _drop(node: Node) -> void:
	if is_instance_valid(node):
		node.get_parent().remove_child(node)
		node.free()
	_tree().paused = false


func _audio() -> Node:
	var audio: Node = COMBAT_AUDIO.instantiate()
	_tree().root.add_child(audio)
	return audio


func _ui() -> UiSfx:
	var ui: UiSfx = UiSfx.shared()
	await _frames()
	_heard.clear()
	ui.sound_played.connect(_on_ui_sound)
	return ui


func _on_ui_sound(id: StringName, _player: AudioStreamPlayer) -> void:
	_heard.append(id)


func _done_ui(ui: UiSfx) -> void:
	ui.sound_played.disconnect(_on_ui_sound)


func _expect_one(ui: UiSfx, id: StringName, trigger: Callable, what: String) -> void:
	_heard.clear()
	trigger.call()
	await _frames()
	if _heard != [id]:
		fail("%s: heard %s, expected only %s" % [what, _heard, id])
		return
	var player: AudioStreamPlayer = ui.get_player(id)
	_check(String(player.bus) == "UI", "%s: %s on bus %s" % [what, id, player.bus])
	_check(player.stream != null and player.stream.resource_path.contains("/sfx_ui_%s_" % id),
			"%s: %s does not play its recorded file" % [what, id])
	_check(player.playing, "%s: %s is not playing" % [what, id])


# --- Perfect parry ------------------------------------------------------------

func _duck_db() -> float:
	var bus: int = AudioServer.get_bus_index(&"Music")
	var total: float = 0.0
	for i: int in AudioServer.get_bus_effect_count(bus):
		var amp := AudioServer.get_bus_effect(bus, i) as AudioEffectAmplify
		if amp != null:
			total += amp.volume_db
	return total


func test_perfect_bell_pitch_rises_with_the_streak() -> void:
	var audio: Node = _audio()
	var ability := Node.new()
	var script := GDScript.new()
	script.source_code = "extends Node\nvar perfect_streak: int = 1\n"
	script.reload()
	ability.set_script(script)
	ability.add_to_group(&"parry_ability")
	_tree().root.add_child(ability)
	var played: Array = []
	audio.sound_played.connect(func(cue: StringName, stream: AudioStream, player: Node) -> void:
		played.append([cue, stream, player]))
	# streak -> semitones up
	for step: Array in [[1, 0], [2, 2], [3, 4], [5, 4]]:
		ability.set(&"perfect_streak", step[0])
		played.clear()
		Events.parry_perfect.emit(null)
		if played.size() != 1:
			fail("streak %d: %d sounds for one perfect parry" % [step[0], played.size()])
			continue
		var player: AudioStreamPlayer = played[0][2]
		_check((played[0][1] as AudioStream).resource_path.ends_with("sfx_combat_parry_perfect_01.ogg"),
				"not the bell: %s" % (played[0][1] as AudioStream).resource_path)
		_check(String(player.bus) == "SFX", "bell on bus %s" % player.bus)
		var want: float = pow(2.0, float(step[1]) / 12.0)
		_check(is_equal_approx(player.pitch_scale, want),
				"streak %d: pitch %.4f, expected %.4f" % [step[0], player.pitch_scale, want])
	_drop(ability)
	_drop(audio)


func test_perfect_bell_ducks_the_music_for_a_quarter_second() -> void:
	var audio: Node = _audio()
	_check(is_equal_approx(_duck_db(), 0.0), "music is ducked before any parry")
	Events.parry_perfect.emit(null)
	_check(is_equal_approx(_duck_db(), -6.0), "duck is %.2f dB, expected -6" % _duck_db())
	await _tree().create_timer(0.15, true, false, true).timeout
	_check(is_equal_approx(_duck_db(), -6.0), "duck ended before 0.15 s")
	await _tree().create_timer(0.25, true, false, true).timeout
	_check(is_equal_approx(_duck_db(), 0.0), "duck still %.2f dB after 0.4 s" % _duck_db())
	Events.parry_perfect.emit(null)
	_drop(audio)
	_check(is_equal_approx(_duck_db(), 0.0), "music stays ducked after the combat audio leaves")


# --- Parry press ---------------------------------------------------------------

func test_every_parry_press_plays_the_arm_quietly() -> void:
	var world := Node3D.new()
	_tree().root.add_child(world)
	var player: Node3D = PLAYER.instantiate()
	world.add_child(player)
	var audio: Node = _audio()
	var parry: Node = player.get_node(^"Abilities/Parry")
	parry.set_physics_process(false)
	await _frames()
	var arms: Array = []
	audio.sound_played.connect(func(cue: StringName, stream: AudioStream, voice: Node) -> void:
		if cue == &"parry_arm":
			arms.append([stream, voice.get(&"volume_db"), voice.get(&"pitch_scale"), String(voice.get(&"bus"))]))
	var pitches: Dictionary = {}
	for i: int in 12:
		parry.call(&"reset")
		arms.clear()
		_check(parry.call(&"press"), "press refused")
		if arms.size() != 1:
			fail("press %d: parry arm played %d times" % [i, arms.size()])
			break
		var clang_db: float = Tune.data.combat_audio_parry_clang_db
		_check((arms[0][0] as AudioStream).resource_path.ends_with("sfx_combat_parry_arm_01.ogg"), "wrong file")
		_check(is_equal_approx(arms[0][1], clang_db - 10.0), "arm at %.1f dB, clang %.1f" % [arms[0][1], clang_db])
		_check(arms[0][2] >= 0.95 and arms[0][2] <= 1.05, "arm pitch %.3f" % arms[0][2])
		_check(arms[0][3] == "SFX", "arm on bus %s" % arms[0][3])
		pitches[snappedf(arms[0][2], 0.0001)] = true
	_check(pitches.size() > 1, "arm pitch never varies")
	_drop(audio)
	_drop(world)


# --- Name slam ------------------------------------------------------------------

func test_name_slam_replaces_the_stand_in() -> void:
	var ui: UiSfx = await _ui()
	var audio: Node = _audio()
	var intro: Node = (load("res://ui/codex/enemy_intro.tscn") as PackedScene).instantiate()
	_tree().root.add_child(intro)
	await _frames()
	intro.set_process(false)
	intro.call(&"play", &"jackal_claw")
	_check(_tree().paused, "the intro should pause the fight")
	await _frames()
	_heard.clear()
	var slams: int = ui.play_counts[&"name_slam"]
	# past the hit of the name, short of the card
	intro.call(&"_advance_entrance", 1.0)
	_check(ui.play_counts[&"name_slam"] == slams + 1, "name slam played %d times" % (ui.play_counts[&"name_slam"] - slams))
	var player: AudioStreamPlayer = ui.get_player(&"name_slam")
	_check(player.playing and String(player.bus) == "UI", "slam not playing on UI (bus %s)" % player.bus)
	_check(player.stream.resource_path.contains("/sfx_ui_name_slam_0"), "slam plays %s" % player.stream.resource_path)
	_check(not ui.get_player(&"pause_open").playing, "the old stand-in sounds on top of the slam")
	_done_ui(ui)
	_drop(intro)
	_drop(audio)


# --- UI kit -----------------------------------------------------------------------

func test_a_plate_sounds_on_focus_and_press_while_paused() -> void:
	var ui: UiSfx = await _ui()
	var screen := Control.new()
	screen.process_mode = Node.PROCESS_MODE_ALWAYS
	_tree().root.add_child(screen)
	var plate := MetalPlate.new()
	plate.text = "PLATE"
	screen.add_child(plate)
	await _frames()
	for paused: bool in [false, true]:
		_tree().paused = paused
		plate.release_focus()
		await _expect_one(ui, &"plate_focus", func() -> void: plate.grab_focus(), "focus, paused %s" % paused)
		await _expect_one(ui, &"plate_press", func() -> void: plate.pressed.emit(), "press, paused %s" % paused)
	# a screen that still asks for the old click gets the plate press
	await _expect_one(ui, &"plate_press", func() -> void: UiSfx.play(&"click"), "old click id")
	_done_ui(ui)
	_drop(screen)


func test_a_weld_bar_filling_sounds_once() -> void:
	var ui: UiSfx = await _ui()
	var bar := WeldBar.new()
	bar.size = Vector2(100, 18)
	_tree().root.add_child(bar)
	await _frames()
	await _tree().create_timer(UiSfx.WELD_GAP_MS / 1000.0 + 0.1, true, false, true).timeout
	_tree().paused = true
	_heard.clear()
	bar.value = 1.0
	await _frames()
	_check(_heard.is_empty(), "a bar that is just set full sounded: %s" % [_heard])
	bar.value = 0.5
	await _expect_one(ui, &"weld", func() -> void: bar.value = 1.0, "bar fills while paused")
	bar.value = 1.0
	await _frames()
	_done_ui(ui)
	_drop(bar)
	var slider := HSlider.new()
	_tree().root.add_child(slider)
	var rail := WeldBar.new()
	slider.add_child(rail)
	await _tree().create_timer(UiSfx.WELD_GAP_MS / 1000.0 + 0.1, true, false, true).timeout
	var welds: int = ui.play_counts[&"weld"]
	rail.value = 0.5
	rail.value = 1.0
	_check(ui.play_counts[&"weld"] == welds, "a slider dragged to the end sounded a weld")
	_drop(slider)


func test_buying_a_skill_plays_one_weld() -> void:
	var ui: UiSfx = await _ui()
	var sfx: SkillSfx = (load("res://audio/skills/skill_sfx.tscn") as PackedScene).instantiate()
	sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	_tree().root.add_child(sfx)
	var bar := WeldBar.new()
	_tree().root.add_child(bar)
	await _frames()
	_tree().paused = true
	_heard.clear()
	sfx.play_buy()
	# the seams weld right after the purchase
	bar.value = 0.5
	bar.value = 1.0
	await _frames()
	var voice: AudioStreamPlayer = sfx.get_player(&"buy")
	_check(voice.stream.resource_path.ends_with("sfx_ui_weld_01.ogg"), "buy plays %s" % voice.stream.resource_path)
	_check(voice.playing and String(voice.bus) == "UI", "buy not playing on UI")
	_check(_heard.is_empty(), "a second sound on top of the buy: %s" % [_heard])
	_done_ui(ui)
	_drop(bar)
	_drop(sfx)
