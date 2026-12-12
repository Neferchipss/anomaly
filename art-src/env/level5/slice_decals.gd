extends SceneTree
## Slices l5_decals.png (4x4 RGBA grid) into 16 cropped decals and measures the pipes_machinery bands.
## Run:  godot --headless --path game -s ../art-src/env/level5/slice_decals.gd
## Writes game/art/env/level5/textures/decals/decal_<name>.png (cropped to the alpha bounding box + 4 px).

const NAMES := [
	"smoke_a", "smoke_b", "smoke_c", "oil_pool",
	"oil_splat", "oil_drip", "burst_scorch", "flame_streak",
	"bullets_wide", "bullets_ring", "chevron_triple", "chevron_double",
	"hazard_ring", "rust_patch", "scorch_streak", "crack_web",
]
const BANDS := {"machine": [8, 232], "conduit": [280, 385], "bundle": [430, 500], "crate": [845, 1015]}


func _lin(c: float) -> float:
	return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)


func _init() -> void:
	var root := ProjectSettings.globalize_path("res://").path_join("../")
	var img := Image.load_from_file(root.path_join("art-src/env/level5/textures/l5_decals.png"))
	img.convert(Image.FORMAT_RGBA8)
	var cell := img.get_width() / 4
	var out := root.path_join("game/art/env/level5/textures/decals")
	DirAccess.make_dir_recursive_absolute(out)
	var amin := 255
	var amax := 0
	for i in 16:
		var cx := (i % 4) * cell
		var cy := (i / 4) * cell
		var x0 := cell
		var y0 := cell
		var x1 := -1
		var y1 := -1
		for y in cell:
			for x in cell:
				var a := int(img.get_pixel(cx + x, cy + y).a * 255.0)
				amin = mini(amin, a)
				amax = maxi(amax, a)
				if a >= 16:
					x0 = mini(x0, x)
					y0 = mini(y0, y)
					x1 = maxi(x1, x)
					y1 = maxi(y1, y)
		print("cell %d %s bbox %d,%d-%d,%d (cell %d)" % [i, NAMES[i], x0, y0, x1, y1, cell])
		if x1 < 0:
			continue
		var pad := 4
		x0 = maxi(x0 - pad, 0)
		y0 = maxi(y0 - pad, 0)
		x1 = mini(x1 + pad, cell - 1)
		y1 = mini(y1 + pad, cell - 1)
		var crop := img.get_region(Rect2i(cx + x0, cy + y0, x1 - x0 + 1, y1 - y0 + 1))
		crop.save_png(out.path_join("decal_%s.png" % NAMES[i]))
	print("alpha min %d max %d" % [amin, amax])
	var sheet := Image.load_from_file(root.path_join("art-src/env/level5/textures/l5_trim_pipes_machinery.png"))
	sheet.convert(Image.FORMAT_RGB8)
	var s := sheet.get_height() / 1024.0
	for b: String in BANDS:
		var r: Array = BANDS[b]
		var sum := Vector3.ZERO
		var n := 0
		for y in range(int(r[0] * s), int(r[1] * s), 2):
			for x in range(0, sheet.get_width(), 2):
				var c := sheet.get_pixel(x, y)
				sum += Vector3(_lin(c.r), _lin(c.g), _lin(c.b))
				n += 1
		sum /= float(n)
		print("band %s Vector3(%.4f, %.4f, %.4f)" % [b, sum.x, sum.y, sum.z])
	quit()
