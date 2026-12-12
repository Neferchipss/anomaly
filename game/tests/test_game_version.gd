extends RefCounted

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_version_format() -> void:
	var v: String = GameVersion.get_version()
	var re := RegEx.new()
	re.compile("^\\d+\\.\\d+\\.\\d+$")
	if v.is_empty() or re.search(v) == null:
		fail("version '%s' is not major.minor.patch" % v)


func test_export_presets_match() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("res://export_presets.cfg") != OK:
		fail("cannot load export_presets.cfg")
		return
	var want: String = GameVersion.get_version() + ".0"
	var windows := 0
	for section: String in cfg.get_sections():
		if not section.ends_with(".options"):
			continue
		var preset: String = section.trim_suffix(".options")
		if str(cfg.get_value(preset, "platform", "")) != "Windows Desktop":
			continue
		windows += 1
		for key: String in ["application/file_version", "application/product_version"]:
			var got: String = str(cfg.get_value(section, key, ""))
			if got != want:
				fail("%s %s is '%s', want '%s'" % [preset, key, got, want])
	if windows == 0:
		fail("no Windows preset found")


func test_telemetry_header_has_build() -> void:
	var t := BotTelemetry.new()
	var data: Dictionary = t.to_dictionary()
	var line := "build=%s" % str(data.get("build", ""))
	if not line.contains("build=" + GameVersion.get_version()):
		fail("telemetry header lacks build=<version>: %s" % line)
