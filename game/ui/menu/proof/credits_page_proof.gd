extends Node3D
## Proof for #2220: the real credits screen, scrolled to one page of its list.

@export var page: int = 0


func _ready() -> void:
	var screen: CreditsScreen = preload("res://ui/menu/credits_screen.tscn").instantiate() as CreditsScreen
	add_child(screen)
	screen.open()
	await get_tree().process_frame
	await get_tree().process_frame
	screen.scroll_by(page * screen.get_scroll().get_v_scroll_bar().page)
