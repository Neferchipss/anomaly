extends Node
## The player's health, death and restart. Child `Health` of `Player`.
## Dying disables input, fades out, then puts the player back at the checkpoint with the health and
## ammo (and Rage) they had there. The checkpoint is the spawn point until an arena starts (`Events.arena_started`).
## With a death screen (group `death_screen`, contract `restart`) there is no fade and no countdown:
## the player stays dead until `Events.restart_requested`.

## Float damage ticks must not leave the player alive on a sliver.
const DEAD_BELOW := 0.001
## Draws the fade over the HUD.
const FADE_LAYER := 100

var health: float
var is_dead: bool = false
## Every hit is ignored while true: the boss stage sets it once the Heart is dead (#2110).
var damage_immune: bool = false

var _death_left: float = 0.0
var _checkpoint_transform: Transform3D
var _checkpoint_pitch: float
var _checkpoint_health: float
var _checkpoint_ammo: Dictionary
var _checkpoint_rage: float
var _checkpoint_satchels: int = -1
var _fade: ColorRect
var _fade_tween: Tween

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = _player.get_node(^"Camera")
@onready var _gun: Node = _camera.get_node(^"MultiF")
@onready var _rage: Node = _player.get_node(^"Rage")


func _ready() -> void:
	health = max_health()
	var layer := CanvasLayer.new()
	layer.layer = FADE_LAYER
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	add_child(layer)
	Events.arena_started.connect(_on_arena_started)
	add_to_group(&"player_health")
	Events.restart_requested.connect(_on_restart_requested)
	var ideas: Node = get_node_or_null(^"/root/BadIdeas")
	if ideas != null and ideas.has_signal(&"changed"):
		ideas.connect(&"changed", _on_bad_ideas_changed)
	# deferred: the spawner may still move the player, and a HUD may not be listening yet
	_start.call_deferred()


func _physics_process(delta: float) -> void:
	if not is_dead or _has_death_screen():
		return
	_death_left -= delta
	if _death_left <= 0.0:
		_respawn()


## The health cap right now: `Tune.data.player_max_health`, or one segment while Paper Skin applies.
## Reads it live and never writes Tune, so switching it off restores the normal cap.
func max_health() -> float:
	var cap: float = Tune.data.player_max_health
	var ideas: Node = get_node_or_null(^"/root/BadIdeas")
	if ideas != null and ideas.has_method(&"applies") and ideas.call(&"applies", &"paper_skin"):
		cap = minf(cap, Tune.data.bad_idea_paper_skin_hp)
	return cap


func apply_damage(amount: float, source: Node) -> void:
	if is_dead or damage_immune or amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	if health < DEAD_BELOW:
		health = 0.0
	Events.player_damaged.emit(amount, health, source)
	_announce()
	# a listener may already have healed or killed us
	if health == 0.0 and not is_dead:
		_die()


## Returns false, changing nothing, when dead or already full.
func heal(amount: float) -> bool:
	if is_dead or amount <= 0.0 or health >= max_health():
		return false
	health = minf(health + amount, max_health())
	_announce()
	return true


## Remembers where the player stands, and their health, ammo and Rage, for the next restart.
func save_checkpoint() -> void:
	if is_dead:
		return
	_checkpoint_transform = _player.global_transform
	_checkpoint_pitch = _camera.rotation.x
	_checkpoint_health = health
	_checkpoint_ammo = _gun.call(&"ammo_snapshot")
	_checkpoint_rage = _rage.call(&"snapshot")
	var satchel: Node = _player.get_node_or_null(^"Abilities/Satchel")
	if satchel != null and satchel.has_method(&"get_satchel_count"):
		_checkpoint_satchels = int(satchel.call(&"get_satchel_count"))


func _start() -> void:
	save_checkpoint()
	_announce()


func _die() -> void:
	is_dead = true
	_death_left = Tune.data.player_death_delay_s
	_player.motion_locked = false
	_set_control(false)
	if not _has_death_screen():
		_fade_to(1.0, Tune.data.player_death_delay_s)
	Events.player_died.emit()


func _respawn() -> void:
	is_dead = false
	# DESIGN → Respawn health: a death never restarts the player below the floor (50% of max), and
	# never above the current cap, which Paper Skin lowers (#1564).
	var floor_hp: float = Tune.data.player_max_health * Tune.data.respawn_health_floor_frac
	health = minf(maxf(_checkpoint_health, floor_hp), max_health())
	_player.global_transform = _checkpoint_transform
	_player.velocity = Vector3.ZERO
	_player.motion_locked = false
	_player.reset_physics_interpolation()
	_camera.rotation.x = _checkpoint_pitch
	_gun.call(&"top_up_ammo", _checkpoint_ammo)
	_rage.call(&"restore", _checkpoint_rage)
	var satchel: Node = _player.get_node_or_null(^"Abilities/Satchel")
	if _checkpoint_satchels >= 0 and satchel != null and satchel.has_method(&"top_up_satchels"):
		satchel.call(&"top_up_satchels", _checkpoint_satchels)
	_set_control(true)
	_fade_to(0.0, Tune.data.player_respawn_fade_s)
	_announce()
	Events.player_respawned.emit()


func _has_death_screen() -> bool:
	return get_tree().get_first_node_in_group(&"death_screen") != null


func _set_control(enabled: bool) -> void:
	_player.input_enabled = enabled
	_gun.set_physics_process(enabled)


func _fade_to(alpha: float, seconds: float) -> void:
	if _fade_tween != null:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, ^"modulate:a", alpha, seconds)


func _announce() -> void:
	Events.player_health_changed.emit(health, max_health())


func _on_bad_ideas_changed() -> void:
	var cap: float = max_health()
	if health > cap:
		health = cap
	if _checkpoint_health > cap:
		_checkpoint_health = cap
	_announce()


## A retry starts at the arena's `CheckpointSpawn`, looking level, not where the trigger was crossed.
func _on_arena_started(arena_id: StringName) -> void:
	save_checkpoint()
	if is_dead:
		return
	for arena: Node in get_tree().get_nodes_in_group(&"arena_checkpoint_source"):
		if arena.call(&"resolved_arena_id") != arena_id:
			continue
		var checkpoint: Resource = arena.call(&"get_checkpoint")
		if checkpoint != null:
			_checkpoint_transform = checkpoint.get(&"spawn_transform")
			_checkpoint_pitch = 0.0
			return


## Pause > RESTART ARENA while alive: the same respawn path the death screen uses.
func restart_alive() -> void:
	if is_dead:
		return
	_clear_old_attempt()
	_respawn()


## What `player_died` clears for a death. A living restart must not emit it: it opens the death screen.
func _clear_old_attempt() -> void:
	_rage.call(&"reset")
	for reset: Array in [[^"Abilities/Grapple", &"reset"], [^"Abilities/RageDash", &"cancel"],
			[^"Abilities/Parry", &"reset"], [^"Abilities/Satchel", &"clear_live_charge"],
			[^"HealthDrops", &"restart_clear"], [^"AmmoDrops", &"restart_clear"],
			[^"SatchelDrops", &"restart_clear"]]:
		var node: Node = _player.get_node_or_null(reset[0])
		if node != null:
			node.call(reset[1])


func _on_restart_requested() -> void:
	if is_dead:
		_respawn()
