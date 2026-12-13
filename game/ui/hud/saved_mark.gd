extends Label
## HUD "SAVED" mark (#1952): shows for a moment each time a slot is written (autosave or SAVE GAME).

## Seconds the mark stays, fade included.
@export var show_seconds: float = 1.5
## Seconds of fading at the end.
@export var fade_seconds: float = 0.4

## The save slots it listens to. Left null it is the `SaveSlots` autoload. Tests set their own.
var save_slots: Node = null

var _left: float = 0.0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if save_slots == null:
		save_slots = get_node_or_null(^"/root/SaveSlots")
	if save_slots != null and save_slots.has_signal(&"saved"):
		save_slots.connect(&"saved", _on_saved)


func _exit_tree() -> void:
	if save_slots != null and save_slots.is_connected(&"saved", _on_saved):
		save_slots.disconnect(&"saved", _on_saved)


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left = maxf(_left - delta, 0.0)
	modulate.a = clampf(_left / maxf(fade_seconds, 0.01), 0.0, 1.0)
	if _left <= 0.0:
		visible = false


func is_showing() -> bool:
	return visible and _left > 0.0


func _on_saved(_slot: int) -> void:
	_left = show_seconds
	modulate.a = 1.0
	visible = true
