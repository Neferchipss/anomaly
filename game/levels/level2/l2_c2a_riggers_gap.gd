class_name L2C2ARiggersGap
extends Node3D
## Level 2 connector C2A (#376): the Rigger's Gap. The player takes the grapple from a fallen rigger's perch,
## then swings a 34 m trench with two hooks (16 m + 18 m).
##
## No grapple-unlock flag or signal exists in the project yet (checked `Events`, `Progress`, `Player`), so this
## scene keeps a scene-local flag. When a real unlock contract lands, replace `grant_grapple()`'s body with it.

signal grapple_granted

## Scene-local stand-in for the future "player owns the grapple" flag.
var grapple_unlocked: bool = false

@onready var _pickup: Area3D = get_node_or_null("GrapplePickup") as Area3D


func _ready() -> void:
	if _pickup != null:
		_pickup.body_entered.connect(_on_pickup_body_entered)


func _on_pickup_body_entered(body: Node3D) -> void:
	# The player is the only CharacterBody3D that can `launch` (contract `player-motion`).
	if body is CharacterBody3D and body.has_method("launch"):
		grant_grapple()


func grant_grapple() -> void:
	if grapple_unlocked:
		return
	grapple_unlocked = true
	if _pickup != null:
		_pickup.visible = false
		_pickup.set_deferred("monitoring", false)
	grapple_granted.emit()
