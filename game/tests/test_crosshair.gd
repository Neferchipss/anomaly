extends RefCounted

const CROSSHAIR_SCENE := preload("res://ui/crosshair/crosshair.tscn")
const CrosshairScript := preload("res://ui/crosshair/crosshair.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_mode_switches_update_silhouette_and_resting_gap() -> void:
	var ch: CrosshairScript = await _spawn()

	Events.weapon_mode_changed.emit(&"pistol")
	if ch.current_mode != &"pistol":
		fail("expected mode pistol, got %s" % ch.current_mode)
	if not is_equal_approx(ch.get_resting_gap_px(), Tune.data.crosshair_pistol_gap_px):
		fail("pistol resting gap did not come from Tune.data")

	Events.weapon_mode_changed.emit(&"rifle")
	if ch.current_mode != &"rifle":
		fail("expected mode rifle, got %s" % ch.current_mode)
	if not is_equal_approx(ch.get_resting_gap_px(), Tune.data.crosshair_rifle_gap_px):
		fail("rifle resting gap did not come from Tune.data")

	Events.weapon_mode_changed.emit(&"volley")
	if ch.current_mode != &"volley":
		fail("expected mode volley, got %s" % ch.current_mode)
	if not is_equal_approx(ch.get_resting_gap_px(), Tune.data.crosshair_volley_gap_px):
		fail("volley resting gap did not come from Tune.data")
	if ch.get_resting_gap_px() <= Tune.data.crosshair_rifle_gap_px:
		fail("expected volley spread bracket gap wider than rifle gap")

	Events.weapon_mode_changed.emit(&"unknown_mode")
	if ch.current_mode != &"volley":
		fail("unknown weapon mode should be ignored, got %s" % ch.current_mode)

	_despawn(ch)


func test_weapon_fired_bloom_kick_and_decay() -> void:
	var ch: CrosshairScript = await _spawn()

	Events.weapon_mode_changed.emit(&"rifle")
	var resting: float = ch.get_resting_gap_px()
	Events.weapon_fired.emit(&"rifle", Vector3.ZERO, Vector3.FORWARD)
	if not is_equal_approx(ch.bloom_px, Tune.data.crosshair_rifle_bloom_kick_px):
		fail("expected rifle bloom kick %s, got %s" % [Tune.data.crosshair_rifle_bloom_kick_px, ch.bloom_px])
	if ch.get_effective_gap_px() <= resting:
		fail("expected effective gap > resting gap after firing")

	for _i: int in range(10):
		Events.weapon_fired.emit(&"rifle", Vector3.ZERO, Vector3.FORWARD)
	if ch.bloom_px > Tune.data.crosshair_bloom_max_px + 0.001:
		fail("bloom exceeded Tune.data.crosshair_bloom_max_px: %s" % ch.bloom_px)

	# Decay bloom back to resting state.
	var step_s: float = 0.016
	var total_s: float = Tune.data.crosshair_bloom_decay_s * 4.0
	var steps: int = int(ceilf(total_s / step_s))
	for _i: int in range(steps):
		ch._process(step_s)
	if not is_equal_approx(ch.bloom_px, 0.0):
		fail("expected bloom to settle back to 0.0, got %s" % ch.bloom_px)

	_despawn(ch)


func test_zero_damage_wall_hits_ignored() -> void:
	var ch: CrosshairScript = await _spawn()

	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 0.0, false, false)
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 0.0, true, true)
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, -5.0, false, false)

	if ch.is_hit_marker_active():
		fail("wall hit with damage <= 0 should not activate hit marker")
	if ch.hit_marker_kind != CrosshairScript.HitMarkerKind.NONE:
		fail("expected NONE marker on wall hit, got %s" % ch.hit_marker_kind)
	if ch.hit_marker_count != 0:
		fail("expected hit_marker_count 0 after wall hits, got %d" % ch.hit_marker_count)

	_despawn(ch)


