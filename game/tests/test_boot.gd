extends RefCounted

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_project_settings() -> void:
	var app_name: String = str(ProjectSettings.get_setting("application/config/name", ""))
	if app_name != "Anomaly":
		fail("expected project name 'Anomaly', got '%s'" % app_name)

	var main_scene: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if main_scene != "res://core/boot.tscn":
		fail("expected main_scene 'res://core/boot.tscn', got '%s'" % main_scene)

	var renderer: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))
	if renderer != "forward_plus":
		fail("expected renderer 'forward_plus', got '%s'" % renderer)


func test_boot_scene_has_camera_and_light() -> void:
	var packed: Resource = load("res://core/boot.tscn")
	if not (packed is PackedScene):
		fail("res://core/boot.tscn did not load as a PackedScene")
		return

	var instance: Node = (packed as PackedScene).instantiate()
	if not (instance is Node3D):
		fail("boot.tscn root must be a Node3D, got %s" % instance.get_class())
		instance.free()
		return

	var has_camera: bool = false
	var has_light: bool = false
	for child: Node in instance.get_children():
		if child is Camera3D:
			has_camera = true
		elif child is Light3D:
			has_light = true

	if not has_camera:
		fail("boot.tscn is missing a Camera3D child")
	if not has_light:
		fail("boot.tscn is missing a Light3D child")

	instance.free()


func test_boot_scene_processes_frame() -> void:
	var packed: Resource = load("res://core/boot.tscn")
	if not (packed is PackedScene):
		fail("res://core/boot.tscn did not load as a PackedScene")
		return

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var instance: Node = (packed as PackedScene).instantiate()
	tree.root.add_child(instance)
	await tree.process_frame
	if not instance.is_inside_tree():
		fail("boot.tscn instance was not inside the SceneTree after one frame")
	tree.root.remove_child(instance)
	instance.free()


func test_web_export_preset_has_thread_support_off() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load("res://export_presets.cfg")
	if err != OK:
		fail("failed to load res://export_presets.cfg (err=%d)" % err)
		return

	var found_web: bool = false
	for section: String in cfg.get_sections():
		if section.ends_with(".options"):
			continue
		if str(cfg.get_value(section, "name", "")) == "Web":
			found_web = true
			var platform: String = str(cfg.get_value(section, "platform", ""))
			if platform != "Web":
				fail("Web preset platform must be 'Web', got '%s'" % platform)
			var opt_section: String = section + ".options"
			var threads: Variant = cfg.get_value(opt_section, "variant/thread_support", true)
			if threads != false:
				fail("Web preset must have variant/thread_support=false, got %s" % str(threads))
			break

	if not found_web:
		fail("export_presets.cfg is missing a preset named 'Web'")

