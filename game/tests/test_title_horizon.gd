extends RefCounted
## #2191: the title's desert floor runs out to the horizon, so none of the sky's ground colour shows between
## them as a pale streak. Checked at the far corners the widest windows can see, at 1440 px tall.

const BackdropScene := preload("res://ui/menu/wasteland_backdrop.tscn")
const VIEW_HEIGHT_PX := 1440.0
const WIDEST_ASPECT := 32.0 / 9.0
const MAX_GAP_PX := 2.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## #2241: the dune's dips are closed to 1.3 degrees over the horizon, above the painted sky's pale band.
func test_dune_dips_hide_the_skys_pale_band() -> void:
	var backdrop: Node3D = BackdropScene.instantiate() as Node3D
	(Engine.get_main_loop() as SceneTree).root.add_child(backdrop)
	var camera := backdrop.get_node(^"BackdropCamera") as Camera3D
	var fill := backdrop.find_child("DuneFill", true, false) as MeshInstance3D
	if fill == null:
		fail("nothing closes the dune's dips")
	else:
		var box: AABB = fill.global_transform * fill.get_aabb()
		var over: float = rad_to_deg(atan((box.end.y - camera.global_position.y) / (camera.global_position.z - box.end.z)))
		if over < 1.3:
			fail("the dips are closed only to %.2f degrees over the horizon" % over)
	backdrop.free()


func test_floor_reaches_the_horizon() -> void:
	var backdrop: Node3D = BackdropScene.instantiate() as Node3D
	(Engine.get_main_loop() as SceneTree).root.add_child(backdrop)
	var camera := backdrop.get_node(^"BackdropCamera") as Camera3D
	var floor_mesh := backdrop.find_child("DesertFloor", true, false) as MeshInstance3D
	var box: AABB = floor_mesh.global_transform * floor_mesh.get_aabb()
	var half_tan: float = tan(deg_to_rad(camera.fov * 0.5))
	var distance: float = camera.global_position.z - box.position.z
	var height: float = camera.global_position.y - box.end.y
	var gap_px: float = height / distance / (2.0 * half_tan) * VIEW_HEIGHT_PX
	if gap_px > MAX_GAP_PX:
		fail("the floor ends %.1f px below the horizon (%.0f m out)" % [gap_px, distance])
	if distance >= camera.far:
		fail("the floor's far edge at %.0f m is clipped by the camera's far plane" % distance)
	var half_width: float = distance * half_tan * WIDEST_ASPECT
	if box.position.x > -half_width or box.end.x < half_width:
		fail("the floor is narrower than the view at its far edge (needs %.0f m each side)" % half_width)
	backdrop.free()
