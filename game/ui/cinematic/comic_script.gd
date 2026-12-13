class_name ComicScript
extends Resource
## A whole 3D comic: pages of panels, played by `ComicPlayer`.

@export var pages: Array[ComicPage] = []


## All panels in reading order.
func panels() -> Array[ComicPanel]:
	var all: Array[ComicPanel] = []
	for page: ComicPage in pages:
		all.append_array(page.panels)
	return all


## Index of the page holding panel `panel_index` of `panels()`, or -1.
func page_of(panel_index: int) -> int:
	var seen: int = 0
	for i: int in pages.size():
		seen += pages[i].panels.size()
		if panel_index < seen:
			return i
	return -1


func total_duration() -> float:
	var total: float = 0.0
	for panel: ComicPanel in panels():
		total += panel.duration()
	return total
