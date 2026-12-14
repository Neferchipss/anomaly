extends RefCounted
## #2116: the entrance dims the world, not the enemy. Every real hero shot puts its enemy on the lit layer,
## draws it again over the dotted dark (`WorldDim`, `EnemyView`), shifts the camera so the plates on the
## left stay clear, and gives all of it back when the card closes.

const IntroScene := preload("res://ui/codex/enemy_intro.tscn")
const CodexScript := preload("res://autoload/enemy_codex.gd")
const SAVE := "user://enemy_intro_lit_test.cfg"
const TYPES: Array[StringName] = [&"jackal_claw", &"jackal_pouncer", &"scrap_kite", &"brute", &"herald"]

var _failed: Array[String] = []
var _spawned: Array[Node] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _add(node: Node) -> Node:
	_tree().root.add_child(node)
	_spawned.append(node)
	return node


func _enemy(id: StringName) -> Node3D:
	var enemy := Node3D.new()
	enemy.scene_file_path = CodexEntries.find(id)["scene"]
	enemy.add_to_group(&"enemy")
	var hitbox := Area3D.new()
	hitbox.name = "Hitbox"
	enemy.add_child(hitbox)
	_add(enemy)
	enemy.global_position = Vector3(0.0, -1.0, -12.0)
	enemy.rotation.y = PI
	return enemy


func _lit_meshes(shot: Node3D) -> int:
	var count := 0
	for node: Node in shot.find_children("*", "VisualInstance3D", true, false):
		if (node as VisualInstance3D).layers & EntranceLight.LIT_LAYER != 0:
			count += 1
	return count


func test_every_real_shot_lights_its_enemy_over_a_dark_world() -> void:
	DirAccess.remove_absolute(SAVE)
	var codex: Node = CodexScript.new()
	_add(codex)
	codex.set(&"save_path", SAVE)
	codex.call(&"load_from_disk")
	codex.set(&"intros_in_headless", true)
	var intro: EnemyIntro = IntroScene.instantiate() as EnemyIntro
	intro.codex = codex
	_add(intro)
	intro.set_process(false)
	var eyes := Camera3D.new()
	_add(eyes)
	eyes.make_current()
	for id: StringName in TYPES:
		var enemy: Node3D = _enemy(id)
		intro.play(id, enemy)
		var shot: Node3D = intro.hero_shot()
		if shot == null:
			fail("%s: no hero shot" % id)
			continue
		if _lit_meshes(shot) == 0:
			fail("%s: no mesh of the enemy is on the lit layer" % id)
		if not (intro.get_node("%WorldDim") as Control).visible or not (intro.get_node("%EnemyView") as Control).visible:
			fail("%s: the dark world and the lit enemy should both show" % id)
		var camera := shot.get_node("Shot") as Camera3D
		var before: Basis = camera.basis
		intro._shift_camera() # a second call must not turn it again
		if camera.basis != before or before != intro._shifted_basis:
			fail("%s: the camera should push the enemy to the free right side" % id)
		var lights := 0
		for light: Node in shot.find_children("*", "DirectionalLight3D", false, false):
			if (light as Light3D).light_cull_mask == EntranceLight.LIT_LAYER:
				lights += 1
		if lights != 2:
			fail("%s: wanted a key and a rim light for the lit layer, found %d" % [id, lights])
		intro.close()
		if (intro.get_node("%WorldDim") as Control).visible or (intro.get_node("%EnemyView") as Control).visible:
			fail("%s: closing should remove the dark and the lit view" % id)
		enemy.remove_from_group(&"enemy")
	for node: Node in _spawned:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.free()
	_spawned.clear()
	_tree().paused = false
	DirAccess.remove_absolute(SAVE)
