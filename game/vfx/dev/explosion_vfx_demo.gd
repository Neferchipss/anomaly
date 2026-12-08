extends Node3D
## Dev showcase for `ExplosionVfx` in `test_arena.tscn`.
##
## Live interactive & clip triggers:
##   - `mode_pistol` (1): live 3.0 m (left) + 5.0 m (right) blasts for radius comparison
##   - `mode_rifle`  (2): live 5.0 m satchel blast at arena centre (1.0x gameplay speed)
##   - `mode_volley` (3): live 5.0 m satchel blast at 25% slow-motion (`Engine.time_scale = 0.25`)
##   - `reload`      (R): clear active blasts and restore 1.0x time scale
##
## Deterministic still-keyframe triggers (used by `screenshot_rig.tscn`):
##   - `parry` : 5.0 m blast frozen at peak (`t = 0.16 s`) — fireball + shock ring + debris
##   - `jump`  : 5.0 m blast frozen at halftone dissolve (`t = 0.48 s`) — 45-deg halftone smoke erosion
##   - `dash`  : 3.0 m (left) vs 5.0 m (right) frozen at `t = 0.16 s` — radius scaling comparison
##   - `rage`  : 5.0 m blast frozen at peak (`t = 0.16 s`) — 20 m readability check

const ExplosionVfxScript := preload("res://vfx/explosion/explosion_vfx.gd")
const COMIC_COMPOSITOR := preload("res://shaders/comic/comic_compositor.tres")

const CENTER_BLAST_POS := Vector3(0.0, 0.22, -2.0)
const LEFT_SMALL_POS := Vector3(-3.8, 0.22, 4.5)
const RIGHT_LARGE_POS := Vector3(3.8, 0.22, 4.5)

var _prev_state: Dictionary = {}
var _status_title: String = "COMIC EXPLOSION DEMO — [1] 3m vs 5m  [2] 5m SATCHEL (1x)  [3] 5m SATCHEL (25% SLOW-MO)"

@onready var _explosion_vfx: ExplosionVfxScript = $ExplosionVfx
@onready var _hud_label: Label = %Readout


func _ready() -> void:
	# Enable Anomaly's FMF2 comic outline compositor on TestArena's WorldEnvironment.
	var env_node: Node = get_node_or_null("TestArena/WorldEnvironment")
	if env_node is WorldEnvironment:
		(env_node as WorldEnvironment).compositor = COMIC_COMPOSITOR
	_update_hud()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _physics_process(_delta: float) -> void:
	_poll_triggers()
	_update_hud()


func _just_triggered(action: StringName) -> bool:
	var now: bool = Input.is_action_pressed(action)
	var prev: bool = bool(_prev_state.get(action, false))
	_prev_state[action] = now
	return now and not prev


func _step_and_freeze(steps_60hz: int) -> void:
	for _i: int in range(steps_60hz):
		_explosion_vfx._process(1.0 / 60.0)
	_explosion_vfx.set_process(false)


func _poll_triggers() -> void:
	if _just_triggered(&"reload"):
		Engine.time_scale = 1.0
		_explosion_vfx.clear_all()
		_status_title = "CLEARED — READY"

	if _just_triggered(&"mode_pistol"):
		Engine.time_scale = 1.0
		_explosion_vfx.clear_all()
		Events.explosion.emit(LEFT_SMALL_POS, 3.0, 14.0, self)
		Events.explosion.emit(RIGHT_LARGE_POS, 5.0, 22.0, self)
		_status_title = "RADIUS SCALING — 3.0 m (LEFT) vs 5.0 m SATCHEL (RIGHT)"

	if _just_triggered(&"mode_rifle"):
		Engine.time_scale = 1.0
		_explosion_vfx.clear_all()
		Events.explosion.emit(CENTER_BLAST_POS, 5.0, 22.0, self)
		_status_title = "SATCHEL BLAST (r = 5.0 m) — 1.0x GAMEPLAY SPEED (GONE <= 0.8 s)"

	if _just_triggered(&"mode_volley"):
		Engine.time_scale = 0.25
		_explosion_vfx.clear_all()
		Events.explosion.emit(CENTER_BLAST_POS, 5.0, 22.0, self)
		_status_title = "SATCHEL BLAST (r = 5.0 m) — 25% SLOW-MOTION BREAKDOWN"

	if _just_triggered(&"parry"):
		Engine.time_scale = 1.0
		_explosion_vfx.clear_all()
		Events.explosion.emit(CENTER_BLAST_POS, 5.0, 22.0, self)
		_step_and_freeze(10)
		_status_title = "SATCHEL BLAST PEAK (t = 0.16 s) — FIREBALL + SHOCK RING + DEBRIS"

	if _just_triggered(&"jump"):
		Engine.time_scale = 1.0
		_explosion_vfx.clear_all()
		Events.explosion.emit(CENTER_BLAST_POS, 5.0, 22.0, self)
		_step_and_freeze(29)
		_status_title = "SATCHEL BLAST DISSOLVE (t = 0.48 s) — 45-DEG HALFTONE EROSION"

	if _just_triggered(&"dash"):
		Engine.time_scale = 1.0
		_explosion_vfx.clear_all()
		Events.explosion.emit(LEFT_SMALL_POS, 3.0, 14.0, self)
		Events.explosion.emit(RIGHT_LARGE_POS, 5.0, 22.0, self)
		_step_and_freeze(10)
		_status_title = "RADIUS SCALING (t = 0.16 s) — 3.0 m (LEFT) vs 5.0 m SATCHEL (RIGHT)"

	if _just_triggered(&"rage"):
		Engine.time_scale = 1.0
		_explosion_vfx.clear_all()
		Events.explosion.emit(CENTER_BLAST_POS, 5.0, 22.0, self)
		_step_and_freeze(10)
		_status_title = "20 m READABILITY CHECK (t = 0.16 s) — 5.0 m SATCHEL BLAST"


func _update_hud() -> void:
	if _hud_label == null:
		return
	_hud_label.text = "%s\nACTIVE BLASTS: %d  |  LOBES: %d  |  RINGS: %d  |  DEBRIS: %d  |  EMBERS: %d" % [
		_status_title,
		_explosion_vfx.get_active_explosion_count(),
		_explosion_vfx.get_active_fireball_lobe_count(),
		_explosion_vfx.get_active_ring_count(),
		_explosion_vfx.get_active_debris_count(),
		_explosion_vfx.get_active_ember_count(),
	]
