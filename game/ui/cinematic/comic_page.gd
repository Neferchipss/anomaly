class_name ComicPage
extends Resource
## One comic page: its panels are read in array order.

enum Background { PAPER, BLACK }

@export var background: Background = Background.PAPER
@export var panels: Array[ComicPanel] = []
