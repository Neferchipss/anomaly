class_name AmmoPanel
extends PanelContainer
## The bottom-right ammo panel (concept slide 06): the silhouette of the gun mode you hold,
## a three-slot mode marker (pistol / rifle / volley) and the glyph of the switch button.
## The counts and the mode word are plain labels that `hud.gd` fills in.
## Silhouettes are renders of the in-game Multi-F model (`icons/render_icons.gd`).

const ICONS: Dictionary[StringName, Texture2D] = {
	&"pistol": preload("res://ui/hud/icons/gun_pistol.png"),
	&"rifle": preload("res://ui/hud/icons/gun_rifle.png"),
	&"volley": preload("res://ui/hud/icons/gun_volley.png"),
}
const SLOT_ORDER: Array[StringName] = [&"pistol", &"rifle", &"volley"]
const BONE := Color("f4ecdf")
const INK := Color("141012")
const LOCKED_ALPHA := 0.3

var _mode: StringName = &""
var _gamepad: bool = false
var _volley_unlocked: bool = true

@onready var _icon: TextureRect = %GunIcon
@onready var _glyph: Label = %SwitchGlyph
@onready var _slots: Dictionary[StringName, Panel] = {
	&"pistol": %SlotPistol,
	&"rifle": %SlotRifle,
	&"volley": %SlotVolley,
}


func _ready() -> void:
	HudPlate.behind(self, &"steel", Vector4(24, 10, 24, 10), true, 1)
	_volley_unlocked = ToolUnlocks.allows(self, ToolUnlocks.VOLLEY)
	Events.tool_unlocked.connect(_on_tool_unlocked)
	_apply()
	# the level sets its start kit after the HUD is ready, so look again once that has run
	_refresh_unlocks.call_deferred()


func set_mode(mode: StringName) -> void:
	_mode = mode
	_apply()


func set_gamepad(gamepad: bool) -> void:
	_gamepad = gamepad
	_apply()


## The mode whose silhouette is showing (`&""` before any mode is announced).
func icon_mode() -> StringName:
	for id: StringName in ICONS:
		if _icon.texture == ICONS[id]:
			return id
	return &""


func slot_filled(id: StringName) -> bool:
	var box := _slots[id].get_theme_stylebox(&"panel") as StyleBoxFlat
	return box.bg_color.is_equal_approx(BONE)


func slot_dimmed(id: StringName) -> bool:
	return _slots[id].modulate.a < 0.9


func glyph_text() -> String:
	return _glyph.text


func _on_tool_unlocked(tool: StringName) -> void:
	if tool == ToolUnlocks.VOLLEY:
		_refresh_unlocks()


## `ToolUnlocks` sits under the Player, a sibling of the HUD, so walking up from the panel misses
## it: ask from the node in group `player`, and fall back to the panel's own lookup without one.
func _refresh_unlocks() -> void:
	if not is_inside_tree():
		return
	var player: Node = get_tree().get_first_node_in_group(&"player")
	_volley_unlocked = ToolUnlocks.allows(player if player != null else self, ToolUnlocks.VOLLEY)
	_apply()


func _apply() -> void:
	_icon.texture = ICONS.get(_mode)
	_glyph.text = InputGlyphs.get_action_label(&"mode_next", _gamepad)
	for id: StringName in SLOT_ORDER:
		var box := StyleBoxFlat.new()
		box.bg_color = BONE if id == _mode else INK
		box.border_color = BONE
		box.set_border_width_all(2)
		box.skew = Vector2(0.4, 0.0)
		_slots[id].add_theme_stylebox_override(&"panel", box)
		_slots[id].modulate.a = LOCKED_ALPHA if id == &"volley" and not _volley_unlocked else 1.0
