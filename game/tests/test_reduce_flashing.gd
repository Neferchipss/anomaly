extends RefCounted
## Headless tests for Reduce Flashing accessibility option (Task #691).
## Verifies: default off (full alpha within 0.1 s), reduced on (<= 50% peak, >= 0.3 s ramp-up),
## Rage-ready flash & screen-edge FX <= 2 Hz, live toggling, Options > GAMEPLAY row, and save/load.

const SettingsScript := preload("res://ui/options/settings.gd")
const OptionsMenuScript := preload("res://ui/options/options_menu.gd")
const ScreenEdgeFxScript := preload("res://ui/hud/screen_edge_fx.gd")
const HealthPanelScene := preload("res://ui/hud/health_panel.tscn")
const RageBarScene := preload("res://ui/hud/rage_bar.tscn")

const TEST_SETTINGS_PATH := "user://test_reduce_flashing_settings.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_damage_flash_off_reaches_full_within_0_1s() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var s := SettingsScript.shared()
	s.set_value(&"reduce_flashing", false)

	var edge := ScreenEdgeFxScript.new()
	var panel: Control = HealthPanelScene.instantiate() as Control
	tree.root.add_child(edge)
	tree.root.add_child(panel)
	await tree.process_frame

	edge.trigger_damage_flash()
	panel.call(&"trigger_damage_flash")

	# With option off, full alpha (1.0) is reached immediately (well within 0.1 s).
	if edge.get_damage_alpha() < 0.99:
		fail("ScreenEdgeFx off: expected full alpha ~1.0 within 0.1 s, got %.3f" % edge.get_damage_alpha())
	if float(panel.call(&"get_damage_flash_alpha")) < 0.99:
		fail("HealthPanel off: expected full alpha ~1.0 within 0.1 s, got %.3f" % float(panel.call(&"get_damage_flash_alpha")))

	_cleanup(tree, [edge, panel])


func test_damage_flash_on_peaks_half_and_takes_at_least_0_3s() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var s := SettingsScript.shared()
	s.set_value(&"reduce_flashing", true)

	var edge := ScreenEdgeFxScript.new()
	var panel: Control = HealthPanelScene.instantiate() as Control
	tree.root.add_child(edge)
	tree.root.add_child(panel)
	await tree.process_frame

	edge.trigger_damage_flash()
	panel.call(&"trigger_damage_flash")

	var dt: float = 0.05
	var edge_peak: float = 0.0
	var edge_peak_t: float = 0.0
	var panel_peak: float = 0.0
	var panel_peak_t: float = 0.0
	var elapsed: float = 0.0

	for _i: int in range(20):
		elapsed += dt
		edge._process(dt)
		panel._process(dt)
		var ea: float = edge.get_damage_alpha()
		var pa: float = float(panel.call(&"get_damage_flash_alpha"))
		if ea > edge_peak + 0.0001:
			edge_peak = ea
			edge_peak_t = elapsed
		if pa > panel_peak + 0.0001:
			panel_peak = pa
			panel_peak_t = elapsed

	if edge_peak > 0.501 or edge_peak < 0.45:
		fail("ScreenEdgeFx on: expected peak <= 0.50 (~0.5), got %.3f" % edge_peak)
	if edge_peak_t < 0.30 - 0.001:
		fail("ScreenEdgeFx on: peaked too fast at %.2f s (expected >= 0.30 s)" % edge_peak_t)
	if panel_peak > 0.501 or panel_peak < 0.45:
		fail("HealthPanel on: expected peak <= 0.50 (~0.5), got %.3f" % panel_peak)
	if panel_peak_t < 0.30 - 0.001:
		fail("HealthPanel on: peaked too fast at %.2f s (expected >= 0.30 s)" % panel_peak_t)

	# Edge FX Rage pulse never strobes faster than 2 Hz.
	if edge.get_rage_pulse_hz() > 2.0:
		fail("ScreenEdgeFx Rage pulse %.2f Hz exceeds 2.0 Hz cap" % edge.get_rage_pulse_hz())

	s.set_value(&"reduce_flashing", false)
	_cleanup(tree, [edge, panel])


