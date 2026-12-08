extends Node3D
## Dev showcase for comic gore VFX on the dev range `TargetDummy` inside `test_arena.tscn`.
##
## Automated proof triggers (for `screenshot_rig.tscn` `input_hold`):
##   - `mode_pistol`: body crimson ink-splat burst (left dummy) + weakpoint amber burst (right dummy)
##   - `mode_rifle`: kill decals stamped onto floor + backdrop wall behind the dev range dummy
##   - `mode_volley`: big weakpoint/high-damage kill bursting 4-8 chunky ink-outlined 3D gibs mid-air
##   - `parry`: `Tune.data.gore_enabled = false` verification (same hits/kills spawn nothing)

const GoreVfxScript := preload("res://vfx/gore/gore_vfx.gd")

var _rig_mode: StringName = &""
var _rig_ticks: int = 0
var _hero_fired: bool = false
var _ticks_this_render: int = 0
var _last_render_ticks: int = 1
var _orig_gore_enabled: bool = true

@onready var _dummy_left: StaticBody3D = $TargetDummyLeft
@onready var _dummy_right: StaticBody3D = $TargetDummyRight
@onready var _gore: GoreVfxScript = $GoreVfx
@onready var _hud_label: Label = %Readout


func _ready() -> void:
	_orig_gore_enabled = Tune.data.gore_enabled
	if get_parent() != get_tree().root:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_hud("COMIC GORE DEMO")


func _exit_tree() -> void:
	Tune.data.gore_enabled = _orig_gore_enabled


func _process(_delta: float) -> void:
	var batch: int = maxi(_ticks_this_render, 0)
	if batch > 0:
		_last_render_ticks = batch
		_ticks_this_render = 0

	if get_parent() != get_tree().root and not _hero_fired and _rig_mode == &"splat":
		var lead: int = clampi(_last_render_ticks, 2, 8)
		if _rig_ticks >= maxi(10, 40 - lead):
			_hero_fired = true
			_fire_splat_showcase()


func _physics_process(_delta: float) -> void:
	_ticks_this_render += 1
	if get_parent() != get_tree().root:
		_step_rig_triggers()


func _step_rig_triggers() -> void:
	if Input.is_action_pressed(&"mode_pistol"):
		if _rig_mode != &"splat":
			_rig_mode = &"splat"
			_rig_ticks = 0
			_hero_fired = false
			Tune.data.gore_enabled = true
			_gore.clear_all()
			_dummy_left.visible = true
			_dummy_right.visible = true
			_update_hud("INK-SPLAT BURSTS — BODY CRIMSON (LEFT) vs WEAKPOINT AMBER (RIGHT)")
		_rig_ticks += 1
		return

	if Input.is_action_pressed(&"mode_rifle"):
		if _rig_mode != &"decal":
			_rig_mode = &"decal"
			_rig_ticks = 0
			_hero_fired = false
			Tune.data.gore_enabled = true
			_gore.clear_all()
			_dummy_left.visible = true
			_dummy_right.visible = true
			_trigger_decal_showcase()
			_update_hud("KILL INK-SPLAT DECALS — FLOOR & WALL PROJECTION (POOLED DECAL NODES)")
		_rig_ticks += 1
		return

	if Input.is_action_pressed(&"mode_volley"):
		if _rig_mode != &"gibs":
			_rig_mode = &"gibs"
			_rig_ticks = 0
			_hero_fired = false
			Tune.data.gore_enabled = true
			_gore.clear_all()
			_dummy_left.visible = true
			_dummy_right.visible = true
			_update_hud("BIG-KILL GIB BURST — CHUNKY INK-OUTLINED PHYSICS GIBS + DECALS")
		_rig_ticks += 1
		# Trigger big kills 9 physics ticks (~150 ms) before settle=40 so gibs arc dramatically mid-air.
		if not _hero_fired and _rig_ticks >= 31:
			_hero_fired = true
			_trigger_gib_showcase()
		return

	if Input.is_action_pressed(&"parry"):
		if _rig_mode != &"gore_off":
			_rig_mode = &"gore_off"
			_rig_ticks = 0
			_hero_fired = false
			_gore.clear_all()
			Tune.data.gore_enabled = false
			_dummy_left.visible = true
			_dummy_right.visible = true
			# Emit identical hits and kills; nothing should appear.
			_fire_splat_showcase()
			_trigger_gib_showcase()
			_update_hud("GORE TOGGLE OFF (gore_enabled = false) — ZERO SPLATS, DECALS OR GIBS")
		_rig_ticks += 1
		return

	_rig_mode = &""


