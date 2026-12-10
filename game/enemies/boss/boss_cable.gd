class_name BossCable
extends Node3D
## One Siphon Cable of the final boss (contract `boss`, #553). Stub: a box cable from the core up
## to the ring girder, with an amber `Anchor` weakpoint at the top. Real art adds rigid segments.

@export var part_id: StringName = &"anchor_0"

signal cut()

var anchor: Area3D
var _health: Damageable
var _taut: bool = false
var _cut: bool = false
var _lash_left: float = 0.0


func _ready() -> void:
	var h: float = Tune.data.boss_anchor_height_m
	BossStub.box(self, "Rope", Vector3(0.25, h, 0.25), Vector3(0.0, h * 0.5, 0.0), BossStub.HULL)
	anchor = BossStub.weakpoint(self, "Anchor", Vector3(1.0, 1.0, 1.0), Vector3(0.0, h, 0.0),
			Tune.data.boss_anchor_hp)
	_health = anchor.get("damageable")
	_health.died.connect(_on_anchor_died)
	BossStub.set_enabled(anchor, false)


## Whips across the floor (stub: a timer; the cyan tell and parry come with the real cable).
func lash() -> void:
	if _cut or _lash_left > 0.0:
		return
	_lash_left = 0.5 + 0.8


func set_taut(on: bool) -> void:
	_taut = on and not _cut


func is_taut() -> bool:
	return _taut


func is_lashing() -> bool:
	return _lash_left > 0.0


func is_cut() -> bool:
	return _cut


func set_weakpoint_enabled(on: bool) -> void:
	if _cut:
		return
	BossStub.set_enabled(anchor, on)


## Marks the cable already cut, without events (debug start or a checkpoint).
func retire() -> void:
	_cut = true
	_taut = false
	visible = false
	BossStub.set_enabled(anchor, false)


## Puts a cut or damaged cable back (checkpoint resume at the start of Phase 3).
func reset() -> void:
	_cut = false
	_lash_left = 0.0
	visible = true
	_health.max_health = Tune.data.boss_anchor_hp
	BossStub.set_enabled(anchor, false)


func kill_weakpoint() -> void:
	BossStub.kill(anchor)


func advance(delta: float) -> void:
	if _lash_left > 0.0:
		_lash_left = maxf(_lash_left - delta, 0.0)


func _on_anchor_died(_source: Node, _by_weakpoint: bool) -> void:
	_cut = true
	_taut = false
	visible = false
	BossStub.set_enabled(anchor, false)
	cut.emit()
