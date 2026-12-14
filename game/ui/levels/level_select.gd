class_name LevelSelect
extends PanelContainer
## The level select (#2034): a header plate, one picture card per level (`LevelRowButton`s are added to
## `LevelsList` by the main menu, which owns the save and the launch) and a BACK plate. The scene is
## the whole look; the menu keeps every entry point (`open_levels`, the Level select button, cancel).

const THEME := preload("res://ui/kit/deadpump_theme.tres")
const LIST_PATH := ^"LevelsBody/LevelsMargin/LevelsList"
const BACK_PATH := ^"LevelsBody/LevelsFooter/LevelsBackButton"

var list: VBoxContainer
var back_button: Button


func _init() -> void:
	theme = THEME


func _enter_tree() -> void:
	list = get_node(LIST_PATH) as VBoxContainer
	back_button = get_node(BACK_PATH) as Button


## Makes `%LevelsList` and `%LevelsBackButton` resolve from `scene` (the menu that holds this one).
## Unique names belong to a scene's owner, and this scene's nodes are owned by it, not by the menu.
func publish_names(scene: Node) -> void:
	for node: Node in [get_node(LIST_PATH), get_node(BACK_PATH)]:
		node.owner = scene
		node.unique_name_in_owner = true


## The level cards, in level order.
func rows() -> Array[Node]:
	return list.get_children()