func _fire_splat_showcase() -> void:
	# Left dummy: body hit crimson ink-splat burst.
	var left_pt: Vector3 = _dummy_left.global_position + Vector3(0.0, 1.35, 0.22)
	Events.hit_landed.emit(_dummy_left, left_pt, Vector3.BACK, 30.0, false, false)

	# Right dummy: weakpoint hit amber-tinted (#ffb21f) ink-splat burst.
	var right_pt: Vector3 = _dummy_right.global_position + Vector3(0.0, 1.82, 0.22)
	Events.hit_landed.emit(_dummy_right, right_pt, Vector3.BACK, 75.0, true, false)
	_update_hud("INK-SPLAT BURSTS — BODY CRIMSON (LEFT) vs WEAKPOINT AMBER (RIGHT)")


func _trigger_decal_showcase() -> void:
	# Stamp floor + backdrop wall decals cleanly around the dev range dummies (including weakpoint amber-flecked).
	var left_pt: Vector3 = _dummy_left.global_position + Vector3(-0.35, 1.35, 0.22)
	Events.hit_landed.emit(_dummy_left, left_pt, Vector3.BACK, 25.0, false, false)
	Events.enemy_killed.emit(_dummy_left, false)

	var center_stub := Node3D.new()
	center_stub.position = Vector3(0.0, 0.0, 10.2)
	add_child(center_stub)
	Events.hit_landed.emit(center_stub, Vector3(0.0, 1.45, 10.2), Vector3.BACK, 25.0, false, false)
	Events.enemy_killed.emit(center_stub, false)
	center_stub.queue_free()

	var right_stub := Node3D.new()
	right_stub.position = Vector3(2.2, 0.0, 10.1)
	add_child(right_stub)
	Events.hit_landed.emit(right_stub, Vector3(2.2, 1.55, 10.1), Vector3.BACK, 25.0, true, false)
	Events.enemy_killed.emit(right_stub, true)
	right_stub.queue_free()

	# Advance past transient bursts & gibs (8 s) while keeping decals at full opacity (< 18 s life).
	for _i: int in range(4):
		_gore._process(2.0)


func _trigger_gib_showcase() -> void:
	# Big weakpoint kill on right dummy + high-damage body kill on left dummy so 8-14 chunks fly across frame.
	var left_pt: Vector3 = _dummy_left.global_position + Vector3(0.0, 1.35, 0.22)
	Events.hit_landed.emit(_dummy_left, left_pt, Vector3.BACK, 120.0, false, false)
	Events.enemy_killed.emit(_dummy_left, false)

	var right_pt: Vector3 = _dummy_right.global_position + Vector3(0.0, 1.70, 0.22)
	Events.hit_landed.emit(_dummy_right, right_pt, Vector3.BACK, 90.0, true, false)
	Events.enemy_killed.emit(_dummy_right, true)
	_update_hud("BIG-KILL GIB BURST — CHUNKY INK-OUTLINED PHYSICS GIBS + DECALS")


func _update_hud(title: String) -> void:
	if _hud_label != null:
		_hud_label.text = "%s\nSPLATS:%d  DECALS:%d  GIBS:%d" % [
			title,
			_gore.get_active_splat_count(),
			_gore.get_active_decal_count(),
			_gore.get_active_gib_count(),
		]
