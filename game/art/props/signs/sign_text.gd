extends Label3D
## Looks its text up in SignTexts.TEXTS by key and sizes it to the board, in the game's stencil lettering.
## The only script a sign scene carries.

const FONT: Font = preload("res://ui/kit/fonts/stencil.ttf")
## The boards are painted for two lines at the scene's own font size; longer text shrinks to that height.
const BOARD_LINES := 2.0
const MIN_FONT_SIZE := 36

@export var text_key: String = ""


func _ready() -> void:
	var table: Dictionary = preload("res://art/props/signs/sign_texts.gd").TEXTS
	text = String(table.get(text_key, text_key))
	font = FONT
	var room: float = BOARD_LINES * FONT.get_height(font_size)
	while font_size > MIN_FONT_SIZE and not _fits(room):
		font_size -= 2


## Two lines' height, and no single word wider than the board.
func _fits(room: float) -> bool:
	if FONT.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size).y > room + 0.5:
		return false
	for word: String in text.split(" ", false):
		if FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
			return false
	return true
