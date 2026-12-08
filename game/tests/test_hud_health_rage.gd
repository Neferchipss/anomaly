extends RefCounted

const HUD := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_health_segments_partial_remainder() -> void:
	var hud: Node = await _spawn()
	var health_panel: Node = hud.get_node("%HealthPanel")

	Events.player_health_changed.emit(60.0, 100.0)
	var fills: Array[float] = health_panel.call("get_segment_fills")
	if fills.size() != 4:
		fail("expected 4 health segments, got %d" % fills.size())
	elif (
		not is_equal_approx(fills[0], 1.0)
		or not is_equal_approx(fills[1], 1.0)
		or not is_equal_approx(fills[2], 0.4)
		or not is_equal_approx(fills[3], 0.0)
	):
		fail("expected fills [1.0, 1.0, 0.4, 0.0] for 60/100, got %s" % [fills])

	var full_count: int = int(health_panel.call("get_full_segment_count"))
	var partial_count: int = int(health_panel.call("get_partial_segment_count"))
	if full_count != 2 or partial_count != 1:
		fail("expected 2 full + 1 partial segments for 60/100, got %d full + %d partial" % [full_count, partial_count])

	var value_label: Label = health_panel.get_node("%HealthValueLabel") as Label
	if value_label.text != "60":
		fail("expected HealthValueLabel '60', got '%s'" % value_label.text)

	Events.player_health_changed.emit(100.0, 100.0)
	if int(health_panel.call("get_full_segment_count")) != 4 or int(health_panel.call("get_partial_segment_count")) != 0:
		fail("expected 4 full + 0 partial segments for 100/100")

	Events.player_health_changed.emit(0.0, 100.0)
	if int(health_panel.call("get_full_segment_count")) != 0 or int(health_panel.call("get_partial_segment_count")) != 0:
		fail("expected 0 full + 0 partial segments for 0/100")

	_despawn(hud)


func test_player_damaged_triggers_red_flash() -> void:
	var hud: Node = await _spawn()
	var health_panel: Node = hud.get_node("%HealthPanel")
	var edge_fx: Node = hud.get_node("%ScreenEdgeFx")

	if bool(health_panel.call("is_damage_flashing")) or bool(edge_fx.call("is_damage_flashing")):
		fail("expected no damage flash before player_damaged")

	Events.player_damaged.emit(20.0, 80.0, null)
	if not bool(health_panel.call("is_damage_flashing")):
		fail("HealthPanel did not start red damage flash on player_damaged")
	if not bool(edge_fx.call("is_damage_flashing")):
		fail("ScreenEdgeFx did not start red damage flash on player_damaged")

	_despawn(hud)


func test_rage_changed_segments_and_ready_prompt() -> void:
	var hud: Node = await _spawn()
	var rage_bar: Node = hud.get_node("%RageBar")

	Events.rage_changed.emit(60.0)
	var fills: Array[float] = rage_bar.call("get_segment_fills")
	if (
		fills.size() != 4
		or not is_equal_approx(fills[0], 1.0)
		or not is_equal_approx(fills[1], 1.0)
		or not is_equal_approx(fills[2], 0.4)
		or not is_equal_approx(fills[3], 0.0)
	):
		fail("expected rage fills [1.0, 1.0, 0.4, 0.0] at 60, got %s" % [fills])
	if bool(rage_bar.call("is_ready_prompt_visible")) or bool(rage_bar.call("is_flashing")):
		fail("ready prompt and flash must stay off at 60 Rage")

	Events.rage_changed.emit(100.0)
	if not bool(rage_bar.call("is_ready")):
		fail("expected RageBar is_ready() true at 100")
	if not bool(rage_bar.call("is_flashing")):
		fail("expected RageBar is_flashing() true at 100")
	if not bool(rage_bar.call("is_ready_prompt_visible")):
		fail("expected ready prompt visible at 100 Rage")
	var prompt_text: String = String(rage_bar.call("get_ready_prompt_text"))
	if prompt_text != "RAGE READY — Q":
		fail("expected ready prompt 'RAGE READY — Q', got '%s'" % prompt_text)

	Events.rage_changed.emit(50.0)
	if bool(rage_bar.call("is_ready_prompt_visible")) or bool(rage_bar.call("is_flashing")):
		fail("expected ready prompt and flash to turn off below 100 Rage")

	_despawn(hud)


