extends Node3D
## #1092: every HUD element on screen at once, at its largest. `test_hud_layout.gd` calls `crowd()`;
## as a proof driver (spawned by `screenshot_rig`) it resizes the window and crowds the HUD it finds.

const ProgressScript := preload("res://player/progress.gd")
const PROGRESS_PATH := "user://proof_hud_layout.cfg"
## Longer than any caption written so far.
const CAPTION := "The wreck was never dead. It has been harvesting the wasteland for years, waiting for you."

## Window size for the still.
@export var window_size := Vector2i(1280, 720)


func _ready() -> void:
	get_window().size = window_size
	var hud: Node = get_tree().root.find_child("Hud", true, false)
	for child: Node in hud.get_children():
		if child is SkillPointPrompt:
			for old: Node in child.find_children("*", "PanelContainer", true, false):
				old.get_parent().remove_child(old)
				old.queue_free()
	var point := Node3D.new()
	add_child(point)
	var timer: SpeedrunTimer = hud.get_node("%SpeedrunTimer")
	# Shown directly: a proof run must not write the player's settings.
	timer.visible = true
	timer.elapsed_s = 72.4
	timer.splits.clear()
	crowd(hud, point)


static func crowd(hud: Node, point: Node3D) -> void:
	if FileAccess.file_exists(PROGRESS_PATH):
		DirAccess.remove_absolute(PROGRESS_PATH)
	# The full-screen item card replaces the small one in the game; this layout still measures it.
	var item_screen: Node = hud.get_node_or_null(^"ItemObtainedScreen")
	if item_screen != null:
		hud.remove_child(item_screen)
		item_screen.free()
	(hud.get_node("ToolGetCard") as ToolGetCard).progress = ProgressScript.new(PROGRESS_PATH)
	Events.weapon_mode_changed.emit(&"volley")
	Events.ammo_changed.emit(&"volley", 0, 200)
	Events.player_health_changed.emit(100.0, 100.0)
	Events.rage_ended.emit()
	Events.rage_changed.emit(100.0)
	Events.satchels_changed.emit(3)
	Events.grapple_target_changed.emit(point)
	Events.arena_started.emit(&"hud_layout_arena")
	Events.arena_cleared.emit(&"hud_layout_split")
	var phases: Array[int] = [6, 6, 6]
	Events.boss_started.emit(phases)
	# The boss fight hides the counter; show it anyway so its slot is proven free of the pips.
	(hud.get_node("%EnemyCounter") as Control).visible = true
	Events.tool_unlocked.emit(&"satchel")
	Events.skill_point_awarded.emit(&"arena:hud_layout_a", 2)
	Events.skill_point_awarded.emit(&"level:hud_layout_b", 1)
	# Points earned mid-fight wait for the clear (#1702); show them now so they share the screen with the rest.
	Events.skills_open_changed.emit(true)
	(hud.get_node("StoryCaptions") as StoryCaptions)._enqueue("hud_layout_beat", CAPTION)
