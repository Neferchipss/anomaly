class_name BossHeartStage
extends Node3D
## Level 5 boss stage: the Heart of the Wreck (task #448).
## A 56 m circular reactor hall built so any multi-phase boss can plug in (council D-004).
## The stage owns the shell, the entry seal, fodder spawning and the phase signal; the boss task
## parents its rig under `BossAnchor` and drives `start_phase(n)` / `spawn_wave(...)`.
##
## Hooks for the boss task:
## - Group `boss_stage` (set on the scene root): how the `BossController` finds the stage (`boss` contract).
## - `BossAnchor` (Marker3D, empty): where the boss sits (plinth top, 1.5 m).
## - `phase_changed(phase)`: emitted by `start_phase`. Phases are 1-based.
## - `spawn_wave_requested(count, chutes)` then `fodder_spawned(enemy)`: fodder from the 4 rim chutes.
## - `fight_started(body)` / `fight_ended()`: the entry shutter seals on start and opens on end.

const BlastShutterScript := preload("res://levels/props/blast_shutter.gd")
const SpawnChuteScript := preload("res://levels/props/spawn_chute.gd")
const SupplyStationScript := preload("res://levels/level5/l5_supply_station.gd")
const SlagGeyserScript := preload("res://levels/level5/l5_slag_geyser.gd")
const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const HeartScene := preload("res://enemies/boss/boss_heart.tscn")
## The boss hall's id on `Events.arena_started` / `arena_cleared` (pays no points, D-005).
const ARENA_ID := &"l5_boss_heart"
## A first visit that misses the trigger box still starts the fight (#2331, as `arena.gd` does): a living
## player this far past the entry door, inside the hall's wall, for this long.
const ENTRY_DEPTH_M := 1.2
const ENTRY_HOLD_S := 0.25
const HALL_RADIUS_M := 28.0

## Emitted when the player crosses the fight trigger; the entry shutter is already closing.
signal fight_started(player: Node3D)
## Emitted by `start_phase(n)` (1-based). The boss task listens to this to switch attack sets.
signal phase_changed(phase: int)
## Emitted before a fodder wave leaves the chutes.
signal spawn_wave_requested(count: int, chutes: Array)
## Emitted once per fodder enemy when its chute tell finishes and it enters the hall.
signal fodder_spawned(enemy: Node3D)
## Emitted by `end_fight()` once the entry shutter is unsealed.
signal fight_ended()
## Emitted when Phase 2's slag floods the floor ring (`true`) or drains away (`false`).
signal slag_changed(active: bool)
## Emitted when the chutes drop the full refill in a damage window.
signal refill_dropped(player: Node3D)

var _geyser_light: OmniLight3D

## Where the boss sits (an empty `Marker3D`).
@export var boss_anchor_path: NodePath = ^"BossAnchor"
## The single entry `BlastShutter` (sealed on fight start).
@export var entry_shutter_path: NodePath = ^"EntryShutter"
## Parent of the 4 rim `SpawnChute`s.
@export var spawn_chutes_path: NodePath = ^"SpawnChutes"
## Parent of the 8 crane `GrapplePoint`s.
@export var grapple_points_path: NodePath = ^"GrapplePoints"
## Parent of the rotating ammo/health stations.
@export var supply_stations_path: NodePath = ^"SupplyStations"
## Where spawned fodder is added.
@export var enemies_path: NodePath = ^"Enemies"
## Area3D that starts the fight (just inside the entry, never in the doorway).
@export var fight_trigger_path: NodePath = ^"FightTrigger"

## The 4 arm mounts: markers in the wall under the gallery, -Z pointing at the core.
@export var wall_sockets_path: NodePath = ^"WallSockets"
## The 4 cable anchor points on the upper ring girder.
@export var ring_anchors_path: NodePath = ^"RingAnchors"
## Parent of the slag visual and the geysers (hidden outside Phase 2).
@export var slag_path: NodePath = ^"Slag"

## The hall's painted steel on the entry door frame, a mesh of the shared shutter prop (#1930).
@export var door_frame_material: Material

@export_group("Arms")
## How far an arm reaches out of its socket, in metres. It covers the floor ring from the wall in,
## and it can never come out of the wall, so the outer 2 m of the catwalk stays safe.
@export_range(5.0, 30.0, 0.5) var arm_reach_m: float = 15.0