func test_rage_ready_flash_and_live_toggle() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var s := SettingsScript.shared()
	s.set_value(&"reduce_flashing", false)

	var edge := ScreenEdgeFxScript.new()
	var rage_bar: Control = RageBarScene.instantiate() as Control
	tree.root.add_child(edge)
	tree.root.add_child(rage_bar)
	await tree.process_frame

	# Start damage flash with option OFF -> alpha = 1.0, then toggle ON live -> clamps to <= 0.5 immediately.
	edge.trigger_damage_flash()
	if edge.get_damage_alpha() < 0.99:
		fail("expected alpha 1.0 before live toggle")
	s.set_value(&"reduce_flashing", true)
	if edge.get_damage_alpha() > 0.501:
		fail("live toggle ON did not clamp active damage flash alpha (got %.3f)" % edge.get_damage_alpha())

	# Rage-ready flash with option ON starts at 0.0, peaks <= 0.5 after >= 0.3 s.
	rage_bar.call(&"set_rage", 100.0)
	if float(rage_bar.call(&"get_flash_amount")) > 0.01:
		fail("RageBar ready flash snapped instead of fading in (got %.3f)" % float(rage_bar.call(&"get_flash_amount")))
	var peak: float = 0.0
	var peak_t: float = 0.0
	var elapsed: float = 0.0
	for _i: int in range(14):
		elapsed += 0.05
		rage_bar._process(0.05)
		var amt: float = float(rage_bar.call(&"get_flash_amount"))
		if amt > peak + 0.0001:
			peak = amt
			peak_t = elapsed
	if peak > 0.501 or peak < 0.45:
		fail("RageBar ready flash peak expected ~0.50, got %.3f" % peak)
	if peak_t < 0.30 - 0.001:
		fail("RageBar ready flash peaked too fast at %.2f s (expected >= 0.30 s)" % peak_t)

	# Live toggle OFF restores immediate full damage flash on next trigger.
	s.set_value(&"reduce_flashing", false)
	edge.trigger_damage_flash()
	if edge.get_damage_alpha() < 0.99:
		fail("live toggle OFF did not restore full damage flash (got %.3f)" % edge.get_damage_alpha())

	_cleanup(tree, [edge, rage_bar])


func test_settings_save_load_and_options_row() -> void:
	if FileAccess.file_exists(TEST_SETTINGS_PATH):
		DirAccess.remove_absolute(TEST_SETTINGS_PATH)

	var s1 := SettingsScript.new(TEST_SETTINGS_PATH)
	if s1.get_value(&"reduce_flashing") != false:
		fail("reduce_flashing should default to false")
	s1.set_value(&"reduce_flashing", true)

	var s2 := SettingsScript.new(TEST_SETTINGS_PATH)
	s2.load_and_apply()
	if s2.get_value(&"reduce_flashing") != true:
		fail("reduce_flashing did not round-trip through settings.cfg")

	# Verify Options > GAMEPLAY includes REDUCE FLASHING toggle.
	var found_row: bool = false
	for row: Array in OptionsMenuScript.ROWS["GAMEPLAY"]:
		if row[0] == &"reduce_flashing" and String(row[1]) == "REDUCE FLASHING" and String(row[2]) == "toggle":
			found_row = true
			break
	if not found_row:
		fail("Options > GAMEPLAY missing REDUCE FLASHING toggle row")

	if FileAccess.file_exists(TEST_SETTINGS_PATH):
		DirAccess.remove_absolute(TEST_SETTINGS_PATH)


func _cleanup(tree: SceneTree, nodes: Array[Node]) -> void:
	for n: Node in nodes:
		if n.get_parent() == tree.root:
			tree.root.remove_child(n)
		n.free()
