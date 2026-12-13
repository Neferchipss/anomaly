class_name EnemyIntro
extends CanvasLayer
## #1953: the first time an enemy type comes into view (within `Tune.data.codex_intro_range_m`), the
## fight pauses on a comic card with its model, what it does and how to beat it. Instanced by the
## HUD. Once per save (`EnemyCodex`), one at a time, never during a parry tell, a grapple or a death.
## Any key, mouse or pad button closes it after `codex_intro_close_delay_s`; it closes on release, so
## the press never reaches the game. With the `enemy_intros` option off the enemy is only recorded.

signal shown(id: StringName)
signal closed(id: StringName)

const SettingsScript := preload("res://ui/options/settings.gd")
const DESIGN_SIZE := Vector2(1280.0, 720.0)
const SCAN_S := 0.2
const WORLD_MASK := 1

## The `EnemyCodex` read and written; empty = the autoload. Tests and proofs may set their own.
var codex: Node

var _id: StringName = &""
var _open_s := 0.0
var _armed := false
var _scan_left := 0.0
var _gap_left := 0.0
var _grappling := false
var _dead := false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE

@onready var _root: Control = %Root
@onready var _view_slot: Control = %ViewSlot
@onready var _name: Label = %NameLabel
@onready var _line: Label = %LineLabel
@onready var _facts: Label = %FactsLabel
@onready var _beat: Label = %BeatLabel
@onready var _hint: Label = %HintLabel
var _view: EnemyModelView


func _ready() -> void:
	if codex == null:
		codex = EnemyCodex
	add_to_group(&"enemy_intro")
	_view = EnemyModelView.new()
	_view.spin = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view_slot.add_child(_view)
	_root.visible = false
	Events.grapple_started.connect(func(_point: Node3D) -> void: _grappling = true)
	Events.grapple_ended.connect(func() -> void: _grappling = false)
	Events.player_died.connect(func() -> void: _dead = true)
	Events.player_respawned.connect(_on_respawned)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _exit_tree() -> void:
	if is_open():
		_release()


func is_open() -> bool:
	return _id != &""


func showing_id() -> StringName:
	return _id


func _process(delta: float) -> void:
	if is_open():
		_open_s += delta
		_hint.visible = _open_s >= Tune.data.codex_intro_close_delay_s
		return
	if get_tree().paused:
		return
	_gap_left -= delta
	_scan_left -= delta
	if _scan_left > 0.0 or _gap_left > 0.0:
		return
	_scan_left = SCAN_S
	scan()


## Looks for an unmet enemy in view and introduces the first one. `_process` calls it.
func scan() -> void:
	if is_open() or is_blocked():
		return
	if DisplayServer.get_name() == "headless" and not bool(codex.get(&"intros_in_headless")):
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	for node: Node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or enemy.get(&"is_dead") == true:
			continue
		var id: StringName = CodexEntries.id_for_scene(enemy.scene_file_path)
		if id == &"" or codex.call(&"has_seen", id) or not _in_view(camera, enemy):
			continue
		codex.call(&"mark_seen", id)
		if bool(SettingsScript.shared().get_value(&"enemy_intros")):
			show_card(id)
		return


## True during a parry tell, a grapple or a death.
func is_blocked() -> bool:
	if _grappling or _dead:
		return true
	var tree: SceneTree = get_tree()
	for screen: Node in tree.get_nodes_in_group(&"death_screen"):
		if screen.has_method(&"is_open") and bool(screen.call(&"is_open")):
			return true
	if not tree.get_nodes_in_group(ParryableAttack.GROUP).is_empty():
		return true
	for enemy: Node in tree.get_nodes_in_group(&"enemy"):
		if enemy.has_method(&"is_parryable") and bool(enemy.call(&"is_parryable")):
			return true
		for part: Node in enemy.find_children("*", "Node3D", true, false):
			if part is ParryTell and (part as ParryTell).is_active():
				return true
	return false


func show_card(id: StringName) -> void:
	var entry: Dictionary = CodexEntries.find(id)
	if entry.is_empty() or is_open():
		return
	_id = id
	_open_s = 0.0
	_armed = false
	_view.show_entry(entry)
	_name.text = entry["name"]
	_line.text = entry["line"]
	_facts.text = CodexEntries.facts(entry, _view.weakpoint_ids)
	_beat.text = entry["beat"]
	_hint.visible = false
	_root.visible = true
	_previous_mouse_mode = Input.mouse_mode
	get_tree().paused = true
	UiSfx.play(&"pause_open")
	shown.emit(id)


func close() -> void:
	if not is_open():
		return
	var id: StringName = _id
	_release()
	_gap_left = Tune.data.codex_intro_gap_s
	UiSfx.play(&"pause_close")
	closed.emit(id)


func _release() -> void:
	_id = &""
	_root.visible = false
	_view.clear()
	get_tree().paused = false
	Input.mouse_mode = _previous_mouse_mode


func _input(event: InputEvent) -> void:
	if not is_open():
		return
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	if event.is_echo() or _open_s < Tune.data.codex_intro_close_delay_s:
		return
	if event.is_pressed():
		_armed = true
	elif _armed:
		close()


func _on_respawned() -> void:
	_dead = false
	_grappling = false


func _in_view(camera: Camera3D, enemy: Node3D) -> bool:
	var height: Variant = enemy.get(&"hit_center_height_m")
	var at: Vector3 = enemy.global_position + Vector3.UP * (float(height) if height != null else 1.0)
	if camera.global_position.distance_to(at) > Tune.data.codex_intro_range_m:
		return false
	if not camera.is_position_in_frustum(at):
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, at, WORLD_MASK)
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
	# Only level geometry hides an enemy; other bodies (the player, other enemies) don't.
	return hit.is_empty() or not hit["collider"] is StaticBody3D or enemy.is_ancestor_of(hit["collider"])


func _fit() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor
