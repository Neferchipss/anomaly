extends Control
## Test stand-in for the Upgrades screen: hidden until open(), emits closed.

signal closed


func _ready() -> void:
	visible = false


func open() -> void:
	visible = true
