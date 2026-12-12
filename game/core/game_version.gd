class_name GameVersion
extends RefCounted
## The build version, read from `application/config/version` in project.godot.


static func get_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
