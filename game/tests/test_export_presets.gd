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
	"exclude_filter": "tests/*,tools/*,*/dev/*,*/proof/*,proof_out/*,*_viewer*.tscn,shaders/test/*,art/enemies/brute/brute.glb",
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
	_expect(cfg, section, "export_path", "../build/windows/Anomaly.exe")
	var options := section + ".options"
	_expect(cfg, options, "binary_format/architecture", "x86_64")
	_expect(cfg, options, "binary_format/embed_pck", true)
	_expect(cfg, options, "vram_texture_compression/for_desktop", true)
	_expect(cfg, options, "texture_format/s3tc_bptc", true)
	_expect(cfg, options, "codesign/enable", false)
	_expect(cfg, options, "application/product_name", "Anomaly")
	_expect(cfg, options, "application/icon", "res://icon.svg")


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
