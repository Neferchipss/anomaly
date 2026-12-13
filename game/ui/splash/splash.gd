extends CanvasLayer
## The launch splash: ends after its `Hold` timer, or at once on any key, click or pad button.
## Everything is swallowed while it is up, so nothing reaches the title underneath.

signal finished

var _done: bool = false


func _ready() -> void:
	($Hold as Timer).timeout.connect(finish)


func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	var press: bool = event is InputEventKey or event is InputEventMouseButton \
			or event is InputEventJoypadButton
	if press and event.is_pressed() and not event.is_echo():
		finish()


func finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	queue_free()
