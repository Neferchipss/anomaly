extends Node3D
## Deterministic proof driver for Task #240 (arena reset on `Events.player_respawned`).
## Instances `res://levels/m2/m2_arena.tscn`, advances into Wave 2 with live cyan enemy projectiles
## and a collected `HealthSmall_WestBay` pickup (captured on Shot 0), then kills the player and emits
## `Events.restart_requested` so `Player/Health` emits `Events.player_respawned` and `Arena` resets
## back to Wave 1 with enemies/projectiles cleared, doors locked, and pickups restored (Shot 1).

const M2_ARENA_SCENE := preload("res://levels/m2/m2_arena.tscn")
const PROJECTILE_SCRIPT := preload("res://combat/parryable_projectile.gd")
const ATTACK_SCRIPT := preload("res://combat/parryable_attack.gd")

const FRAME_ENTER_ARENA := 4
const FRAME_ADVANCE_WAVE2 := 10
const FRAME_COLLECT_PICKUP := 14
const FRAME_CLEAR_PICKUP_SPOT := 20
const FRAME_KILL_PLAYER := 42
const FRAME_REQUEST_RESTART := 46

var _tick: int = 0
var _phase_label: String = "INITIALIZING"
var _arena_scene: Node3D = null
var _arena: Node3D = null
var _player: Node3D = null
var _enemies_container: Node = null
var _pickup_spots: Node = null
var _entrance_door: Node3D = null
var _exit_door: Node3D = null
var _status_label: Label = null
var _reset_count: int = 0


func _ready() -> void:
	_arena_scene = M2_ARENA_SCENE.instantiate() as Node3D
	add_child(_arena_scene)

	# Hide the first-person HUD in the overhead proof shot so the world & status panel stay clean.
	var hud: Node = _arena_scene.get_node_or_null("HUD")
	if hud is CanvasLayer:
		(hud as CanvasLayer).visible = false

	# Register mock death_screen (contract `restart`) so `Events.restart_requested` respawns immediately.
	var death_screen := Node.new()
	death_screen.name = "ProofDeathScreen"
	death_screen.add_to_group(&"death_screen")
	_arena_scene.add_child(death_screen)

	_arena = _arena_scene.get_node("Arena") as Node3D
	_player = _arena_scene.get_node("Player") as Node3D
	_enemies_container = _arena_scene.get_node("Arena/Enemies")
	_pickup_spots = _arena_scene.get_node("PickupSpots")
	_entrance_door = _arena_scene.get_node("Arena/Doors/EntranceDoor") as Node3D
	_exit_door = _arena_scene.get_node("Arena/Doors/ExitDoor") as Node3D
	_arena.connect(&"arena_reset", func() -> void: _reset_count += 1)

	_build_status_overlay()
	_refresh_overlay()


func _physics_process(_delta: float) -> void:
	_tick += 1
	match _tick:
		FRAME_ENTER_ARENA:
			_player.global_position = Vector3(0.0, 0.05, 14.5)
			_phase_label = "ENTERED ARENA (WAVE 1)"
		FRAME_ADVANCE_WAVE2:
			# Kill 4 of 5 Wave 1 placeholders so Wave 2 spawns (7 living enemies total).
			var w1: Array[Node] = _living_children(_enemies_container)
			for i: int in range(mini(4, w1.size())):
				Events.hit_landed.emit(w1[i], Vector3.ZERO, Vector3.UP, Tune.data.arena_standin_enemy_health, false, false)
			_spawn_visible_projectile(Vector3(-4.0, 2.2, -3.5), Vector3(0.0, 1.4, 14.0))
			_spawn_visible_projectile(Vector3(4.5, 2.6, -5.0), Vector3(-2.0, 1.4, 13.0))
			_phase_label = "WAVE 2 IN PROGRESS (BEFORE DEATH)"
		FRAME_COLLECT_PICKUP:
			# Damage player and collect HealthSmall_WestBay mid-fight so it disappears before Shot 0.
			var west_pickup: Node3D = _pickup_spots.get_node_or_null("HealthSmall_WestBay") as Node3D
			if west_pickup != null:
				_player.call(&"apply_damage", 35.0, null)
				_player.global_position = west_pickup.global_position
		FRAME_CLEAR_PICKUP_SPOT:
			# Step away from West Bay so the empty pickup pad is clearly visible in Shot 0.
			_player.global_position = Vector3(-9.5, 0.05, 11.5)
		FRAME_KILL_PLAYER:
			_player.call(&"apply_damage", 500.0, null)
			_phase_label = "PLAYER DIED IN WAVE 2"
		FRAME_REQUEST_RESTART:
			Events.restart_requested.emit()
			_phase_label = "AFTER RESTART (Events.player_respawned)"
	_refresh_overlay()


func _spawn_visible_projectile(origin: Vector3, toward: Vector3) -> void:
	var proj: Node3D = PROJECTILE_SCRIPT.new()
	proj.name = "ProofEnemyProjectile"
	var atk: Node = ATTACK_SCRIPT.new()
	atk.name = "Attack"
	atk.set(&"kind", ATTACK_SCRIPT.Kind.PROJECTILE)
	atk.set(&"damage", 15.0)
	proj.add_child(atk)

	# Add a bright cyan (#36f0ff) bolt mesh so the projectile reads unmistakably in the proof shot.
	var mesh_inst := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.42
	sphere.height = 0.84
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.212, 0.941, 1.0, 1.0)
	sphere.material = mat
	mesh_inst.mesh = sphere
	proj.add_child(mesh_inst)

	_arena_scene.add_child(proj)
	var dummy_target := Node3D.new()
	dummy_target.global_position = toward
	_arena_scene.add_child(dummy_target)
	proj.call(&"fire", _arena, origin, dummy_target, 1.2)
	dummy_target.queue_free()


func _build_status_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(20.0, 20.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.078, 0.063, 0.071, 0.88)
	style.border_color = Color(1.0, 0.698, 0.122, 1.0)
	style.set_border_width_all(3)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override(&"panel", style)
	layer.add_child(panel)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override(&"font_size", 18)
	_status_label.add_theme_color_override(&"font_color", Color(0.96, 0.93, 0.88, 1.0))
	panel.add_child(_status_label)


func _refresh_overlay() -> void:
	if _status_label == null or _arena == null:
		return
	var wave_num: int = int(_arena.call("get_current_wave"))
	var wave_total: int = int(_arena.call("get_wave_count"))
	var enemy_count: int = _living_children(_enemies_container).size()
	var proj_count: int = get_tree().get_nodes_in_group(&"enemy_projectile").size()
	var doors_locked: bool = bool(_entrance_door.call("is_locked")) and bool(_exit_door.call("is_locked"))
	var west_pickup: Node = _pickup_spots.get_node_or_null("HealthSmall_WestBay")
	var west_state: String = "PRESENT" if (west_pickup != null and not west_pickup.is_queued_for_deletion()) else "COLLECTED (GONE)"
	_status_label.text = "%s\nWave: %d / %d  |  Living enemies: %d  |  Enemy projectiles: %d\nDoors: %s  |  West Bay health pickup: %s  |  Resets: %d" % [
		_phase_label,
		wave_num,
		wave_total,
		enemy_count,
		proj_count,
		"LOCKED" if doors_locked else "OPEN",
		west_state,
		_reset_count,
	]


func _living_children(container: Node) -> Array[Node]:
	var out: Array[Node] = []
	for child: Node in container.get_children():
		if not child.is_queued_for_deletion():
			out.append(child)
	return out
