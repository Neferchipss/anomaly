extends RefCounted

# Export presets (#613): the Windows build preset exists and the Web preset stays as it was.

const PRESETS_PATH := "res://export_presets.cfg"

var _web_preset: Dictionary = {
	"name": "Web",
	"platform": "Web",
	"runnable": true,
	"advanced_options": false,
	"dedicated_server": false,
	"custom_features": "",
	"export_filter": "all_resources",
	"include_filter": "CREDITS.md",
	"exclude_filter": "tests/*,tools/*,*/dev/*,*/proof/*,proof_out/*,*_viewer*.tscn,shaders/test/*,*_viewer*.gd,*_proof.*,*_proof_*,levels/test/*,levels/m2/*,audio/ambience/demo/*,*_debug.*,*_demo.*",
	"export_path": "../web/index.html",
	"patches": PackedStringArray(),
	"encryption_include_filters": "",
	"encryption_exclude_filters": "",
	"seed": 0,
	"encrypt_pck": false,
	"encrypt_directory": false,
	"gdb_debug": false,
	"script_export_mode": 2,
}

var _web_options: Dictionary = {
	"custom_template/debug": "",
	"custom_template/release": "",
	"variant/extensions_support": false,
	"variant/thread_support": false,
	"vram_texture_compression/for_desktop": true,
	"vram_texture_compression/for_mobile": true,
	"html/export_icon": true,
	"html/custom_html_shell": "",
	"html/head_include": "",
	"html/canvas_resize_policy": 2,
	"html/focus_canvas_on_start": true,
	"html/experimental_virtual_keyboard": false,
	"progressive_web_app/enabled": false,
	"progressive_web_app/ensure_cross_origin_isolation_headers": false,
	"progressive_web_app/offline_page": "",
	"progressive_web_app/display": 1,
	"progressive_web_app/orientation": 0,
	"progressive_web_app/icon_144x144": "",
	"progressive_web_app/icon_180x180": "",
	"progressive_web_app/icon_512x512": "",
	"progressive_web_app/background_color": Color(0.08, 0.09, 0.12, 1),
}

var _failed: Array[String] = []


func test_web_preset_unchanged() -> void:
	var cfg := _load()
	var section := _find_preset(cfg, "Web")
	if section.is_empty():
		_failed.append("no Web preset")
		return
	_expect_exact(cfg, section, _web_preset)
	_expect_exact(cfg, section + ".options", _web_options)


func test_windows_preset() -> void:
	var cfg := _load()
	var section := _find_preset(cfg, "Windows Desktop")
	if section.is_empty():
		_failed.append("no Windows Desktop preset")
		return
	_expect(cfg, section, "platform", "Windows Desktop")
	_expect(cfg, section, "export_path", "../build/windows/DEADPUMP.exe")
	var options := section + ".options"
	_expect(cfg, options, "binary_format/architecture", "x86_64")
	_expect(cfg, options, "binary_format/embed_pck", true)
	_expect(cfg, options, "vram_texture_compression/for_desktop", true)
	_expect(cfg, options, "texture_format/s3tc_bptc", true)
	_expect(cfg, options, "codesign/enable", false)
	_expect(cfg, options, "application/product_name", "DEADPUMP")
	_expect(cfg, options, "application/icon", "res://icon.ico")


# Release build filter (#1330): the player's download leaves out tests, tools, proof and dev scenes.
const MENU_SCENE := "res://ui/menu/main_menu.tscn"
const REQUIRED_EXCLUDES: Array[String] = ["tests/*", "tools/*", "*/proof/*", "*/dev/*", "levels/test/*", "proof_out/*",
		"levels/m2/*", "audio/ambience/demo/*", "shaders/test/*", "*_debug.*", "*_demo.*"]