@export_group("Slag")
## Slag covers the floor between these radii (the plinth apron is inside, the wall outside).
@export_range(0.0, 30.0, 0.1) var slag_inner_r: float = 6.6
@export_range(0.0, 30.0, 0.1) var slag_outer_r: float = 22.0
## Feet below this height above the floor are in the slag; fin tops, ramps and the air are not.
@export_range(0.05, 2.0, 0.05) var slag_height_m: float = 0.4
## Damage per second while standing in slag (applied in `slag_tick_s` bites).
@export_range(0.0, 100.0, 1.0) var slag_dps: float = 14.0
@export_range(0.05, 1.0, 0.05) var slag_tick_s: float = 0.25
## Ramps stay clear: half-width of the safe strip along each ramp's axis.
@export_range(0.5, 4.0, 0.1) var ramp_half_width_m: float = 2.2

@export_group("Adds")
## One `ArenaWave` per phase, indexed by phase (index 0 unused). A phase with a wave sends its
## enemies out of the chutes, one per chute (4 at most per wave). Without one, the old fodder rule
## below applies.
@export var phase_waves: Array[ArenaWaveScript] = []
## Sent once in Phase 3, `late_wave_delay_s` after it starts (one Brute).
@export var late_wave_phase3: ArenaWaveScript
@export_range(1.0, 120.0, 1.0) var late_wave_delay_s: float = 35.0

@export_group("Fodder")
## Fodder scene the stage spawns on its own (a boss task may pass another to `spawn_wave`).
@export var fodder_scene: PackedScene
## Fodder per phase, indexed by phase number (index 0 unused). One enemy per chute at most, so 4 is the cap.
@export var phase_fodder_counts: Array[int] = [0, 0, 4, 4, 4]

var _phase: int = 0
## Loadout saved when Phase 2 or 3 started (health, ammo, satchels); empty before.
var _loadout: Dictionary = {}
## True from a respawn until the end of that frame, while the controller restarts the phase.
var _respawn_pending: bool = false
var _fight_active: bool = false
## True once the Heart is dead (Phase 4): the fight never starts or resets again in this level.
var _fight_over: bool = false
var _entry_held_s: float = 0.0
var _target: Node3D = null
var _slag_active: bool = false
var _slag_bite_s: float = 0.0
var _phase_time_s: float = 0.0
var _late_sent: bool = false
## The boss rig under `BossAnchor` (controller, arms, core, cables), `null` before `_ready`.
var _heart: BossController = null
## Valve index -> {"bearing": radians of the broken valve around the hall axis, "left_s": seconds of cleared slag left}.
var _cleared: Dictionary = {}
var _clear_overlays: Dictionary = {}
## Valves broken in the Phase 1 damage window, cleared once the Phase 2 slag is on (#1847).
var _window_valves: Array[int] = []

@onready var _boss_anchor: Marker3D = get_node_or_null(boss_anchor_path) as Marker3D
@onready var _entry_shutter: BlastShutterScript = get_node_or_null(entry_shutter_path) as BlastShutterScript
@onready var _enemies: Node = get_node_or_null(enemies_path)


func _ready() -> void:
	var trigger: Area3D = get_node_or_null(fight_trigger_path) as Area3D
	if trigger != null and not trigger.body_entered.is_connected(_on_trigger_body_entered):
		trigger.body_entered.connect(_on_trigger_body_entered)
	if not Events.player_respawned.is_connected(reset_fight):
		Events.player_respawned.connect(reset_fight)
	if not Events.boss_window.is_connected(_on_boss_window):
		Events.boss_window.connect(_on_boss_window)
	if not Events.boss_defeated.is_connected(end_fight):
		Events.boss_defeated.connect(end_fight)
	if not Events.boss_weakpoint_destroyed.is_connected(_on_weakpoint_destroyed):
		Events.boss_weakpoint_destroyed.connect(_on_weakpoint_destroyed)
	_apply_slag_visuals()
	_paint_door_frame()
	_spawn_heart()


func _paint_door_frame() -> void:
	if _entry_shutter == null or door_frame_material == null:
		return
	for frame: Node in _entry_shutter.find_children("shutter_frame*", "MeshInstance3D", true, false):
		(frame as MeshInstance3D).material_override = door_frame_material


func _exit_tree() -> void:
	if Events.player_respawned.is_connected(reset_fight):
		Events.player_respawned.disconnect(reset_fight)
	if Events.boss_window.is_connected(_on_boss_window):
		Events.boss_window.disconnect(_on_boss_window)
	if Events.boss_defeated.is_connected(end_fight):
		Events.boss_defeated.disconnect(end_fight)
	if Events.boss_weakpoint_destroyed.is_connected(_on_weakpoint_destroyed):
		Events.boss_weakpoint_destroyed.disconnect(_on_weakpoint_destroyed)


func _process(delta: float) -> void:
	step(delta)


