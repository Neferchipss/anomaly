extends RefCounted
## The boss fight's opening and ending (#1577): after the 4th cut the core stays on the plinth
## (hang height 0); on `boss_started` the lids open and close again while the iris cannot be hit;
## after `boss_defeated` the core goes dark and still and the hall lamps and plinth ring fade to
## dark; a restart of the fight brings the glow back.

const HeartScene := preload("res://enemies/boss/boss_heart.tscn")
const CoreScene := preload("res://enemies/boss/boss_core.tscn")
const FeelScript := preload("res://vfx/boss/boss_feel.gd")

var _failed: Array[String] = []


class DummyPlayer:
	extends Node3D

	func apply_damage(_amount: float, _source: Node = null) -> void:
		pass


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int) -> void:
	for _i: int in count:
		await _tree().physics_frame


func _free(node: Node) -> void:
	if is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()


func test_core_stays_on_the_plinth_after_the_fourth_cut() -> void:
	await _tree().process_frame
	var heart: BossController = HeartScene.instantiate()
	heart.auto_advance = false
	_tree().root.add_child(heart)
	while not heart.is_node_ready():
		await _tree().process_frame
	heart.start_phase(3)
	for i: int in 3:
		heart.cables[i].kill_weakpoint()
	var mid: float = float(heart.core.get(&"_hang_target_m"))
	if mid <= 0.0:
		fail("with one anchor left the core should still hang, target %s" % mid)
	heart.cables[3].kill_weakpoint()
	if not heart.is_iris_stage():
		fail("the 4th cut should start the iris stage")
	var target: float = float(heart.core.get(&"_hang_target_m"))
	if not is_zero_approx(target):
		fail("after the 4th cut the core's hang height should be 0, got %s" % target)
	_free(heart)


func test_wake_opens_the_lids_but_the_iris_stays_shut() -> void:
	var root := Node3D.new()
	_tree().root.add_child(root)
	var core: BossCore = CoreScene.instantiate()
	root.add_child(core)
	await _frames(2)
	if float(core.get(&"_iris_amount")) > 0.05:
		fail("the lids should start closed")
	Events.boss_started.emit([4, 3, 4] as Array[int])
	await _frames(30) # 0.5 s
	if float(core.get(&"_iris_amount")) < 0.9:
		fail("the lids should open for the wake, amount %s" % core.get(&"_iris_amount"))
	if core.is_iris_open() or int(core.get_iris_hitbox().get(&"collision_layer")) != 0 \
			or not core.get_iris_health().locked:
		fail("the wake is visual only: the iris must stay locked and off its layer")
	await _frames(150) # past 2 s and the close
	if float(core.get(&"_iris_amount")) > 0.05:
		fail("the lids should close again after the wake, amount %s" % core.get(&"_iris_amount"))
	_free(root)


func test_defeat_darkens_the_core_and_hall_and_a_restart_lights_them() -> void:
	var root := Node3D.new()
	_tree().root.add_child(root)
	var lamp := OmniLight3D.new()
	lamp.light_energy = 5.0
	lamp.add_to_group(&"boss_hall_light")
	root.add_child(lamp)
	var ring := CSGCylinder3D.new()
	ring.name = "PlinthGlowRing"
	var ring_mat := StandardMaterial3D.new()
	ring_mat.emission_enabled = true
	ring_mat.emission_energy_multiplier = 1.6
	ring.material = ring_mat
	root.add_child(ring)
	var feel: Node = FeelScript.new()
	feel.set(&"auto_step", false)
	root.add_child(feel)
	var core: BossCore = CoreScene.instantiate()
	root.add_child(core)
	var player := DummyPlayer.new()
	player.position = Vector3(10.0, 0.0, 0.0)
	player.add_to_group(&"player")
	root.add_child(player)
	core.set_target(player)
	await _frames(2)
	Events.boss_started.emit([4, 3, 4] as Array[int])
	Events.boss_phase_changed.emit(3)
	for i: int in 50:
		feel.call(&"step", 0.01)
	if lamp.light_energy <= 0.0 or ring_mat.emission_energy_multiplier <= 0.0:
		fail("the hall should be lit while the boss lives")
	Events.boss_phase_changed.emit(4)
	Events.boss_defeated.emit()
	for i: int in 300:
		feel.call(&"step", 0.01)
	var glow: OmniLight3D = core.get(&"_glow_light")
	var shell: StandardMaterial3D = core.get(&"_shell_mat")
	# the tell lamp only exists while something glows (#798): gone is as dark as energy 0
	if (glow != null and glow.light_energy != 0.0) or shell.emission_energy_multiplier != 0.0:
		fail("the dead core should have no glow (light %s, shell %s)" % [glow, shell.emission_energy_multiplier])
	if lamp.light_energy != 0.0:
		fail("the hall lamps should fade to dark after the kill, energy %s" % lamp.light_energy)
	if ring_mat.emission_energy_multiplier != 0.0:
		fail("the plinth ring should go dark after the kill, energy %s" % ring_mat.emission_energy_multiplier)
	if core.attack(&"plasma"):
		fail("a dead core must not attack")
	var body: Node3D = core.get(&"_body")
	var yaw: float = body.rotation.y
	player.position = Vector3(-10.0, 0.0, 3.0)
	await _frames(30)
	if not is_equal_approx(body.rotation.y, yaw):
		fail("the dead core should stay still, it turned %s rad" % (body.rotation.y - yaw))
	# a restart of the fight (checkpoint resume) brings the glow and lamps back
	Events.boss_phase_changed.emit(3)
	for i: int in 10:
		feel.call(&"step", 0.01)
	if shell.emission_energy_multiplier <= 0.0:
		fail("a restart should relight the core")
	if lamp.light_energy <= 0.0 or ring_mat.emission_energy_multiplier <= 0.0:
		fail("a restart should relight the hall (lamp %s, ring %s)" % [lamp.light_energy, ring_mat.emission_energy_multiplier])
	_free(root)
	Engine.time_scale = 1.0


func test_the_real_halls_plinth_ring_goes_dark() -> void:
	var hall: Node = (load("res://levels/level5/l5_boss_heart.tscn") as PackedScene).instantiate()
	_tree().root.add_child(hall)
	var feel: Node = FeelScript.new()
	feel.set(&"auto_step", false)
	_tree().root.add_child(feel)
	await _frames(2)
	Events.boss_phase_changed.emit(4)
	Events.boss_defeated.emit()
	for i: int in 300:
		feel.call(&"step", 0.01)
	var ring := hall.find_child("BakedMesh_*_m_core_glow", true, false) as MeshInstance3D
	if ring == null:
		fail("the hall has no baked plinth ring")
	elif (ring.get_active_material(0) as BaseMaterial3D).emission_energy_multiplier != 0.0:
		fail("the hall's plinth ring still glows after the kill")
	elif (ring.mesh.surface_get_material(0) as BaseMaterial3D).emission_energy_multiplier <= 0.0:
		fail("the shared baked material was darkened: the next load of the hall would start dark")
	_free(feel)
	_free(hall)
	Engine.time_scale = 1.0