func test_windows_release_filter() -> void:
	var cfg := _load()
	var section := _find_preset(cfg, "Windows Desktop")
	if section.is_empty():
		_failed.append("no Windows Desktop preset")
		return
	var patterns := _exclude_patterns(cfg, section)
	for needed: String in REQUIRED_EXCLUDES:
		if not patterns.has(needed):
			_failed.append("Windows exclude_filter lacks %s" % needed)
	if str(cfg.get_value(section, "include_filter", "")).find("CREDITS.md") < 0:
		_failed.append("Windows include_filter must keep CREDITS.md")
	# Godot lets exclude beat include, so CREDITS.md must not match any exclude pattern.
	if _is_excluded("res://CREDITS.md", patterns):
		_failed.append("Windows exclude_filter removes res://CREDITS.md (the credits screen reads it)")
	for sample: String in ["res://tests/test_boot.gd", "res://tools/export_windows.mjs", "res://enemies/base/proof/x.tscn",
			"res://combat/dev/x.tscn", "res://levels/test/x.tscn", "res://proof_out/a.png", "res://kb/readme.md",
			"res://levels/m2/m2_arena.tscn", "res://audio/ambience/demo/ambience_demo.tscn", "res://shaders/test/comic_test.tscn",
			"res://enemies/boss/boss_debug.tscn", "res://player/feats/feat_demo.gd", "res://vfx/low_health/low_health_demo.tscn",
			"res://audio/sfx/combat/proof-844-waveforms.png", "res://levels/level4/level_4.tscn", "res://levels/level5/level_5.tscn"]:
		if not _is_excluded(sample, patterns):
			_failed.append("%s should be excluded from the Windows build" % sample)


func test_menu_scenes_survive_filter() -> void:
	var cfg := _load()
	var section := _find_preset(cfg, "Windows Desktop")
	if section.is_empty():
		return
	var patterns := _exclude_patterns(cfg, section)
	var seen: Dictionary = {}
	var queue: Array[String] = [MENU_SCENE]
	var re := RegEx.create_from_string("\\[ext_resource [^\\]]*path=\"(res://[^\"]+)\"")
	while not queue.is_empty():
		var path: String = queue.pop_back()
		if seen.has(path):
			continue
		seen[path] = true
		if _is_excluded(path, patterns):
			_failed.append("%s is reachable from the main menu but the Windows filter excludes it" % path)
		if path.get_extension() != "tscn" and path.get_extension() != "tres":
			continue
		for m in re.search_all(FileAccess.get_file_as_string(path)):
			queue.append(m.get_string(1))
	if seen.size() < 2:
		_failed.append("walk from %s found nothing" % MENU_SCENE)


func _exclude_patterns(cfg: ConfigFile, section: String) -> Array[String]:
	var out: Array[String] = []
	for p in str(cfg.get_value(section, "exclude_filter", "")).split(",", false):
		out.append(p.strip_edges())
	return out


# Godot matches each pattern against the res:// path and the path without it; `*` crosses folders.
func _is_excluded(res_path: String, patterns: Array[String]) -> bool:
	var rel := res_path.trim_prefix("res://")
	for p in patterns:
		if res_path.match(p) or rel.match(p):
			return true
	return false


func _load() -> ConfigFile:
	var cfg := ConfigFile.new()
	var err := cfg.load(PRESETS_PATH)
	if err != OK:
		_failed.append("cannot load %s (error %d)" % [PRESETS_PATH, err])
	return cfg


func _find_preset(cfg: ConfigFile, preset_name: String) -> String:
	for section: String in cfg.get_sections():
		if not section.ends_with(".options") and cfg.get_value(section, "name", "") == preset_name:
			return section
	return ""


func _expect(cfg: ConfigFile, section: String, key: String, expected: Variant) -> void:
	var actual: Variant = cfg.get_value(section, key) if cfg.has_section_key(section, key) else null
	if typeof(actual) != typeof(expected) or actual != expected:
		_failed.append("[%s] %s = %s, expected %s" % [section, key, actual, expected])


func _expect_exact(cfg: ConfigFile, section: String, expected: Dictionary) -> void:
	for key: String in expected:
		_expect(cfg, section, key, expected[key])
	for key: String in cfg.get_section_keys(section):
		if not expected.has(key):
			_failed.append("[%s] has an unexpected key %s" % [section, key])
