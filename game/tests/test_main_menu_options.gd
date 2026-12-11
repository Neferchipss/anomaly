extends RefCounted
## The title screen's OPTIONS button opens the real OptionsMenu (volume, bindings, gameplay,
## video), and saved settings are applied from the first screen. (#709)

const MAIN_MENU_SCENE := preload("res://ui/menu/main_menu.tscn")
const SettingsScript := preload("res://ui/options/settings.gd")
const TEST_PATH := "user://settings_main_menu_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_options_opens_full_menu_and_volume_persists() -> void:
	AudioBuses.ensure_loaded()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	DirAccess.remove_absolute(TEST_PATH)
	var saved_shared: Settings = SettingsScript._shared
	var saved_music: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music"))
	var saved_mute: bool = AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music"))
	SettingsScript._shared = SettingsScript.new(TEST_PATH)

	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	menu.set("allow_quit", false)
	tree.root.add_child(menu)
	await tree.process_frame

	var options_btn: Button = menu.get_node("%OptionsButton") as Button
	var options_menu: OptionsMenu = menu.get_node("%OptionsMenu") as OptionsMenu
	if options_menu == null:
		fail("main menu has no OptionsMenu")
	else:
		if options_menu.is_open():
			fail("OptionsMenu must start closed")
		options_btn.pressed.emit()
		await tree.process_frame
		if not options_menu.is_open():
			fail("pressing OPTIONS should show the OptionsMenu")

		var slider: HSlider = options_menu.get("_controls")[&"music_volume"] as HSlider
		slider.value = 40.0
		var bus: int = AudioServer.get_bus_index(&"Music")
		if not is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.4)):
			fail("music_volume 40 should set the Music bus to linear_to_db(0.4), got %f" % AudioServer.get_bus_volume_db(bus))
		var reloaded := SettingsScript.new(TEST_PATH)
		reloaded.load_and_apply()
		if reloaded.get_value(&"music_volume") != 40:
			fail("music_volume 40 should survive a Settings reload, got %s" % reloaded.get_value(&"music_volume"))

		options_menu.close()
		await tree.process_frame
		if not options_btn.has_focus():
			fail("closing Options should return focus to the OPTIONS button")
		if int(menu.call("get_active_subpanel")) != 0:
			fail("closing Options should return to the main panel")

	menu.get_parent().remove_child(menu)
	menu.free()
	var bus_idx: int = AudioServer.get_bus_index(&"Music")
	AudioServer.set_bus_volume_db(bus_idx, saved_music)
	AudioServer.set_bus_mute(bus_idx, saved_mute)
	SettingsScript._shared = saved_shared
	DirAccess.remove_absolute(TEST_PATH)


func test_menu_ready_loads_settings() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var saved_shared: Settings = SettingsScript._shared
	SettingsScript._shared = null  # a fresh launch: nothing has asked for Settings yet
	var menu: Control = MAIN_MENU_SCENE.instantiate() as Control
	tree.root.add_child(menu)
	await tree.process_frame
	if SettingsScript._shared == null:
		fail("main menu _ready should call Settings.shared() so saved settings apply at launch")
	menu.get_parent().remove_child(menu)
	menu.free()
	SettingsScript._shared = saved_shared
