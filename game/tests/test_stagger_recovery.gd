extends RefCounted
## #1543: a x1.0 stagger that runs out on its own must end (state leaves STAGGERED, stagger_ended fires once).

const SCENES: Array[String] = [
	"res://enemies/jackal_claw/jackal_claw.tscn",
	"res://enemies/brute/brute.tscn",
	"res://enemies/herald/herald.tscn",
]

var _failed: Array[String] = []
var _ended: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func _on_ended() -> void:
	_ended += 1


func _run(path: String, mult: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	tree.root.add_child(world)
	var target := Node3D.new()
	target.position = Vector3(0.0, 0.0, -12.0)
	world.add_child(target)
	var enemy := (load(path) as PackedScene).instantiate() as EnemyBase
	enemy.set("target_path", NodePath("../Target"))
	target.name = "Target"
	world.add_child(enemy)
	await tree.physics_frame
	await tree.physics_frame
	var start: Vector3 = enemy.global_position
	_ended = 0
	enemy.stagger_ended.connect(_on_ended)
	enemy.apply_stagger(0.4, mult)
	if not enemy.is_staggered():
		fail("%s not staggered after apply_stagger" % path)
	for i: int in 90:
		await tree.physics_frame
	if enemy.is_staggered():
		fail("%s still staggered after 90 frames (mult %s)" % [path, mult])
	if _ended != 1:
		fail("%s stagger_ended fired %d times (mult %s)" % [path, _ended, mult])
	if path.contains("jackal_claw") and _flat_dist(enemy.global_position, target.global_position) >= _flat_dist(start, target.global_position) - 0.05:
		fail("claw did not move toward target after stagger (mult %s)" % mult)
	world.queue_free()
	await tree.physics_frame


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_x1_stagger_recovers() -> void:
	for path: String in SCENES:
		await _run(path, 1.0)


func test_parry_stagger_recovers() -> void:
	for path: String in SCENES:
		await _run(path, 2.5)
