extends RefCounted
## #2078: the DEADPUMP icon is what the game, window and exe use, and the start-up shows no Godot logo.

const ICO := "res://icon.ico"
const SIZES: Array[int] = [16, 24, 32, 48, 64, 128, 256]
const AMBER := Color("ffb21f")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_window_and_taskbar_use_the_ico() -> void:
	var native := str(ProjectSettings.get_setting("application/config/windows_native_icon", ""))
	if native != ICO:
		fail("windows_native_icon is '%s', expected %s" % [native, ICO])


func test_the_exe_uses_the_ico_and_ships_it() -> void:
	var cfg := ConfigFile.new()
	cfg.load("res://export_presets.cfg")
	if cfg.get_value("preset.1.options", "application/icon", "") != ICO:
		fail("the Windows preset icon is not %s" % ICO)
	if not str(cfg.get_value("preset.1", "include_filter", "")).contains("icon.ico"):
		fail("icon.ico is not packed, so the window could not load it")


func test_no_godot_logo_at_start_up() -> void:
	if ProjectSettings.get_setting("application/boot_splash/show_image", true):
		fail("the boot splash still shows an image")
	var bg: Color = ProjectSettings.get_setting("application/boot_splash/bg_color", Color.GRAY)
	if bg != Color.BLACK:
		fail("the boot splash is not black: %s" % bg)


func test_the_master_icon_is_1024_px() -> void:
	var image := Image.new()
	image.load_svg_from_string(FileAccess.get_file_as_string("res://icon.svg"))
	if image.get_width() != 1024 or image.get_height() != 1024:
		fail("icon.svg is %dx%d, expected 1024x1024" % [image.get_width(), image.get_height()])


func test_the_ico_holds_every_size_with_an_amber_core() -> void:
	var images := _read_ico()
	for size: int in SIZES:
		if not images.has(size):
			fail("icon.ico has no %d px image" % size)
			continue
		var image: Image = images[size]
		var centre := image.get_pixel(size / 2, int(size * 0.55))
		if absf(centre.r - AMBER.r) > 0.02 or absf(centre.g - AMBER.g) > 0.02 or absf(centre.b - AMBER.b) > 0.02:
			fail("%d px: the middle is #%s, not the amber core" % [size, centre.to_html(false)])
		if image.get_pixel(0, 0).a > 0.1:
			fail("%d px: the corner outside the plate is not transparent" % size)


## size -> Image. Entries are PNG or a 32 bit BMP without its file header.
func _read_ico() -> Dictionary:
	var out: Dictionary = {}
	var data := FileAccess.get_file_as_bytes(ICO)
	if data.size() < 6:
		return out
	for i: int in data.decode_u16(4):
		var entry := 6 + 16 * i
		var size := data[entry] if data[entry] > 0 else 256
		var blob := data.slice(data.decode_u32(entry + 12), data.decode_u32(entry + 12) + data.decode_u32(entry + 8))
		var image := Image.new()
		if blob[0] == 0x89:
			image.load_png_from_buffer(blob)
		else:
			# Bottom-up BGRA rows after the 40 byte header.
			var rgba := PackedByteArray()
			rgba.resize(size * size * 4)
			for y: int in size:
				for x: int in size:
					var from := 40 + ((size - 1 - y) * size + x) * 4
					var to := (y * size + x) * 4
					rgba[to] = blob[from + 2]
					rgba[to + 1] = blob[from + 1]
					rgba[to + 2] = blob[from]
					rgba[to + 3] = blob[from + 3]
			image = Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, rgba)
		out[size] = image
	return out
