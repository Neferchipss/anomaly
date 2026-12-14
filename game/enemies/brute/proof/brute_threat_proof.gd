extends Node3D
## #2253 proof: the Killing Yard with the bunker open. One Brute starts at his real marker and chases a stand-in
## player in the middle; a second, held still, takes 500 body damage to show what being hurt does to him.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const YardScene := preload("res://levels/level4/l4_a2_killing_yard.tscn")


class StandIn:
	extends Node3D

	func apply_damage(_amount: float, _source: Node = null) -> void:
		pass

	func launch(_v: Vector3) -> void:
		pass


func _ready() -> void:
	var yard: Node3D = YardScene.instantiate()
	add_child(yard)
	yard.call(&"open_bunker", true)
	var player := StandIn.new()
	player.position = Vector3(-4.0, 0.0, 0.0)
	yard.add_child(player)
	var chaser: Node3D = BruteScene.instantiate()
	yard.add_child(chaser)
	chaser.global_transform = (yard.get_node("Arena/SpawnPoints/brute_bunker_north") as Node3D).global_transform
	chaser.call(&"set_target", player)
	var hurt: Node3D = BruteScene.instantiate()
	hurt.set(&"ai_enabled", false)
	hurt.position = Vector3(-12.0, 0.0, 12.0)
	hurt.rotation.y = PI * 0.8
	yard.add_child(hurt)
	await get_tree().create_timer(0.5).timeout
	hurt.get_node("BodyHurtbox").call(&"hit", 500.0, null)
