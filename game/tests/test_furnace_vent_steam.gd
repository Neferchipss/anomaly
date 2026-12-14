extends RefCounted
## The vent's steam is drawn puffs, not plain solids (#2222): no bare cylinder or sphere stands in for
## steam, and the 1.5 s warning is a much thinner plume than the live column.

const VentScene := preload("res://levels/props/furnace_vent.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _make_vent() -> FurnaceVent:
	var vent: FurnaceVent = VentScene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(vent)
	vent.set_physics_process(false)
	vent.auto_cycle = false
	return vent


func test_no_plain_solids_stand_in_for_steam() -> void:
	var vent := _make_vent()
	vent.set_phase(FurnaceVent.Phase.ACTIVE, 0.8)
	for child: Node in vent.get_children():
		var mi := child as MeshInstance3D
		if mi != null and (mi.mesh is CylinderMesh or mi.mesh is SphereMesh):
			fail("%s is a plain solid" % mi.name)
	for node_name: String in ["TellJets", "SteamColumn"]:
		var p := vent.get_node_or_null(node_name) as CPUParticles3D
		if p == null:
			fail("%s must be a particle emitter" % node_name)
		elif not (p.mesh is QuadMesh and (p.mesh as QuadMesh).material is ShaderMaterial):
			fail("%s must draw billboard puffs with the steam shader" % node_name)
	vent.free()


func test_warning_is_thin_and_column_is_fat() -> void:
	var vent := _make_vent()
	var jets := vent.get_node_or_null("TellJets") as CPUParticles3D
	var column := vent.get_node_or_null("SteamColumn") as CPUParticles3D
	if jets == null or column == null:
		fail("emitters missing")
		vent.free()
		return
	vent.set_phase(FurnaceVent.Phase.TELL, 0.9)
	if not jets.emitting or column.emitting:
		fail("the 1.5 s tell shows the jets only")
	var jet_width: float = jets.emission_sphere_radius + (jets.mesh as QuadMesh).size.x * 0.5
	var column_width: float = column.emission_sphere_radius + (column.mesh as QuadMesh).size.x * 0.5
	if jet_width > column_width * 0.45:
		fail("tell plume %.2f m is not clearly thinner than the column %.2f m" % [jet_width, column_width])
	vent.set_phase(FurnaceVent.Phase.ACTIVE, 0.5)
	if not column.emitting or jets.emitting:
		fail("the active phase shows the column only")
	var reach: float = column.initial_velocity_min * column.lifetime
	if reach < vent.column_height_m * 0.75:
		fail("column puffs reach only %.1f m of %.1f m" % [reach, vent.column_height_m])
	vent.set_phase(FurnaceVent.Phase.IDLE)
	if jets.emitting or column.emitting:
		fail("an idle vent makes no steam")
	vent.free()
