extends "res://player/player.gd"
## The demo's player: the real one, except that it does not grab the mouse as it spawns. Capturing
## it, even for one frame before the menu takes it back, warps the pointer to the middle of the
## window, and a demo is built again on every hover (#2298).


## `Player._ready` without the capture. Keep the two in step.
func _ready() -> void:
	ProgressScript.shared()
	_camera.position.y = Tune.data.player_eye_height_m
	_camera.fov = Tune.data.player_fov_deg
	Events.grapple_started.connect(_on_grapple_started)
	Events.player_respawned.connect(_clear_air)
	Events.player_respawned.connect(func() -> void: _last_floor_y = global_position.y)
	Events.hit_landed.connect(_on_hit_landed)
