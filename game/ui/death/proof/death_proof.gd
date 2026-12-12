extends Node3D
## Proof capture only: test arena + HUD at 0 HP with the real DeathScreen opened
## via `Events.player_died` (contract `restart`).

@export var mode: StringName = &"rifle"
@export var in_mag: int = 14
@export var reserve: int = 120
@export var rage: float = 65.0


func _ready() -> void:
	# ScreenshotRig is pausable by default; keep it ticking while SceneTree is paused by DeathScreen.
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.name == "ScreenshotRig":
		parent_node.process_mode = Node.PROCESS_MODE_ALWAYS
	Events.weapon_mode_changed.emit(mode)
	Events.ammo_changed.emit(mode, in_mag, reserve)
	Events.player_health_changed.emit(0.0, 100.0)
	Events.rage_changed.emit(rage)
	_trigger_death.call_deferred()


func _trigger_death() -> void:
	Events.player_died.emit()
	_add_ps_hint()


## Task 839 proof: under the keyboard hint, show what a PlayStation pad would read.
func _add_ps_hint() -> void:
	var hint: Label = get_node("DeathScreen").get_node("%HintLabel") as Label
	var ps: Label = hint.duplicate() as Label
	ps.unique_name_in_owner = false
	ps.text = "PLAYSTATION PAD:  " + InputGlyphs.menu_hint(true, "PS5 Controller")
	hint.get_parent().add_child(ps)
