extends RefCounted
## The Pouncer's cyan warning spark sits on its face, in every pose (2026-12-14: it sat 1.15 m below the head, under
## the floor in a crouch).

const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const MAX_FROM_HEAD_M := 0.45

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_tell_stays_on_the_head() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var pouncer := PouncerScene.instantiate() as Node3D
	tree.root.add_child(pouncer)
	for i: int in 10:
		await tree.process_frame
	var tell := pouncer.find_child("ParryTell", true, false) as Node3D
	var attachment := tell.get_parent() as BoneAttachment3D
	var away: float = tell.global_position.distance_to(attachment.global_position)
	if away > MAX_FROM_HEAD_M:
		fail("the tell is %.2f m from the head bone, at most %.2f" % [away, MAX_FROM_HEAD_M])
	tree.root.remove_child(pouncer)
	pouncer.free()