## True when world position `pos` is in the hall, clear of the entry door (so never in the entry tunnel).
func is_inside_for_entry(pos: Vector3) -> bool:
	if _entry_shutter == null:
		return false
	var local: Vector3 = pos - global_position
	if local.y < -1.0 or Vector2(local.x, local.z).length() > HALL_RADIUS_M:
		return false
	var door: Vector3 = _entry_shutter.global_position
	var inward := Vector3(global_position.x - door.x, 0.0, global_position.z - door.z).normalized()
	return (pos - door).dot(inward) >= ENTRY_DEPTH_M


func _watch_entry(delta: float) -> void:
	# phase 0 only: a phase set by hand (`start_phase`, the debug entry point) is not restarted
	var player := null if _fight_active or _fight_over or _phase != 0 else _find_player() as Player
	var health: Node = null if player == null else player.get_node_or_null(^"Health")
	if health == null or bool(health.get(&"is_dead")) or not is_inside_for_entry(player.global_position):
		_entry_held_s = 0.0
		return
	_entry_held_s += delta
	if _entry_held_s >= ENTRY_HOLD_S:
		_entry_held_s = 0.0
		begin_fight(player)
		_move_checkpoint_to_entry(health)


## The fallback can start the fight mid-jump or far round the gallery, where `begin_fight` has just saved
## the checkpoint: a retry comes back where the trigger would have put it, on the gallery inside the door.
func _move_checkpoint_to_entry(health: Node) -> void:
	var trigger := get_node_or_null(fight_trigger_path) as Node3D
	if trigger == null:
		return
	var spot := Vector3(trigger.global_position.x, _entry_shutter.global_position.y, trigger.global_position.z)
	var inward := Vector3(global_position.x - spot.x, 0.0, global_position.z - spot.z).normalized()
	health.set(&"_checkpoint_transform", Transform3D(Basis.looking_at(inward, Vector3.UP), spot))


## Advances the stage's own clocks: slag bites, geysers, the Phase 3 late wave. `_process` calls
## it every frame; tests turn processing off and call it by hand.
func step(delta: float) -> void:
	_watch_entry(delta)
	if _fight_active:
		_phase_time_s += delta
	_tick_cleared(delta)
	var player: Node3D = _find_player()
	if _slag_active:
		for g: SlagGeyserScript in get_geysers():
			g.step(delta, player)
		_update_geyser_light(player)
		_slag_bite_s += delta
		if _slag_bite_s >= slag_tick_s:
			var bite: float = _slag_bite_s
			_slag_bite_s = 0.0
			if player != null and is_slag_at(player.global_position) and player.has_method(&"apply_damage"):
				player.call(&"apply_damage", slag_dps * bite, self)
	if _fight_active and _phase == 3 and not _late_sent and late_wave_phase3 != null \
			and _phase_time_s >= late_wave_delay_s:
		_late_sent = true
		spawn_wave_from(late_wave_phase3)


func get_boss_anchor() -> Marker3D:
	return _boss_anchor


## The boss rig (a `BossController`) instanced at `BossAnchor`.
func get_heart() -> BossController:
	return _heart


## Instances the Heart of the Wreck at `BossAnchor`: arms in the wall sockets, cables under the ring
## anchors, the core on the plinth (task #565). It waits for `begin_fight`.
func _spawn_heart() -> void:
	if _boss_anchor == null or _heart != null:
		return
	var heart := HeartScene.instantiate() as BossController
	if heart == null:
		return
	heart.name = "BossHeart"
	# beside the marker, not under it: the layout test keeps `BossAnchor` an empty marker
	heart.transform = _boss_anchor.transform
	heart.mount(get_wall_sockets(), get_ring_anchors(), _boss_anchor.global_transform, global_position.y)
	add_child(heart)
	_heart = heart


## A fresh heart for a new attempt (the old one may have lost arms or cables).
func _respawn_heart() -> void:
	if _heart != null and is_instance_valid(_heart):
		_heart.get_parent().remove_child(_heart)
		_heart.queue_free()
	_heart = null
	_spawn_heart()


func get_entry_shutter() -> BlastShutterScript:
	return _entry_shutter


func get_phase() -> int:
	return _phase


func is_fight_active() -> bool:
	return _fight_active


## True once the Heart is dead and the fight has ended for good.
func is_fight_over() -> bool:
	return _fight_over


## The 8 crane hooks in ring order (each one within grapple range of the next).
func get_grapple_hooks() -> Array[Node3D]:
	var hooks: Array[Node3D] = []
	var root: Node = get_node_or_null(grapple_points_path)
	if root != null:
		for child: Node in root.get_children():
			if child is Node3D:
				hooks.append(child as Node3D)
	return hooks


## The 4 rim spawn chutes.
func get_spawn_chutes() -> Array[SpawnChuteScript]:
	var chutes: Array[SpawnChuteScript] = []
	var root: Node = get_node_or_null(spawn_chutes_path)
	if root != null:
		for child: Node in root.get_children():
			if child is SpawnChuteScript:
				chutes.append(child as SpawnChuteScript)
	return chutes


