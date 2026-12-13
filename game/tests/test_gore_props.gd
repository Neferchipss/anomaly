extends RefCounted
## #1685: shooting a prop (a `Breakable`, the secret padlock) sprays no blood; a Claw still bleeds.

const GORE_SCENE := preload("res://vfx/gore/gore_vfx.tscn")
const GoreVfxScript := preload("res://vfx/gore/gore_vfx.gd")
const PLAYER_SCENE := "res://player/player.tscn"
const COVER_CRATE_SCENE := "res://systems/breakable/cover_crate.tscn"
const BREAKABLE_SCENE := "res://systems/breakable/breakable.tscn"
const PADLOCK_SCENE := "res://systems/secret/secret_padlock.tscn"
const CLAW_SCENE := "res://enemies/jackal_claw/jackal_claw.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _gore: GoreVfxScript
var _hits: Array[Node] = []
var _orig_gore: bool = true


func fail(msg: String) -> void:
	_failed.append(msg)


func test_hit_landed_on_props_spawns_no_blood_and_a_claw_still_bleeds() -> void:
	_setup()
	var crate: Node = _spawn(BREAKABLE_SCENE, Vector3(3, 0, 0))
	var padlock: Node = _spawn(PADLOCK_SCENE, Vector3(-3, 1, 0))
	var claw: Node = _spawn(CLAW_SCENE, Vector3(0, 0, -6))
	claw.set(&"ai_enabled", false)
	await _ticks(2)

	# A part of a prop: found through its parent, or through its owner when nested deeper.
	var holder := Node3D.new()
	crate.add_child(holder)
	var nested := Node3D.new()
	holder.add_child(nested)
	nested.owner = crate

	for target: Node in [crate, padlock, padlock.get_node(^"Weakpoint"), nested]:
		for weak: bool in [false, true]:
			Events.hit_landed.emit(target, Vector3.UP, Vector3.BACK, 120.0, weak, false)
			_expect_no_blood("hit_landed on %s (weakpoint=%s)" % [target.name, weak])

	Events.hit_landed.emit(claw, Vector3(0, 1.5, -6), Vector3.BACK, 30.0, false, false)
	if _gore.get_active_splat_count() != 1 or _gore.get_active_droplet_count() == 0:
		fail("the same hit on a Claw spawned no blood (splats=%d drops=%d)" % [
				_gore.get_active_splat_count(), _gore.get_active_droplet_count()])
	_done()


func test_real_gun_shot_at_a_cover_crate_and_a_padlock_leaves_no_blood() -> void:
	_setup()
	var player: Node3D = _spawn(PLAYER_SCENE, Vector3.ZERO)
	var crate: Node3D = _spawn(COVER_CRATE_SCENE, Vector3(0, 0, -6))
	var padlock: Node3D = _spawn(PADLOCK_SCENE, Vector3(5, 1.4, -6))
	await _ticks(10)

	# The crate takes 2 hits: the second breaks it.
	for shot: int in 2:
		await _shoot_at(player, crate.global_position + Vector3(0, 0.55, 0))
		if _hits.size() != shot + 1 or _hits[shot] != crate:
			fail("shot %d did not hit the cover crate: %s" % [shot + 1, _hits])
		_expect_no_blood("shot %d at the cover crate" % (shot + 1))
	if not crate.get(&"is_broken"):
		fail("the cover crate survived 2 shots")

	_hits.clear()
	await _shoot_at(player, padlock.global_position)
	if _hits.size() != 1 or _hits[0] != padlock:
		fail("the shot did not hit the padlock: %s" % [_hits])
	_expect_no_blood("a shot at the padlock")
	_done()


# --- helpers -----------------------------------------------------------------

func _expect_no_blood(what: String) -> void:
	if _gore.get_active_splat_count() != 0 or _gore.get_active_droplet_count() != 0 \
			or _gore.get_active_decal_count() != 0:
		fail("%s spawned blood (splats=%d drops=%d decals=%d)" % [what, _gore.get_active_splat_count(),
				_gore.get_active_droplet_count(), _gore.get_active_decal_count()])
	if not _gore._recent_hits.is_empty():
		fail("%s recorded a gib hit" % what)


func _setup() -> void:
	_orig_gore = Tune.data.gore_enabled
	Tune.data.gore_enabled = true
	_hits.clear()
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_gore = GORE_SCENE.instantiate()
	_world.add_child(_gore)
	(Engine.get_main_loop() as SceneTree).root.add_child(_world)
	Events.hit_landed.connect(_on_hit)


func _spawn(path: String, at: Vector3) -> Node3D:
	var node: Node3D = (load(path) as PackedScene).instantiate()
	node.position = at
	_world.add_child(node)
	return node


func _shoot_at(player: Node3D, target: Vector3) -> void:
	var cam := player.find_children("*", "Camera3D", true, false)[0] as Camera3D
	var to_target: Vector3 = target - cam.global_position
	var yaw: float = atan2(-to_target.x, -to_target.z)
	var pitch: float = atan2(to_target.y, Vector2(to_target.x, to_target.z).length())
	player.call(&"look", Vector2(rad_to_deg(wrapf(player.rotation.y - yaw, -PI, PI)),
			rad_to_deg(pitch - cam.rotation.x)))
	await _ticks(25)
	Input.action_press(&"fire")
	await _ticks(1)
	Input.action_release(&"fire")
	await _ticks(1)


func _on_hit(target: Node, _point: Vector3, _normal: Vector3, damage: float, _weak: bool, _rage: bool) -> void:
	if damage > 0.0:
		_hits.append(target)


func _done() -> void:
	Events.hit_landed.disconnect(_on_hit)
	Tune.data.gore_enabled = _orig_gore
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
