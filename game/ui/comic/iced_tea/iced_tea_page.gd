extends RefCounted
## The iced tea comic (#2234): the hand and four fingers, the lettering, then four glasses in a row.

## Panel index of the first glass: from here each panel is one glass landing.
const FIRST_GLASS := 3


static func build() -> ComicScript:
	var cut := ComicPanel.Transition.SMASH_CUT
	var next := ComicPanel.Transition.PANEL_BREAK
	var script := ComicScript.new()
	script.pages = [
		_page(ComicPage.Background.PAPER, [
			_panel("res://ui/comic/iced_tea/hand.tscn", Rect2(50, 50, 1100, 980), 0.8, next),
			_panel("res://ui/comic/iced_tea/fingers.tscn", Rect2(1180, 50, 690, 980), 0.9, cut),
		]),
		_page(ComicPage.Background.BLACK, [_panel("res://ui/comic/iced_tea/words.tscn", Rect2(40, 40, 1840, 1000), 1.4, cut)]),
		_page(ComicPage.Background.PAPER, [
			_panel("res://ui/comic/iced_tea/glass1.tscn", Rect2(40, 220, 420, 640), 0.45, next),
			_panel("res://ui/comic/iced_tea/glass2.tscn", Rect2(480, 160, 440, 760), 0.45, next),
			_panel("res://ui/comic/iced_tea/glass3.tscn", Rect2(940, 100, 460, 880), 0.45, next),
			_panel("res://ui/comic/iced_tea/glass4.tscn", Rect2(1420, 30, 470, 1020), 0.85, next),
		]),
	]
	return script


static func _page(background: ComicPage.Background, panels: Array) -> ComicPage:
	var page := ComicPage.new()
	page.background = background
	page.panels.assign(panels)
	return page


static func _panel(scene_path: String, box: Rect2, seconds: float, leads: ComicPanel.Transition) -> ComicPanel:
	var panel := ComicPanel.new()
	panel.scene_path = scene_path
	panel.outline = PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end,
			Vector2(box.position.x, box.end.y)])
	panel.length = seconds
	panel.transition = leads
	return panel
