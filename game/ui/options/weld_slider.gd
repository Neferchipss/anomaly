extends RefCounted
## Draws an `HSlider` as the kit's weld bar. The slider keeps its input, focus and signals; only its
## rail is hidden and a `WeldBar` behind it follows the value.


static func attach(slider: HSlider) -> WeldBar:
	for style: StringName in [&"slider", &"grabber_area", &"grabber_area_highlight"]:
		slider.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = PlateArt.CREAM
	focus.set_border_width_all(3)
	focus.set_expand_margin_all(4)
	slider.add_theme_stylebox_override(&"focus", focus)
	slider.add_theme_icon_override(&"grabber", _grabber(PlateArt.CREAM))
	slider.add_theme_icon_override(&"grabber_highlight", _grabber(PlateArt.HOT))

	var bar := WeldBar.new()
	bar.show_behind_parent = true
	bar.custom_minimum_size = Vector2.ZERO
	slider.add_child(bar, false, Node.INTERNAL_MODE_FRONT)
	bar.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	bar.offset_top = -7.0
	bar.offset_bottom = 7.0
	# `draw` also follows `set_value_no_signal`, which `value_changed` does not.
	var follow := func() -> void: bar.value = slider.ratio
	slider.draw.connect(follow)
	follow.call()
	return bar


static func _grabber(fill: Color) -> ImageTexture:
	var img: Image = Image.create(14, 26, false, Image.FORMAT_RGBA8)
	img.fill(PlateArt.INK)
	img.fill_rect(Rect2i(3, 3, 8, 20), fill)
	return ImageTexture.create_from_image(img)
