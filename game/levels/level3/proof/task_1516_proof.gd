extends Node3D
## Proof-only (#1516): the assembled Level 3, locked for the first shots; a shot with fov 69 wins the Yard and
## shoots the padlock so the same views show the way back open. Not part of the game.


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var gate: L3Shortcut = find_child("ShortcutYard", true, false) as L3Shortcut
	if cam == null or gate == null or gate.is_open or not is_equal_approx(cam.fov, 69.0):
		return
	gate.open()
	Events.arena_cleared.emit(&"l4_a2_killing_yard")
