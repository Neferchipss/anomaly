extends RefCounted
## The game was renamed Anomaly -> DEADPUMP (#2017). A save and settings file made under the old name
## must still load, so the user folder must stay the one the old project name gave.

const OLD_NAME := "Anomaly"
const SAVE_FILE := "rename_proof_progress.cfg"
const SETTINGS_FILE := "rename_proof_settings.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## Where Godot put `user://` for a project called OLD_NAME with no custom user folder.
func _old_user_dir() -> String:
	var godot_dir: String = "godot" if OS.has_feature("linuxbsd") else "Godot"
	return OS.get_data_dir().path_join(godot_dir).path_join("app_userdata").path_join(OLD_NAME)


func test_game_is_called_deadpump() -> void:
	var app_name: String = str(ProjectSettings.get_setting("application/config/name", ""))
	if app_name != "DEADPUMP":
		fail("expected project name 'DEADPUMP', got '%s'" % app_name)


## The web build's file system is case-sensitive and Godot used lowercase `godot` there. A test cannot
## run a web build, so it reads the override.
func test_web_build_keeps_the_old_user_folder() -> void:
	var web_dir: String = str(ProjectSettings.get_setting("application/config/custom_user_dir_name.web", ""))
	var expected: String = "godot/app_userdata/" + OLD_NAME
	if web_dir != expected:
		fail("expected web user dir '%s', got '%s'" % [expected, web_dir])


func test_old_name_save_and_settings_load() -> void:
	var old_dir: String = _old_user_dir()
	DirAccess.make_dir_recursive_absolute(old_dir)
	var save_path: String = old_dir.path_join(SAVE_FILE)
	var settings_path: String = old_dir.path_join(SETTINGS_FILE)

	# Written by absolute path, the way the old build left them on a player's disk.
	var save := ConfigFile.new()
	save.set_value("meta", "format", Progress.FORMAT)
	save.set_value("level_1", "completed", true)
	save.set_value("level_1", "best_time", 83.5)
	save.save(save_path)
	var settings := ConfigFile.new()
	settings.set_value("options.gameplay", "speedrun_timer_enabled", true)
	settings.save(settings_path)

	var progress := Progress.new("user://" + SAVE_FILE)
	if not progress.is_completed(&"level_1") or not is_equal_approx(progress.best_time(&"level_1"), 83.5):
		fail("old save did not load: level_1 completed=%s best=%s (user dir %s, old dir %s)" % [
			progress.is_completed(&"level_1"), progress.best_time(&"level_1"), OS.get_user_data_dir(), old_dir])
	var loaded := Settings.new("user://" + SETTINGS_FILE)
	loaded.load_and_apply()
	if loaded.get_value(&"speedrun_timer_enabled") != true:
		fail("old settings did not load: speedrun_timer_enabled=%s" % loaded.get_value(&"speedrun_timer_enabled"))

	Events.level_completed.disconnect(progress._on_level_completed)
	DirAccess.remove_absolute(save_path)
	DirAccess.remove_absolute(settings_path)