func get_supply_stations() -> Array[SupplyStationScript]:
	var stations: Array[SupplyStationScript] = []
	var root: Node = get_node_or_null(supply_stations_path)
	if root != null:
		for child: Node in root.get_children():
			if child is SupplyStationScript:
				stations.append(child as SupplyStationScript)
	return stations


## Closes the entry shutter. Idempotent.
func seal_entry(instant: bool = false) -> void:
	if _entry_shutter != null:
		_entry_shutter.lock(instant)


## Opens the entry shutter. Idempotent.
func unseal_entry(instant: bool = false) -> void:
	if _entry_shutter != null:
		_entry_shutter.unlock(instant)


## Starts the fight: seals the entry, begins phase 1. Idempotent. `body` becomes the fodder's target.
func begin_fight(body: Node3D = null) -> void:
	if _fight_active or _fight_over:
		return
	_fight_active = true
	_target = body
	seal_entry()
	# saves the player's checkpoint just inside the entry; before the heart's `boss_started`,
	# which silences the combat music this would otherwise start
	Events.arena_started.emit(ARENA_ID)
	fight_started.emit(body)
	if _heart != null:
		_heart.begin(body) # the controller calls back `start_phase(1)`
	else:
		start_phase(1)


## Ends the fight (boss dead): unseals the entry and stops chute tells.
func end_fight() -> void:
	if not _fight_active:
		return
	_fight_active = false
	_set_slag(false)
	_cancel_chutes()
	unseal_entry()
	fight_ended.emit()
	# closes the `arena_started` pair: the enemy counter goes and the ambience comes back
	Events.arena_cleared.emit(ARENA_ID)


## Switches to `phase` (1-based) and emits `phase_changed`. If `phase_fodder_counts` asks for fodder
## in that phase, a wave leaves the chutes. Also the debug entry point: `start_phase(2)` works
## without a boss in the scene.
func start_phase(phase: int) -> void:
	if phase == _phase and _heart != null and _heart.current_phase() == phase:
		# the heart enters the same phase again: a restart from its checkpoint, so drop the old adds first
		_cancel_chutes()
		_clear_adds()
	_phase = phase
	_phase_time_s = 0.0
	_late_sent = false
	_clear_all_sectors() # a checkpoint restart re-enters the phase with the slag already on
	_set_slag(phase == 2)
	if phase == 2:
		for index: int in _window_valves:
			clear_slag_sector(index) # its seconds start now, with the slag
		_window_valves.clear()
	if phase == 2 or phase == 3:
		_save_loadout_checkpoint()
	phase_changed.emit(phase)
	if _fight_active and (phase == 2 or phase == 3):
		save_phase_checkpoint()
	if phase >= 4:
		_finish_fight()
		return
	if phase >= 0 and phase < phase_waves.size() and phase_waves[phase] != null:
		spawn_wave_from(phase_waves[phase])
		return
	var count: int = 0
	if phase >= 0 and phase < phase_fodder_counts.size():
		count = phase_fodder_counts[phase]
	if count > 0 and fodder_scene != null:
		spawn_wave(count, fodder_scene)


## Phase 4, the Heart is dead: "the cables go slack, the crimson dies, silence" (#1569). Nothing new
## leaves the chutes, the live adds vanish without a kill (no rewards), the slag is off and the
## entry opens. A death after this changes nothing.
func _finish_fight() -> void:
	_fight_over = true
	_cancel_chutes()
	if _enemies != null:
		for e: Node in _enemies.get_children():
			e.queue_free()
	_set_slag(false)
	end_fight()


## Phase 2 and 3 checkpoints: the health, ammo, satchels and Rage held when the phase starts. A restart
## brings them back, with at least 1 satchel so Phase 3 can always reach the anchors.
func _save_loadout_checkpoint() -> void:
	if _respawn_pending:
		return # the phase restart after a death: keep the loadout saved at the start
	var parts: Dictionary = _loadout_parts()
	if parts.is_empty():
		return
	_loadout = {
		"health": float(parts["health"].get(&"health")),
		"ammo": parts["gun"].call(&"ammo_snapshot"),
		"satchels": maxi(int(parts["satchel"].call(&"get_satchel_count")), 1),
		"rage": float(parts["rage"].call(&"snapshot")),
	}


