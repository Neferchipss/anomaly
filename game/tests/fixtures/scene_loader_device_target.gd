extends Node
## #1951: a level-like scene with its own device tracker that watches it on ready, as the pause,
## death and level-clear screens do.

var device_at_ready: Node = null
var refreshes: int = 0


func _ready() -> void:
	device_at_ready = InputGlyphs.input_device(get_tree())
	InputGlyphs.watch(self, _refresh)


func _refresh() -> void:
	refreshes += 1
