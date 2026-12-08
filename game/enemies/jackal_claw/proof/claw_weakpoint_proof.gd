extends Node3D
## Proof scene for Task #222: Player's real Multi-F Gun firing at a Jackal Claw's amber mask
## (`EnemyWeakpoint` / `Hurtbox` + `EnemyDamageable`), registering a weakpoint hit (`is_weakpoint = true`),
## hot amber comic impact burst (`GunfireVfx`), and single `hit_landed` / `enemy_killed` emission.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const WEAKPOINT_AMBER := Color(1.0, 0.6980, 0.1216, 1.0) # #ffb21f
const INK_DARK := Color(0.0784, 0.0627, 0.0706, 1.0) # #141012

@onready var _player: Node3D = %Player
@onready var _readout: Label = %Readout

var _target_claw: Node3D
var _hit_count: int = 0
var _kill_count: int = 0
var _last_hit_text: String = "READY — AIMING AT JACKAL CLAW MASK"


func _ready() -> void:
	Events.hit_landed.connect(_on_hit_landed)
	Events.enemy_killed.connect(_on_enemy_killed)
	_spawn_claws()
	_aim_player_at_mask.call_deferred()
	_refresh_readout()


func _exit_tree() -> void:
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	if Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.disconnect(_on_enemy_killed)


func _spawn_claws() -> void:
	# Primary target Claw straight ahead of Player (z = 16 -> z = 10.5, facing +Z).
	_target_claw = ClawScene.instantiate()
	_target_claw.name = "TargetJackalClaw"
	_target_claw.set("ai_enabled", false)
	_target_claw.position = Vector3(0.0, 0.0, 10.5)
	_target_claw.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	add_child(_target_claw)

	# Untouched flanking Claw on the left so the intact glowing amber mask stays visible for contrast.
	var flank_claw: Node3D = ClawScene.instantiate()
	flank_claw.name = "ReferenceJackalClaw"
	flank_claw.set("ai_enabled", false)
	flank_claw.position = Vector3(-2.35, 0.0, 9.6)
	flank_claw.rotation_degrees = Vector3(0.0, 160.0, 0.0)
	add_child(flank_claw)


func _aim_player_at_mask() -> void:
	if _player == null or _target_claw == null:
		return
	var mask: Node3D = _target_claw.get_node_or_null(^"MaskHitbox") as Node3D
	var cam: Camera3D = _player.get_node_or_null(^"Camera") as Camera3D
	if mask == null or cam == null:
		return
	var to_mask: Vector3 = mask.global_position - cam.global_position
	var flat_dist: float = Vector2(to_mask.x, to_mask.z).length()
	var desired_pitch_deg: float = rad_to_deg(atan2(to_mask.y, flat_dist))
	var desired_yaw_deg: float = rad_to_deg(atan2(-to_mask.x, -to_mask.z))
	var d_yaw_deg: float = wrapf(rad_to_deg(_player.rotation.y) - desired_yaw_deg, -180.0, 180.0)
	var d_pitch_deg: float = desired_pitch_deg - rad_to_deg(cam.rotation.x)
	_player.call(&"look", Vector2(d_yaw_deg, d_pitch_deg))


func _on_hit_landed(
	target: Node,
	point: Vector3,
	_normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	_is_rage_shot: bool,
) -> void:
	_hit_count += 1
	var kind: String = "WEAKPOINT HIT (x%.1f)" % Tune.data.weakpoint_multiplier if is_weakpoint else "BODY HIT"
	_last_hit_text = "%s · -%d DMG · target=%s · hit_landed=%d" % [
		kind, roundi(damage), target.name, _hit_count
	]
	_spawn_damage_popup(point, damage, is_weakpoint)
	_refresh_readout()


func _on_enemy_killed(enemy: Node, by_weakpoint: bool) -> void:
	_kill_count += 1
	_last_hit_text += "\nKILLED %s · by_weakpoint=%s · enemy_killed=%d" % [
		enemy.name, str(by_weakpoint), _kill_count
	]
	_refresh_readout()


func _spawn_damage_popup(world_pos: Vector3, damage: float, is_weakpoint: bool) -> void:
	var popup := Label3D.new()
	popup.name = "DamagePopup"
	popup.text = "-%d WEAKPOINT!" % roundi(damage) if is_weakpoint else "-%d" % roundi(damage)
	popup.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	popup.no_depth_test = true
	popup.font_size = 76 if is_weakpoint else 48
	popup.pixel_size = 0.0055
	popup.outline_size = 18
	popup.outline_modulate = INK_DARK
	popup.modulate = WEAKPOINT_AMBER if is_weakpoint else Color(0.98, 0.96, 0.90, 1.0)
	popup.position = world_pos + Vector3(0.32, 0.44, 0.25)
	add_child(popup)


func _refresh_readout() -> void:
	if _readout != null:
		_readout.text = "MULTI-F PISTOL -> JACKAL CLAW (EnemyBase + Damageable + Hurtbox)\n%s" % _last_hit_text