func test_body_weakpoint_rage_and_kill_markers() -> void:
	var ch: CrosshairScript = await _spawn()

	# Body hit -> off-white marker
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 30.0, false, false)
	if not ch.is_hit_marker_active() or ch.hit_marker_kind != CrosshairScript.HitMarkerKind.BODY:
		fail("expected active BODY hit marker")
	if ch.get_hit_marker_color() != Color("f4ecdf"):
		fail("expected body hit colour #f4ecdf, got %s" % ch.get_hit_marker_color())
	if not is_equal_approx(ch.hit_marker_duration_s, Tune.data.crosshair_hit_duration_s):
		fail("body hit duration did not come from Tune.data")
	var body_scale: float = ch.get_hit_marker_scale()

	# Weakpoint hit -> hot amber marker, larger than body
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 75.0, true, false)
	if ch.hit_marker_kind != CrosshairScript.HitMarkerKind.WEAKPOINT:
		fail("expected WEAKPOINT hit marker")
	if ch.get_hit_marker_color() != Color("ffb21f"):
		fail("expected weakpoint hit colour #ffb21f, got %s" % ch.get_hit_marker_color())
	if not is_equal_approx(ch.hit_marker_duration_s, Tune.data.crosshair_weakpoint_duration_s):
		fail("weakpoint hit duration did not come from Tune.data")
	var weakpoint_scale: float = ch.get_hit_marker_scale()
	if weakpoint_scale <= body_scale:
		fail("expected weakpoint marker larger than body (%s <= %s)" % [weakpoint_scale, body_scale])

	# Rage shot -> larger #ff2d3a red flash
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 150.0, false, true)
	if ch.hit_marker_kind != CrosshairScript.HitMarkerKind.RAGE:
		fail("expected RAGE hit marker")
	if ch.get_hit_marker_color() != Color("ff2d3a"):
		fail("expected rage hit colour #ff2d3a, got %s" % ch.get_hit_marker_color())
	if not is_equal_approx(ch.hit_marker_duration_s, Tune.data.crosshair_kill_duration_s):
		fail("rage hit duration did not come from Tune.data")
	var rage_scale: float = ch.get_hit_marker_scale()
	if rage_scale <= weakpoint_scale:
		fail("expected rage marker larger than weakpoint (%s <= %s)" % [rage_scale, weakpoint_scale])

	# Kill confirmation -> large bone-white #f4ecdf flash (red is for Rage hits only)
	Events.enemy_killed.emit(null, true)
	if ch.hit_marker_kind != CrosshairScript.HitMarkerKind.KILL:
		fail("expected KILL hit marker")
	if not ch.hit_marker_by_weakpoint:
		fail("expected hit_marker_by_weakpoint true for weakpoint kill")
	if ch.get_hit_marker_color() != Color("f4ecdf"):
		fail("expected kill marker colour #f4ecdf, got %s" % ch.get_hit_marker_color())
	if not is_equal_approx(ch.hit_marker_duration_s, Tune.data.crosshair_kill_duration_s):
		fail("kill duration did not come from Tune.data")

	# Fades back to NONE after duration elapses.
	ch._process(Tune.data.crosshair_kill_duration_s + 0.05)
	if ch.is_hit_marker_active() or ch.hit_marker_kind != CrosshairScript.HitMarkerKind.NONE:
		fail("expected hit marker to expire back to NONE")

	_despawn(ch)


func test_same_frame_priority_keeps_highest_tier() -> void:
	var ch: CrosshairScript = await _spawn()

	# Volley shot: weakpoint pellet followed by body pellet in the same frame stays WEAKPOINT.
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 35.0, true, false)
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 14.0, false, false)
	if ch.hit_marker_kind != CrosshairScript.HitMarkerKind.WEAKPOINT:
		fail("body pellet in same frame should not downgrade WEAKPOINT marker")

	# Kill followed by trailing body pellet in the same frame stays KILL.
	Events.enemy_killed.emit(null, false)
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.UP, 14.0, false, false)
	if ch.hit_marker_kind != CrosshairScript.HitMarkerKind.KILL:
		fail("body pellet in same frame should not downgrade KILL marker")

	_despawn(ch)


func _spawn() -> CrosshairScript:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var ch: CrosshairScript = CROSSHAIR_SCENE.instantiate() as CrosshairScript
	tree.root.add_child(ch)
	await tree.process_frame
	return ch


func _despawn(ch: CrosshairScript) -> void:
	ch.get_parent().remove_child(ch)
	ch.free()