## Puts the saved loadout back on the player after a respawn into a phase checkpoint.
func _apply_loadout_checkpoint() -> void:
	if _loadout.is_empty() or _phase < 2 or _phase > 3:
		return
	var parts: Dictionary = _loadout_parts()
	if parts.is_empty():
		return
	var cap: float = float(parts["health"].call(&"max_health")) # lower than the tuned max with Paper Skin
	var floor_hp: float = Tune.data.player_max_health * Tune.data.respawn_health_floor_frac
	var hp: float = minf(maxf(float(_loadout["health"]), floor_hp), cap)
	parts["health"].set(&"health", hp)
	Events.player_health_changed.emit(hp, cap)
	parts["gun"].call(&"restore_ammo", _loadout["ammo"])
	parts["satchel"].call(&"set_satchel_count", int(_loadout["satchels"]))
	# an alive restart saves the player's checkpoint from this meter next; a running Rage reads as 0
	parts["rage"].call(&"reset")
	parts["rage"].call(&"restore", _loadout["rage"])


## The player's health, gun, satchel and Rage nodes, or {} when any is missing or the player is dead.
func _loadout_parts() -> Dictionary:
	var player: Node3D = _find_player()
	if player == null:
		return {}
	var health: Node = player.get_node_or_null(^"Health")
	var gun: Node = player.get_node_or_null(^"Camera/MultiF")
	var satchel: Node = player.get_node_or_null(^"Abilities/Satchel")
	var rage: Node = player.get_node_or_null(^"Rage")
	if health == null or gun == null or satchel == null or rage == null or bool(health.get(&"is_dead")):
		return {}
	return {"health": health, "gun": gun, "satchel": satchel, "rage": rage}


## An alive Pause > Restart Arena: the next phase start must not overwrite the saved checkpoint.
func begin_alive_restart() -> void:
	_apply_loadout_checkpoint()
	_respawn_pending = true
	_clear_respawn_pending.call_deferred()


func _clear_respawn_pending() -> void:
	_respawn_pending = false


## Sends the enemies of an `ArenaWave` out of the chutes, one per chute in turn (at most one per
## chute: more would put a second enemy inside the casing). Returns how many were sent.
func spawn_wave_from(wave: ArenaWaveScript) -> int:
	var chutes: Array[SpawnChuteScript] = get_spawn_chutes()
	if wave == null or chutes.is_empty():
		return 0
	var scenes: Array[PackedScene] = []
	for entry in wave.spawns:
		if entry == null or not entry.is_valid():
			continue
		for _i: int in range(entry.count):
			scenes.append(entry.enemy_scene)
	if scenes.size() > chutes.size():
		scenes.resize(chutes.size())
	if scenes.is_empty():
		return 0
	spawn_wave_requested.emit(scenes.size(), chutes)
	for i: int in range(scenes.size()):
		_spawn_from_chute(chutes[i], scenes[i])
	return scenes.size()


# --- slag ---------------------------------------------------------------------------------------

func is_slag_active() -> bool:
	return _slag_active


## True when feet at world position `p` stand in live slag: Phase 2, on the floor ring, low enough,
## and not on a ramp strip. Fin tops, the gallery and the air (hooks, satchel jumps) are safe.
func is_slag_at(p: Vector3) -> bool:
	if not _slag_active:
		return false
	var r: float = Vector2(p.x, p.z).length()
	if r < slag_inner_r or r > slag_outer_r or p.y > global_position.y + slag_height_m:
		return false
	if _in_cleared_sector(p):
		return false
	return not _on_ramp_strip(p)


func _on_ramp_strip(p: Vector3) -> bool:
	var ramps: Node = get_node_or_null(^"Geometry/Ramps")
	if ramps == null:
		return false
	var ramp_nodes: Array[Node] = ramps.get_children()
	# Baked (#792): the ramps are the `Ramp_*` collision shapes under the stage's `BakedCollision`, each at its
	# old transform.
	var baked: Node = get_node_or_null(^"BakedCollision")
	if baked != null:
		ramp_nodes = []
		for shape: Node in baked.get_children():
			if String(shape.name).begins_with("Ramp_"):
				ramp_nodes.append(shape)
	for ramp: Node in ramp_nodes:
		var r3 := ramp as Node3D
		if r3 == null:
			continue
		var axis := Vector2(r3.global_position.x, r3.global_position.z).normalized()
		var v := Vector2(p.x, p.z)
		var along: float = v.dot(axis)
		var lateral: float = absf(v.dot(Vector2(-axis.y, axis.x)))
		if along > 6.0 and lateral <= ramp_half_width_m:
			return true
	return false


func get_geysers() -> Array[SlagGeyserScript]:
	var out: Array[SlagGeyserScript] = []
	var root: Node = get_node_or_null(slag_path)
	if root != null:
		var holder: Node = root.get_node_or_null(^"Geysers")
		if holder != null:
			for c: Node in holder.get_children():
				if c is SlagGeyserScript:
					out.append(c as SlagGeyserScript)
	return out


