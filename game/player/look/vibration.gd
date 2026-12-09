extends Node
## Gamepad vibration (child `Player/Look/Vibration`): short on a hit landed, a Kite harpoon hit or
## any big hit taken; strong on a parry, Rage activation, a near explosion, a Brute stomp or a
## Herald blast that lands. Silent unless the last device used was a gamepad.

## A preset was sent to the gamepad: `&"short"` or `&"strong"`.
signal rumbled(preset: StringName)

## Added to the bus by the parry task (#148); connected as soon as it exists.
const PARRY_SIGNAL := &"parry_succeeded"

const ControllerLookScript := preload("res://player/look/controller_look.gd")

## An explosion is felt this far past its radius.
const EXPLOSION_REACH_M := 4.0
## A hit over this much damage rumbles even when it is not a harpoon.
const BIG_HIT_DAMAGE := 15.0

var _strong_until_ms: int = 0
## Process frame of the last event-driven strong rumble (stomp, blast, explosion).
var _event_frame: int = -1
var _short_pending: bool = false
var _damage_frame: int = -1

@onready var _look: ControllerLookScript = get_parent()


func _ready() -> void:
	Events.hit_landed.connect(_on_hit_landed)
	Events.player_damaged.connect(_on_player_damaged)
	Events.rage_activated.connect(_on_rage_activated)
	if Events.has_signal(PARRY_SIGNAL):
		Events.connect(PARRY_SIGNAL, _on_parry_succeeded)
	Events.explosion.connect(_on_explosion)
	var tree := get_tree()
	tree.node_added.connect(_watch)
	for node in tree.get_nodes_in_group(&"enemies"):
		_watch(node)


## Hooks the Brute and Herald signals once per enemy (enemy group `enemies`).
func _watch(node: Node) -> void:
	# groups are joined in the enemy's own _ready, after node_added, so match by signal
	if not (node.has_signal(&"stomp_landed") or node.has_signal(&"blast_fired")):
		return
	if node.has_signal(&"stomp_landed") and not node.is_connected(&"stomp_landed", _on_hit_target):
		node.connect(&"stomp_landed", _on_hit_target)
	if node.has_signal(&"blast_fired") and not node.is_connected(&"blast_fired", _on_hit_target):
		node.connect(&"blast_fired", _on_hit_target)


func rumble(preset: StringName) -> void:
	var tune := Tune.data
	if not _look.using_gamepad or tune.vibration_strength <= 0.0:
		return
	var strong: bool = preset == &"strong"
	var now: int = Time.get_ticks_msec()
	# a hit must not cut a running strong rumble short
	if not strong and now < _strong_until_ms:
		return
	var seconds: float = tune.vibration_strong_s if strong else tune.vibration_short_s
	if strong:
		_strong_until_ms = now + roundi(seconds * 1000.0)
	var amount: float = clampf(tune.vibration_strength, 0.0, 1.0)
	# Godot's order: the light (high-frequency) motor first, then the heavy one
	Input.start_joy_vibration(_look.gamepad_id,
			(tune.vibration_strong_high if strong else tune.vibration_short_high) * amount,
			(tune.vibration_strong_low if strong else tune.vibration_short_low) * amount,
			seconds)
	rumbled.emit(preset)


func _on_hit_landed(_target: Node, _point: Vector3, _normal: Vector3, damage: float,
		_is_weakpoint: bool, _is_rage_shot: bool) -> void:
	# walls and floors report 0 damage
	if damage > 0.0:
		rumble(&"short")


func _on_hit_target(hit_target: bool) -> void:
	if hit_target:
		_event_strong()


func _on_explosion(origin: Vector3, radius: float, _force: float, _source: Node) -> void:
	var player := _look.get_parent() as Node3D
	if player != null and player.global_position.distance_to(origin) <= radius + EXPLOSION_REACH_M:
		_event_strong()


func _event_strong() -> void:
	_event_frame = Engine.get_process_frames()
	rumble(&"strong")


func _on_player_damaged(amount: float, _health_left: float, source: Node) -> void:
	if (amount > BIG_HIT_DAMAGE or _is_harpoon(source)) and not _short_pending:
		_short_pending = true
		_damage_frame = Engine.get_process_frames()
		# the stomp, blast or explosion that caused this hit announces itself just after it
		_flush_short.call_deferred()


func _flush_short() -> void:
	_short_pending = false
	if _event_frame < _damage_frame:
		rumble(&"short")


func _is_harpoon(source: Node) -> bool:
	var node: Node = source
	for _i in 3:
		if node == null:
			return false
		if node.has_signal(&"harpoon_thrown") or node.name.to_lower().contains("harpoon"):
			return true
		node = node.get_parent()
	return false


func _on_rage_activated() -> void:
	rumble(&"strong")


func _on_parry_succeeded(_attacker: Node) -> void:
	rumble(&"strong")
