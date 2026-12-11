extends RefCounted
## #897: every enemy scene, instantiated the way the clip rig does it (load, instantiate,
## add_child), arrives with its scripts, a visible model and its AI running.

const ClipRigScript := preload("res://tools/clip_rig.gd")
const ENEMIES_ROOT := "res://enemies"
const KNOWN_ENEMIES: Array[String] = [
	"brute", "herald", "jackal_claw", "jackal_pouncer", "scrap_kite",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_enemy_has_its_visual_and_ai() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for enemy: String in KNOWN_ENEMIES:
		var path: String = "%s/%s/%s.tscn" % [ENEMIES_ROOT, enemy, enemy]
		var instance: Node = (load(path) as PackedScene).instantiate()
		tree.root.add_child(instance)
		var missing: PackedStringArray = ClipRigScript.missing_scripts(instance)
		if not missing.is_empty():
			fail("%s: nodes without their script: %s" % [enemy, ", ".join(missing)])
		var body: EnemyBase = instance as EnemyBase
		if body == null:
			fail("%s: root is not an EnemyBase" % enemy)
		elif body.get("ai_enabled") != true or not body.is_physics_processing():
			fail("%s: AI is not running" % enemy)
		var visual: Node = instance.get_node_or_null(^"VisualRoot")
		if visual == null or visual.find_children("*", "MeshInstance3D", true, false).is_empty():
			fail("%s: no VisualRoot with a mesh" % enemy)
		instance.free()


func test_a_node_that_lost_its_script_is_reported() -> void:
	var path: String = "%s/jackal_claw/jackal_claw.tscn" % ENEMIES_ROOT
	var instance: Node = (load(path) as PackedScene).instantiate()
	if not ClipRigScript.missing_scripts(instance).is_empty():
		fail("a healthy Claw was reported as missing scripts")
	instance.set_script(null)
	instance.get_node(^"VisualRoot").set_script(null)
	var missing: PackedStringArray = ClipRigScript.missing_scripts(instance)
	if missing.size() != 2:
		fail("expected the root and VisualRoot to be reported, got [%s]" % ", ".join(missing))
	instance.free()
