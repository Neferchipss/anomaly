extends RefCounted
## Options > Quality drives the explosion, gore and gunfire effects and the comic grain/outline passes.

const SettingsScript := preload("res://ui/options/settings.gd")
const HUD := preload("res://ui/hud/hud.tscn")
const COMPOSITOR := preload("res://shaders/comic/comic_compositor.tres")
const TEST_PATH := "user://settings_quality_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _effects(root: Node) -> Array:
	return [root.get_node("Explosion"), root.get_node("Gore"), root.get_node("Gunfire")]


func test_quality_drives_effects_and_comic_passes() -> void:
	DirAccess.remove_absolute(TEST_PATH)
	var s := SettingsScript.new(TEST_PATH)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var ex: Node = load("res://vfx/explosion/explosion_vfx.tscn").instantiate()
	ex.name = "Explosion"
	var gore: Node = load("res://vfx/gore/gore_vfx.tscn").instantiate()
	gore.name = "Gore"
	var gun: Node = load("res://vfx/gunfire/gunfire_vfx.tscn").instantiate()
	gun.name = "Gunfire"
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.compositor = COMPOSITOR.duplicate(true)
	for n: Node in [ex, gore, gun, world]:
		root.add_child(n)
	var hud: Node = HUD.instantiate()
	tree.root.add_child(root)
	tree.root.add_child(hud)
	var comp: Compositor = world.compositor
	var outline: CompositorComicOutline = comp.compositor_effects[0]
	var grain: CompositorComicGrain = comp.compositor_effects[1]

	s.set_value(&"quality", "low")
	for e: Node in _effects(root):
		if not e.get(&"low_quality"):
			fail("%s must be low_quality on Low" % e.name)
	if grain.grain_enabled:
		fail("grain must be disabled on Low")
	if not outline.outline_enabled or outline.quality_preset != CompositorComicOutline.QualityPreset.LOW_ROBERTS_CROSS:
		fail("outline must stay on with the low preset on Low")

	# Newly spawned effects pick Low up too.
	var late: Node = load("res://vfx/gunfire/gunfire_vfx.tscn").instantiate()
	root.add_child(late)
	if not late.get(&"low_quality"):
		fail("a gunfire effect spawned on Low must be low_quality")

	s.set_value(&"quality", "high")
	for e: Node in _effects(root) + [late]:
		if e.get(&"low_quality"):
			fail("%s must be restored on High" % e.name)
	if not grain.grain_enabled:
		fail("grain must be back on High")
	if outline.quality_preset != CompositorComicOutline.QualityPreset.HIGH_SOBEL:
		fail("outline preset must be back to high on High")

	hud.free()
	root.free()
	DirAccess.remove_absolute(TEST_PATH)