## One lamp for all eight geysers (#798): it exists only while one tells or erupts, and sits on the
## nearest of those to the player, so Phase 2 adds one light to the hall, not eight.
func _update_geyser_light(player: Node3D) -> void:
	var best: SlagGeyserScript = null
	var best_d: float = INF
	if _slag_active:
		for g: SlagGeyserScript in get_geysers():
			if g.glow_level() <= 0.0:
				continue
			var d: float = 0.0 if player == null else g.global_position.distance_squared_to(player.global_position)
			if d < best_d:
				best_d = d
				best = g
	if best == null:
		if _geyser_light != null:
			remove_child(_geyser_light)
			_geyser_light.queue_free()
			_geyser_light = null
		return
	if _geyser_light == null:
		_geyser_light = OmniLight3D.new()
		_geyser_light.name = &"GeyserGlow"
		_geyser_light.add_to_group(&"effect_light")
		_geyser_light.light_color = Color(0.85, 0.36, 0.2)
		_geyser_light.omni_range = 7.0
		add_child(_geyser_light)
	_geyser_light.global_position = best.global_position + Vector3(0.0, 1.2, 0.0)
	_geyser_light.light_energy = 0.6 + 3.0 * best.glow_level()


## Seconds of cleared slag left in the sector of valve `index` (0 when it is not cleared).
func get_cleared_left_s(index: int) -> float:
	return float(_cleared[index]["left_s"]) if _cleared.has(index) else 0.0


## True when `p` lies in the 120 degree sector (around the hall axis) of a valve whose slag is cleared.
func _in_cleared_sector(p: Vector3) -> bool:
	if _cleared.is_empty():
		return false
	var ang: float = atan2(p.z - global_position.z, p.x - global_position.x)
	for index: int in _cleared:
		if absf(wrapf(ang - float(_cleared[index]["bearing"]), -PI, PI)) <= PI / 3.0:
			return true
	return false


## Bearing of valve `index` around the hall axis: the valve on the stage's own Core, else (no
## heart) the three valves spread evenly from the +X axis.
func _valve_bearing(index: int) -> float:
	var at: Vector3 = _valve_world_pos(index)
	if at != Vector3.INF:
		return atan2(at.z - global_position.z, at.x - global_position.x)
	return float(index) * TAU / 3.0


func _valve_world_pos(index: int) -> Vector3:
	if _heart != null and is_instance_valid(_heart) and _heart.core != null:
		return _heart.core.get_valve_hitbox(index).global_position
	return Vector3.INF


## Valve `index` broke: its sector of the floor ring is free of slag for `boss_valve_slag_clear_s`.
func clear_slag_sector(index: int) -> void:
	if not _slag_active or index < 0 or index > 2:
		return
	var at: Vector3 = _valve_world_pos(index)
	_cleared[index] = {"bearing": _valve_bearing(index), "left_s": Tune.data.boss_valve_slag_clear_s}
	_refresh_cleared()
	_vent_at(at if at != Vector3.INF else global_position + Vector3(cos(float(_cleared[index]["bearing"])) * 4.0, 2.0, sin(float(_cleared[index]["bearing"])) * 4.0))


func _tick_cleared(delta: float) -> void:
	if _cleared.is_empty():
		return
	var changed: bool = false
	for index: int in _cleared.keys():
		_cleared[index]["left_s"] = float(_cleared[index]["left_s"]) - delta
		if float(_cleared[index]["left_s"]) <= 0.0:
			_cleared.erase(index)
			changed = true
	if changed:
		_refresh_cleared()


func _clear_all_sectors() -> void:
	_cleared.clear()
	_refresh_cleared()


## Geysers and the slag surface follow the cleared sectors.
func _refresh_cleared() -> void:
	for g: SlagGeyserScript in get_geysers():
		var pos: Vector3 = g.global_position
		g.set_suppressed(_in_cleared_sector(pos))
	for index: int in range(3):
		var on: bool = _cleared.has(index)
		if on:
			var ov: MeshInstance3D = _clear_overlays.get(index) as MeshInstance3D
			if ov == null:
				ov = _build_clear_overlay()
				_clear_overlays[index] = ov
			ov.rotation.y = -float(_cleared[index]["bearing"])
			ov.visible = true
		elif _clear_overlays.has(index):
			(_clear_overlays[index] as MeshInstance3D).visible = false


