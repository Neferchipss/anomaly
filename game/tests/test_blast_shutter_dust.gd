extends RefCounted
## Exit doors throw up drawn, ink-edged dust, not plain cream balls (#2262). Checked on the exit
## door of an assembled level (Dry Cistern), where the player actually sees it.

const LevelScene := preload("res://levels/level1/l1_a1_dry_cistern.tscn")
const DustShader := preload("res://vfx/landing/landing_dust.gdshader")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_exit_door_dust_is_the_inked_cloud() -> void:
	var level: Node = LevelScene.instantiate()
	var door := level.get_node_or_null("Arena/Doors/ExitDoor")
	var puff: CPUParticles3D = null
	if door != null:
		puff = door.get_node_or_null("OpenDustPuff") as CPUParticles3D
	if puff == null:
		fail("the level's ExitDoor must have an OpenDustPuff emitter")
		level.free()
		return
	if puff.mesh is SphereMesh:
		fail("OpenDustPuff still draws bare spheres")
	var quad := puff.mesh as QuadMesh
	if quad == null:
		fail("OpenDustPuff must draw billboard quads")
	else:
		var mat := quad.material as ShaderMaterial
		if mat == null or mat.shader != DustShader:
			fail("OpenDustPuff must use the inked landing_dust shader")
	if not puff.one_shot or puff.amount != 18 or not is_equal_approx(puff.lifetime, 0.65):
		fail("the burst must stay one-shot, 18 puffs, 0.65 s")
	level.free()
