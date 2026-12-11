extends RefCounted
## Headless tests for the parry feedback (#746): flash for 2 frames, one CLANG! for 0.4 s,
## +FULL only when the magazine rose, 0.3 trauma, parry_hitstop_s 0.15, and the flash options.

const FeedbackScene := preload("res://vfx/parry/parry_feedback.tscn")
const SettingsScript := preload("res://ui/options/settings.gd")
const CameraFeelScript := preload("res://vfx/impact_feel/camera_feel.gd")

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _spawn() -> ParryFeedback:
	var fx: ParryFeedback = FeedbackScene.instantiate()
	_tree().root.add_child(fx)
	fx.set_process(false)
	return fx


func _drop(node: Node) -> void:
	_tree().root.remove_child(node)
	node.free()


func test_hitstop_is_longer() -> void:
	_check(is_equal_approx(Tune.data.parry_hitstop_s, 0.15), "parry_hitstop_s is %f, want 0.15" % Tune.data.parry_hitstop_s)


func test_flash_lasts_two_frames() -> void:
	var fx := _spawn()
	_check(not fx.flash_visible(), "flash visible before a parry")
	Events.parry_succeeded.emit(null)
	_check(fx.flash_visible(), "flash not visible after parry_succeeded")
	fx.step(0.016)
	_check(fx.flash_visible(), "flash gone after 1 frame")
	fx.step(0.016)
	_check(not fx.flash_visible(), "flash still visible after 2 frames")
	_drop(fx)


func test_one_clang_for_0_4_s() -> void:
	var fx := _spawn()
	Events.parry_succeeded.emit(null)
	_check(fx.clang_count() == 1, "expected 1 CLANG!, got %d" % fx.clang_count())
	if fx.clang_count() == 1:
		_check(fx.clang_label(0).text == "CLANG!", "word is %s" % fx.clang_label(0).text)
	fx.step(0.3)
	_check(fx.clang_count() == 1, "CLANG! gone before 0.4 s")
	fx.step(0.15)
	_check(fx.clang_count() == 0, "CLANG! still there after 0.45 s")
	_drop(fx)


func test_plus_full_only_when_mag_rose() -> void:
	var fx := _spawn()
	Events.ammo_changed.emit(&"rifle", 5, 100)
	Events.parry_succeeded.emit(null)
	_check(not fx.full_visible(), "+FULL shown although the mag did not change")
	fx.step(1.0)
	Events.ammo_changed.emit(&"rifle", 30, 75)
	Events.parry_succeeded.emit(null)
	_check(fx.full_visible(), "+FULL not shown after the mag rose")
	fx.step(1.0)
	_check(not fx.full_visible(), "+FULL did not go away")
	_drop(fx)


func test_parry_requests_trauma() -> void:
	var fx := _spawn()
	var feel: CameraFeel = CameraFeelScript.new()
	_tree().root.add_child(feel)
	var before: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = 1.0
	feel.trauma = 0.0
	Events.parry_succeeded.emit(null)
	_check(is_equal_approx(feel.trauma, 0.3), "trauma is %f, want 0.3" % feel.trauma)
	Tune.data.impact_feel_intensity = before
	_drop(feel)
	_drop(fx)


func test_flash_options_turn_it_off() -> void:
	var fx := _spawn()
	Tune.data.parry_flash_enabled = false
	Events.parry_succeeded.emit(null)
	_check(not fx.flash_visible(), "flash visible with parry_flash_enabled off")
	Tune.data.parry_flash_enabled = true
	var settings: Settings = SettingsScript.shared()
	var prev: Variant = settings.get_value(&"reduce_flashing")
	settings.set_value(&"reduce_flashing", true)
	fx.step(1.0)
	Events.parry_succeeded.emit(null)
	_check(not fx.flash_visible(), "flash visible with reduce_flashing on")
	settings.set_value(&"reduce_flashing", prev)
	_drop(fx)
