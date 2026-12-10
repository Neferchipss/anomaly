extends RefCounted
## #653: Remnant pickup (D-006 proposal C section 2) and its catalog.

const SCENE_PATH := "res://pickups/remnant/remnant_pickup.tscn"
const CATALOG_PATH := "res://pickups/remnant/remnant_catalog.gd"
const SAVE := "user://test_remnant_ledger.json"
const L1 := &"level_1"
const ID := &"l1_ration_tag"
const MESH_IDS: Array[String] = ["ration_tag", "boot", "wedding_wire", "work_card",
	"radio_battery", "tin_cup", "spectacles", "key_ring", "spoon", "dog_tag"]

var _failed: Array[String] = []
var _found: Array = []
var _nodes: Array[Node] = []
var _old_save_path: String = ""
var _old_autosave: bool = true


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _ledger() -> Node:
	return _tree().root.get_node("Ledger")


func _on_found(level_id: StringName, kind: StringName, item_id: StringName) -> void:
	_found.append([level_id, kind, item_id])


func _begin() -> void:
	var ledger: Node = _ledger()
	_old_save_path = ledger.get("save_path")
	_old_autosave = ledger.get("autosave")
	ledger.set("save_path", SAVE)
	ledger.set("autosave", false)
	ledger.call("reset")
	_found.clear()
	_tree().root.get_node("Events").connect("ledger_item_found", _on_found)


func _end() -> void:
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.free()
	_nodes.clear()
	_tree().root.get_node("Events").disconnect("ledger_item_found", _on_found)
	var ledger: Node = _ledger()
	ledger.call("reset")
	ledger.set("save_path", _old_save_path)
	ledger.set("autosave", _old_autosave)


func _add(node: Node) -> Node:
	_tree().root.add_child(node)
	_nodes.append(node)
	return node


func _remnant(at: Vector3, remnant_id: StringName = ID) -> Node3D:
	var pickup: Node3D = (load(SCENE_PATH) as PackedScene).instantiate()
	pickup.set("level_id", L1)
	pickup.set("remnant_id", remnant_id)
	pickup.position = at
	_add(pickup)
	return pickup


## A body the pickup takes for the player: has `ToolUnlocks`, is in group `player`.
func _player(at: Vector3) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	var unlocks := Node.new()
	unlocks.name = "ToolUnlocks"
	body.add_child(unlocks)
	body.add_to_group(&"player")
	body.position = at
	_add(body)
	return body


func _frames(n: int) -> void:
	for i: int in n:
		await _tree().physics_frame
		await _tree().process_frame


func test_collect_reports_once() -> void:
	_begin()
	var pickup: Node3D = _remnant(Vector3(100, 0, 0))
	_player(Vector3(100, 0, 0))
	await _frames(8)
	if is_instance_valid(pickup):
		fail("the Remnant is still there after walking into it")
	if _found != [[L1, &"remnant", ID]]:
		fail("expected one find, got %s" % [_found])
	if int(_ledger().call("get_level", L1)["remnants"]) != 1:
		fail("the Ledger did not count it")
	_end()


func test_other_bodies_do_not_collect() -> void:
	_begin()
	var pickup: Node3D = _remnant(Vector3(120, 0, 0))
	var other: CharacterBody3D = _player(Vector3(120, 0, 0))
	other.get_node("ToolUnlocks").free()
	await _frames(8)
	if not is_instance_valid(pickup) or not _found.is_empty():
		fail("a body that is not the player collected it")
	_end()


func test_found_remnant_does_not_respawn_live() -> void:
	_begin()
	_ledger().call("report_remnant", L1, ID)
	_found.clear()
	var pickup: Node3D = _remnant(Vector3(140, 0, 0))
	_player(Vector3(140, 0, 0))
	await _frames(8)
	if not is_instance_valid(pickup):
		fail("the ghost of a found Remnant was collected again")
	else:
		if not bool(pickup.call("is_ghost")):
			fail("a found Remnant should spawn as a ghost")
		if bool(pickup.call("is_pulsing")):
			fail("a ghost must not pulse")
	if not _found.is_empty():
		fail("a found Remnant reported again: %s" % [_found])
	_end()


func test_pulse_starts_within_six_metres() -> void:
	_begin()
	var tune: Resource = _tree().root.get_node("Tune").get("data")
	var range_m: Variant = tune.get("fun_layer_remnant_pulse_range_m")
	if range_m == null or not is_equal_approx(range_m, 6.0):
		fail("pulse range is not 6 m")
	var pickup: Node3D = _remnant(Vector3(160, 0, 0))
	var player: CharacterBody3D = _player(Vector3(166.5, 0, 0))
	await _frames(4)
	if bool(pickup.call("is_pulsing")):
		fail("pulsing at 6.5 m")
	player.position = Vector3(165.5, 0, 0)
	await _frames(4)
	if not bool(pickup.call("is_pulsing")):
		fail("not pulsing at 5.5 m")
	player.position = Vector3(170, 0, 0)
	await _frames(4)
	if bool(pickup.call("is_pulsing")):
		fail("still pulsing after walking away")
	_end()


func test_catalog_has_five_per_level_with_valid_meshes() -> void:
	if not ResourceLoader.exists(CATALOG_PATH):
		fail("no catalog")
		return
	var catalog: Dictionary = (load(CATALOG_PATH) as Script).get_script_constant_map()["CATALOG"]
	if catalog.size() != 25:
		fail("expected 25 Remnants, got %d" % catalog.size())
	var per_level: Dictionary = {}
	for remnant_id: Variant in catalog:
		var entry: Dictionary = catalog[remnant_id]
		var level: String = String(entry.get("level_id", ""))
		per_level[level] = int(per_level.get(level, 0)) + 1
		if not String(remnant_id).begins_with("l%s_" % level.trim_prefix("level_")):
			fail("%s does not match %s" % [remnant_id, level])
		if not MESH_IDS.has(String(entry.get("mesh_id", ""))):
			fail("%s has a bad mesh id" % remnant_id)
		if String(entry.get("name", "")) == "" or String(entry.get("hint", "")) == "":
			fail("%s is missing name or hint" % remnant_id)
	for n: int in range(1, 6):
		if int(per_level.get("level_%d" % n, 0)) != 5:
			fail("level_%d does not have 5" % n)


func test_missing_mesh_falls_back() -> void:
	if not ResourceLoader.exists(SCENE_PATH):
		fail("no pickup scene")
		return
	_begin()
	var pickup: Node3D = _remnant(Vector3(180, 0, 0))
	pickup.call("load_mesh", "no_such_mesh")
	var visual: Node = pickup.get_node("Visual")
	if visual.get_child_count() != 1 or visual.get_child(0).name != &"Placeholder":
		fail("a missing mesh did not fall back to the placeholder")
	if visual.find_children("*", "MeshInstance3D", true, false).is_empty():
		fail("the placeholder has no mesh")
	_end()