## A cooled-crust wedge laid over the slag disc: 120 degrees between the slag radii, centred on +X
## (the caller turns it to the valve's bearing).
func _build_clear_overlay() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 16
	for i: int in range(steps):
		var a0: float = -PI / 3.0 + (2.0 * PI / 3.0) * float(i) / float(steps)
		var a1: float = -PI / 3.0 + (2.0 * PI / 3.0) * float(i + 1) / float(steps)
		var i0 := Vector3(cos(a0) * slag_inner_r, 0.0, sin(a0) * slag_inner_r)
		var i1 := Vector3(cos(a1) * slag_inner_r, 0.0, sin(a1) * slag_inner_r)
		var o0 := Vector3(cos(a0) * slag_outer_r, 0.0, sin(a0) * slag_outer_r)
		var o1 := Vector3(cos(a1) * slag_outer_r, 0.0, sin(a1) * slag_outer_r)
		for v: Vector3 in [i0, o0, o1, i0, o1, i1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.1, 0.09, 0.1)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = &"ClearedSector"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.13, 0.0)
	add_child(mi)
	return mi


## A short puff of steam and dust from the broken valve (CPUParticles3D, like the hall's rib dust).
func _vent_at(at: Vector3) -> void:
	if not is_inside_tree():
		return
	var puff := CPUParticles3D.new()
	puff.name = "ValveVent"
	puff.amount = 40
	puff.lifetime = 1.6
	puff.one_shot = true
	puff.explosiveness = 0.6
	puff.direction = Vector3.UP
	puff.spread = 35.0
	puff.initial_velocity_min = 2.0
	puff.initial_velocity_max = 5.0
	puff.gravity = Vector3(0.0, 0.6, 0.0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.25
	mesh.height = 0.5
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.8, 0.78, 0.74, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	puff.mesh = mesh
	add_child(puff)
	puff.global_position = at
	puff.emitting = true
	get_tree().create_timer(2.2, true, false, true).timeout.connect(puff.queue_free)


func _set_slag(on: bool) -> void:
	if on == _slag_active:
		return
	if not on:
		_clear_all_sectors()
	_slag_active = on
	_slag_bite_s = 0.0
	for g: SlagGeyserScript in get_geysers():
		if on:
			g.start()
		else:
			g.stop()
	_apply_slag_visuals()
	if not on:
		_update_geyser_light(null)
	slag_changed.emit(on)


func _apply_slag_visuals() -> void:
	var root := get_node_or_null(slag_path) as Node3D
	if root == null:
		return
	var floor_node := root.get_node_or_null(^"SlagFloor") as Node3D
	if floor_node != null:
		floor_node.visible = _slag_active


# --- sockets, anchors, refills ---------------------------------------------------------------------

## The 4 arm mounts (`Marker3D`s, -Z toward the core), on the diagonals between the chutes.
func get_wall_sockets() -> Array[Marker3D]:
	return _markers(wall_sockets_path)


## The 4 cable anchor points on the upper ring girder.
func get_ring_anchors() -> Array[Marker3D]:
	return _markers(ring_anchors_path)


func _markers(path: NodePath) -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	var root: Node = get_node_or_null(path)
	if root != null:
		for c: Node in root.get_children():
			if c is Marker3D:
				out.append(c as Marker3D)
	return out


## The rim station that always keeps a satchel out during the fight (or null).
func get_satchel_station() -> SupplyStationScript:
	for s: SupplyStationScript in get_supply_stations():
		if s.always_on:
			return s
	return null


## The chutes drop a full health, ammo and satchel refill on the player. Runs on `Events.boss_window`.
func drop_refill() -> void:
	var player: Node3D = _find_player()
	if player == null:
		return
	var health: Node = player.get_node_or_null(^"Health")
	if health != null and health.has_method(&"heal"):
		health.call(&"heal", Tune.data.player_max_health)
	var gun: Node = player.get_node_or_null(^"Camera/MultiF")
	if gun != null and gun.has_method(&"add_reserve"):
		for mode: StringName in [&"rifle", &"volley"]:
			gun.call(&"add_reserve", mode, 100000)
		if gun.has_method(&"refill_mag"):
			gun.call(&"refill_mag")
	var satchel: Node = player.get_node_or_null(^"Abilities/Satchel")
	if satchel != null and satchel.has_method(&"set_satchel_count"):
		satchel.call(&"set_satchel_count", Tune.data.satchel_max)
	refill_dropped.emit(player)


func _on_boss_window(_seconds: float) -> void:
	drop_refill()
	restock_stations()


func _on_weakpoint_destroyed(part_id: StringName, _remaining: int) -> void:
	restock_stations()
	var id: String = String(part_id)
	if not id.begins_with("valve_") or not id.substr(6).is_valid_int():
		return
	if _phase == 1:
		_window_valves.append(id.substr(6).to_int()) # no slag yet: keep it for Phase 2
	elif _phase == 2:
		clear_slag_sector(id.substr(6).to_int())


## Puts a pickup out now on every empty rim station except the always-on satchel one (#1123).
## Only while the fight is active.
func restock_stations() -> void:
	if not _fight_active:
		return
	for s: SupplyStationScript in get_supply_stations():
		if not s.always_on:
			s.restock_now()


func _find_player() -> Node3D:
	if _target != null and is_instance_valid(_target):
		return _target
	var p := get_node_or_null(^"Player") as Node3D
	if p != null:
		return p
	return get_tree().get_first_node_in_group(&"player") as Node3D if is_inside_tree() else null


## Sends `count` enemies of `scene` out of the rim chutes, one per chute in turn (the boss task
## decides when and what). Returns the number of spawn requests made.
func spawn_wave(count: int, scene: PackedScene = null) -> int:
	var chosen: PackedScene = scene if scene != null else fodder_scene
	var chutes: Array[SpawnChuteScript] = get_spawn_chutes()
	if chosen == null or chutes.is_empty() or count <= 0:
		return 0
	spawn_wave_requested.emit(count, chutes)
	for i: int in range(count):
		_spawn_from_chute(chutes[i % chutes.size()], chosen)
	return count


## Puts the stage back to its pre-fight state (player respawned): fodder cleared, shutter open.
func reset_fight() -> void:
	if _fight_over:
		return # the Heart is dead: a respawn never brings the fight back or reseals the entry
	_window_valves.clear()
	_apply_loadout_checkpoint()
	if _phase >= 2 and _phase <= 3:
		_respawn_pending = true
		_clear_respawn_pending.call_deferred()
	_cancel_chutes()
	_clear_adds()
	var resume: int = _heart.checkpoint_phase() if _heart != null else 0
	if resume >= 2 and _heart.current_phase() != 4:
		resume_phase(resume)
		return
	# the respawn is just inside the entry, on the fight trigger: a death away from it walks back in
	# by itself, one on the trigger never leaves it, so start the fight over here
	var player: Node3D = _find_player()
	var trigger := get_node_or_null(fight_trigger_path) as Area3D
	if _fight_active and player != null and trigger != null and trigger.overlaps_body(player):
		# a frame later: the old heart still hears `Events` until it is freed
		get_tree().physics_frame.connect(begin_fight.bind(player), CONNECT_ONE_SHOT)
	_respawn_heart()
	_fight_active = false
	_phase = 0
	_target = null
	_set_slag(false)
	_clear_all_sectors()
	unseal_entry(true)
	for s: SupplyStationScript in get_supply_stations():
		s.reset()


## Phase 2 and 3 have a checkpoint: the fight goes on from that phase's start, with its adds and
## slag, and the entry stays shut. The player is already back at the phase checkpoint.
func resume_phase(n: int) -> void:
	print("[boss-stage] resume_phase %d" % n)
	_fight_active = true
	seal_entry()
	_phase = 0
	start_phase(n)


func _clear_adds() -> void:
	if _enemies != null:
		for e: Node in _enemies.get_children():
			e.queue_free()


## Saves what a death in Phase 2 or 3 comes back to: the player's health, ammo and satchels as the
## phase starts (at least one satchel, so the Climb and Cut are never unwinnable), at the rim
## station that always holds a satchel. The respawn is on the gallery, clear of the slag.
func save_phase_checkpoint() -> void:
	var player: Node3D = _find_player()
	if player == null:
		return
	var satchel: Node = player.get_node_or_null(^"Abilities/Satchel")
	if satchel != null and satchel.has_method(&"get_satchel_count") \
			and int(satchel.call(&"get_satchel_count")) < 1:
		satchel.call(&"set_satchel_count", 1)
	var health: Node = player.get_node_or_null(^"Health")
	if health == null or not health.has_method(&"save_checkpoint"):
		return
	health.call(&"save_checkpoint")
	var station: SupplyStationScript = get_satchel_station()
	if station != null:
		var rim: Vector3 = station.global_position
		var inward := Vector3(-rim.x, 0.0, -rim.z).normalized()
		var spot: Vector3 = rim + inward * 1.5 + Vector3.UP * 0.1
		health.set(&"_checkpoint_transform", Transform3D(Basis.looking_at(inward, Vector3.UP), spot))


func _spawn_from_chute(chute: SpawnChuteScript, scene: PackedScene) -> void:
	var node: Node3D = await chute.spawn(scene, _enemies)
	if node == null or not is_instance_valid(node):
		return
	if _target != null and is_instance_valid(_target) and node.has_method(&"set_target"):
		node.call(&"set_target", _target)
	fodder_spawned.emit(node)


func _cancel_chutes() -> void:
	for c: SpawnChuteScript in get_spawn_chutes():
		c.cancel_pending()


func _on_trigger_body_entered(body: Node3D) -> void:
	if _fight_active or _fight_over or not (body is Player):
		return
	# body_entered fires inside the physics flush; start on the next idle frame.
	begin_fight.call_deferred(body)
