extends PanelContainer
## Satchels carried, as 3 slanted pips plus the number. Hidden until `satchels_changed`
## has arrived once (wired by hud.gd), and while the satchel is not owned (#1074).

const MAX_SATCHELS := 3

var _count: int = 0
var _announced: bool = false

@onready var _pips: Control = %SatchelPips
@onready var _count_label: Label = %SatchelCountLabel


func _ready() -> void:
	visible = false
	Events.tool_unlocked.connect(_on_tool_unlocked)


func set_count(count: int) -> void:
	_count = clampi(count, 0, MAX_SATCHELS)
	_count_label.text = str(_count)
	_pips.call("set_filled", _count, MAX_SATCHELS)
	_announced = true
	_refresh_visibility()


func get_count() -> int:
	return _count


func _on_tool_unlocked(tool: StringName) -> void:
	if tool == ToolUnlocks.SATCHEL:
		_refresh_visibility()


## `ToolUnlocks` sits under the Player, a sibling of the HUD: ask from the node in group `player`.
func _refresh_visibility() -> void:
	var player: Node = get_tree().get_first_node_in_group(&"player") if is_inside_tree() else null
	visible = _announced and ToolUnlocks.allows(player if player != null else self, ToolUnlocks.SATCHEL)
