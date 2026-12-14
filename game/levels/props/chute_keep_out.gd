extends Node
## Keeps the player, and nothing else, out of a `SpawnChute`'s dark closet (#2221).
## Not a physics body on purpose: bullets, the grapple and enemy sight lines cast against every layer, so any
## collider across the mouth would stop them. This moves the player back instead, after their own step.

## Closet inside, in the chute's own space: the mouth faces -Z.
const HALF_WIDTH_M := 1.0
const MOUTH_Z := -0.08
const BACK_Z := 1.59
const ROOF_Y := 2.5
## Feet this far under the chute's floor still count: the chutes on a slope.
const UNDER_M := 0.5
const PLAYER_RADIUS_M := 0.4


func _ready() -> void:
	# after the player has moved this tick
	process_physics_priority = 10


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	if player == null:
		return
	var chute := get_parent() as Node3D
	var xf: Transform3D = chute.global_transform
	var at: Vector3 = xf.affine_inverse() * player.global_position
	# the player's size in the chute's units: the Foundry's gates are 1.5x
	var radius: float = PLAYER_RADIUS_M / xf.basis.x.length()
	var edge_z: float = MOUTH_Z - radius
	if absf(at.x) >= HALF_WIDTH_M or at.y >= ROOF_Y or at.y <= -UNDER_M or at.z <= edge_z or at.z >= BACK_Z:
		return
	var push: Vector3 = xf.basis * Vector3(0.0, 0.0, edge_z - at.z)
	push.y = 0.0
	player.global_position += push
	var inward: Vector3 = Vector3(xf.basis.z.x, 0.0, xf.basis.z.z).normalized()
	player.velocity -= inward * maxf(player.velocity.dot(inward), 0.0)
