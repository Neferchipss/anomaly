extends Node3D
## Proof capture and interactive sandbox scene for `res://ui/crosshair/crosshair.tscn`.
## Press 1/2/3 for modes, LMB to fire, and J/K/L/U to simulate wall/body/weakpoint/kill hits.

var _mode: StringName = &"pistol"

@onready var _caption_label: Label = %CaptionLabel


func _ready() -> void:
	Events.weapon_mode_changed.connect(_on_weapon_mode_changed)
	Events.weapon_mode_changed.emit(&"pistol")


func _exit_tree() -> void:
	if Events.weapon_mode_changed.is_connected(_on_weapon_mode_changed):
		Events.weapon_mode_changed.disconnect(_on_weapon_mode_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"mode_pistol"):
		Events.weapon_mode_changed.emit(&"pistol")
		set_caption("PISTOL · PRECISION")
	elif event.is_action_pressed(&"mode_rifle"):
		Events.weapon_mode_changed.emit(&"rifle")
		set_caption("RIFLE · DYNAMIC CROSS")
	elif event.is_action_pressed(&"mode_volley"):
		Events.weapon_mode_changed.emit(&"volley")
		set_caption("VOLLEY · SPREAD BRACKET")
	elif event.is_action_pressed(&"fire"):
		Events.weapon_fired.emit(_mode, Vector3.ZERO, Vector3.FORWARD)
	elif event is InputEventKey and event.pressed and not event.echo:
		var key_ev: InputEventKey = event as InputEventKey
		match key_ev.keycode:
			KEY_J:
				Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 0.0, false, false)
				set_caption("WALL HIT · NO MARKER")
			KEY_K:
				Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 30.0, false, false)
				set_caption("HIT · BODY")
			KEY_L:
				Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 75.0, true, false)
				set_caption("HIT · WEAKPOINT")
			KEY_U:
				Events.enemy_killed.emit(null, true)
				set_caption("KILL CONFIRM")


func set_caption(text: String) -> void:
	if _caption_label == null:
		return
	_caption_label.text = text
	_caption_label.visible = not text.is_empty()


func _on_weapon_mode_changed(mode: StringName) -> void:
	_mode = mode
