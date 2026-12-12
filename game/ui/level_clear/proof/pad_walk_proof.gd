extends Node3D
## Proof capture only (#1088): reaches a screen with joypad buttons alone, as a player would.
## `target`: &"upgrades" (pause card -> Upgrades -> a card in the second column) or &"level_clear"
## (card -> Upgrades -> B -> up to Next level).

const HudScene := preload("res://ui/hud/hud.tscn")
const LevelClearScene := preload("res://ui/level_clear/level_clear_screen.tscn")
const SKILLS_PATH := "user://pad_walk_proof_skills.cfg"

@export var target: StringName = &"upgrades"


func _ready() -> void:
	var node: Node = self
	while node != null:
		if node == self or node.name == &"ScreenshotRig":
			node.process_mode = Node.PROCESS_MODE_ALWAYS
		node = node.get_parent()
	# A proof run must never write to the player's own saves.
	Progress._shared = Progress.new("user://progress_proof.cfg")
	Progress.shared().reset()
	DirAccess.remove_absolute(SKILLS_PATH)
	Skills.save_path = SKILLS_PATH
	Skills._owned.clear()
	Skills._paid.clear()
	Skills.reopen()
	Skills.award(&"proof", 6)
	# Let the previous shot's screens leave first: they unpause the tree on their way out.
	await _wait()

	var hud: Node = HudScene.instantiate()
	hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(hud)
	await _wait()
	if target == &"upgrades":
		for button: JoyButton in [JOY_BUTTON_START, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A, JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT]:
			await _press(button)
		return
	var card: Node = LevelClearScene.instantiate()
	add_child(card)
	Events.level_completed.emit(&"level_1", 161.4)
	await _wait()
	for button: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_DPAD_UP]:
		await _press(button)


func _wait() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _press(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait()