func test_rage_ready_prompt_reads_rebound_key_from_input_map() -> void:
	var saved_events: Array[InputEvent] = InputMap.action_get_events(&"rage").duplicate()
	var hud: Node = await _spawn()
	var rage_bar: Node = hud.get_node("%RageBar")

	InputMap.action_erase_events(&"rage")
	var key_ev := InputEventKey.new()
	key_ev.physical_keycode = KEY_F
	InputMap.action_add_event(&"rage", key_ev)

	Events.rage_changed.emit(100.0)
	var prompt_text: String = String(rage_bar.call("get_ready_prompt_text"))
	if prompt_text != "RAGE READY — F":
		fail("expected rebound ready prompt 'RAGE READY — F', got '%s'" % prompt_text)

	InputMap.action_erase_events(&"rage")
	for ev: InputEvent in saved_events:
		InputMap.action_add_event(&"rage", ev)
	_despawn(hud)


func test_rage_activated_and_ended_transitions() -> void:
	var hud: Node = await _spawn()
	var rage_bar: Node = hud.get_node("%RageBar")
	var edge_fx: Node = hud.get_node("%ScreenEdgeFx")

	Events.rage_changed.emit(100.0)
	Events.rage_activated.emit()
	if not bool(rage_bar.call("is_active")):
		fail("expected RageBar active after rage_activated")
	if bool(rage_bar.call("is_ready_prompt_visible")):
		fail("ready prompt should hide while Rage is active")
	if not bool(rage_bar.call("is_active_prompt_visible")):
		fail("active banner should be visible while Rage is active")
	if not bool(edge_fx.call("is_rage_active")):
		fail("ScreenEdgeFx should show active state between rage_activated and rage_ended")

	# Draining rage during active window stays in active state until rage_ended.
	Events.rage_changed.emit(40.0)
	if not bool(rage_bar.call("is_active")):
		fail("RageBar must remain active until rage_ended even as rage drains")

	Events.rage_ended.emit()
	if bool(rage_bar.call("is_active")) or bool(rage_bar.call("is_active_prompt_visible")):
		fail("RageBar must exit active state on rage_ended")
	if bool(edge_fx.call("is_rage_active")):
		fail("ScreenEdgeFx must clear active state on rage_ended")

	_despawn(hud)


func test_hud_panels_do_not_overlap_or_enter_center_third() -> void:
	var hud: Node = await _spawn()
	var root: Control = hud.get_node("%Root") as Control
	var health_panel: Control = hud.get_node("%HealthPanel") as Control
	var rage_bar: Control = hud.get_node("%RageBar") as Control
	var ammo_panel: Control = root.get_node("AmmoPanel") as Control

	# Force design layout size (1280x720) to verify anchored rects deterministically headless.
	root.size = Vector2(1280.0, 720.0)
	await (Engine.get_main_loop() as SceneTree).process_frame

	var r_health: Rect2 = health_panel.get_rect()
	var r_rage: Rect2 = rage_bar.get_rect()
	var r_ammo: Rect2 = ammo_panel.get_rect()
	var center_third := Rect2(426.0, 240.0, 428.0, 240.0)

	if r_health.intersects(r_rage):
		fail("HealthPanel %s overlaps RageBar %s" % [r_health, r_rage])
	if r_rage.intersects(r_ammo):
		fail("RageBar %s overlaps AmmoPanel %s" % [r_rage, r_ammo])
	if r_health.intersects(r_ammo):
		fail("HealthPanel %s overlaps AmmoPanel %s" % [r_health, r_ammo])
	for pair: Array in [["HealthPanel", r_health], ["RageBar", r_rage], ["AmmoPanel", r_ammo]]:
		var rect: Rect2 = pair[1]
		if rect.intersects(center_third):
			fail("%s %s intersects center third %s" % [pair[0], rect, center_third])

	_despawn(hud)


func _spawn() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hud: Node = HUD.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	return hud


func _despawn(hud: Node) -> void:
	hud.get_parent().remove_child(hud)
	hud.free()
