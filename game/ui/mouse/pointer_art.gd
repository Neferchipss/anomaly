extends RefCounted
## Our own pointer (#2257): a chunky inked scrap-metal arrow, and a gauntlet hand for things that can
## be clicked. Drawn here as SVG on a 32 px grid and rasterised at the size the window asks for, so it
## is sharp at every resolution. No image files to resample.

const GRID := 32.0
## Where each pointer points, on the grid (the outer edge of the ink).
const ARROW_TIP := Vector2(1.6, 1.0)
const HAND_TIP := Vector2(12, 2.2)

const ARROW := """<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">
<path d="M3 3 L27 17 L17.5 18.5 L23 27.5 L17 30.5 L11.5 21.5 L4.5 27 Z" fill="#f5e6cc" stroke="#14101a" stroke-width="2.6" stroke-linejoin="miter"/>
<path d="M6.5 9 L20.5 17 L14.5 18 L20 27 L18 28 L12 18.5 L7.5 22 Z" fill="#8c2f4b"/>
<circle cx="9.6" cy="14.2" r="2" fill="#f5e6cc" stroke="#14101a" stroke-width="1.2"/>
</svg>"""

const HAND := """<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">
<path d="M9.5 3.5 L14.5 3.5 L14.5 13 L19 13 L19.5 14.5 L23.5 14.5 L24 16 L28 17 L27.5 23 L24.5 27 L24.5 30.5 L12.5 30.5 L11.5 26 L4.5 19.5 L5.5 15.5 L9.5 17 Z" fill="#f5e6cc" stroke="#14101a" stroke-width="2.6" stroke-linejoin="round"/>
<path d="M13 24 L25.5 24 L23.5 26.5 L23.5 29 L13.8 29 Z" fill="#8c2f4b"/>
<path d="M10.8 5 L13.2 5 L13.2 9 L10.8 9 Z" fill="#d55879"/>
<path d="M14.5 14 L14.5 19 M19.2 15 L19.2 19 M23.7 16.5 L23.7 19.5" stroke="#14101a" stroke-width="1.4" fill="none"/>
<circle cx="18.5" cy="26.5" r="1.4" fill="#f5e6cc"/>
</svg>"""


## Pointer size in screen pixels for a window this tall: 32 at 720p, 48 at 1080p, 96 at 4K.
static func size_for(window_height: int) -> int:
	return clampi(roundi(GRID * window_height / 720.0), 32, 128)


static func image(svg: String, px: int) -> Image:
	var picture := Image.new()
	picture.load_svg_from_string(svg, px / GRID)
	return picture


static func hotspot(tip: Vector2, px: int) -> Vector2:
	return (tip * (px / GRID)).floor()


static func install(px: int) -> void:
	Input.set_custom_mouse_cursor(image(ARROW, px), Input.CURSOR_ARROW, hotspot(ARROW_TIP, px))
	Input.set_custom_mouse_cursor(image(HAND, px), Input.CURSOR_POINTING_HAND, hotspot(HAND_TIP, px))
