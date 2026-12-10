extends Label3D
## Looks its text up in SignTexts.TEXTS by key. The only script a sign scene carries.

@export var text_key: String = ""


func _ready() -> void:
	var table: Dictionary = preload("res://art/props/signs/sign_texts.gd").TEXTS
	text = String(table.get(text_key, text_key))
