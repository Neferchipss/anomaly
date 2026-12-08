extends PanelContainer
## Satchels carried, as 3 slanted pips plus the number. Hidden until `satchels_changed`
## has arrived once (wired by hud.gd).

const MAX_SATCHELS := 3

var _count: int = 0

@onready var _pips: Control = %SatchelPips
@onready var _count_label: Label = %SatchelCountLabel


func _ready() -> void:
	visible = false


func set_count(count: int) -> void:
	_count = clampi(count, 0, MAX_SATCHELS)
	_count_label.text = str(_count)
	_pips.call("set_filled", _count, MAX_SATCHELS)
	visible = true


func get_count() -> int:
	return _count
