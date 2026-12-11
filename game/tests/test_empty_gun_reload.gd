extends RefCounted
## #739: an empty gun clicks and reloads (or swaps); every reload is announced on `Events` and heard.

const PLAYER := "res://player/player.tscn"
const HUD_SCENE := preload("res://ui/hud/hud.tscn")
const WeaponAudioScript := preload("res://audio/weapons/weapon_audio.gd")

var _failed: Array[String] = []
var _log: Array[String] = []
var _world: Node3D
var _player: Node3D
var _gun: Node
var _audio: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func _on_started(mode: StringName, seconds: float) -> void:
	_log.append("reload_started:%s:%.2f" % [mode, seconds])


func _on_finished(mode: StringName) -> void:
	_log.append("reload_finished:%s" % mode)


func _on_cancelled(mode: StringName) -> void:
	_log.append("reload_cancelled:%s" % mode)


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_gun = _player.get_node("Camera/MultiF")
	_audio = _gun.find_child("*", true, false)
	for child: Node in _gun.get_children():
		if child is WeaponAudioScript:
			_audio = child
	_player.get_node("ToolUnlocks").call(&"unlock", &"volley")
	await _ticks(6)
	_log.clear()
	Events.reload_started.connect(_on_started)
	Events.reload_finished.connect(_on_finished)
	Events.reload_cancelled.connect(_on_cancelled)


func _teardown() -> void:
	Input.action_release(&"fire")
	for pair: Array in [
		[Events.reload_started, _on_started],
		[Events.reload_finished, _on_finished],
		[Events.reload_cancelled, _on_cancelled],
	]:
		var sig: Signal = pair[0]
		var handler: Callable = pair[1]
		if sig.is_connected(handler):
			sig.disconnect(handler)
	if _world != null:
		_world.get_parent().remove_child(_world)
		_world.free()
		_world = null


func _tap_fire() -> void:
	Input.action_press(&"fire")
	await _ticks(1)
	Input.action_release(&"fire")
	await _ticks(1)


func test_empty_pistol_clicks_and_reloads_on_the_press_and_finishes_on_time() -> void:
	await _setup()
	_gun.call(&"restore_ammo", {&"pistol": Vector2i(0, -1)})
	await _ticks(2)
	_log.clear()
	if _audio == null:
		fail("no WeaponAudio under the gun")
	else:
		_audio.call(&"reset_stats")
	Input.action_press(&"fire")
	await _ticks(2)
	Input.action_release(&"fire")
	if _log.is_empty() or not _log[0].begins_with("reload_started:pistol:"):
		fail("empty pistol press did not emit reload_started, log %s" % [_log])
	if _audio != null and _audio.call(&"get_dry_play_count") != 1:
		fail("empty press did not play the dry click")
	if _audio != null and _audio.call(&"get_last_cue") != &"mag_out" and _audio.call(&"get_last_cue") != &"dry_click":
		fail("unexpected last cue %s" % _audio.call(&"get_last_cue"))
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	var ticks: int = 0
	var limit: int = int((Tune.data.pistol_reload_s + 1.0) / dt)
	while not _log.has("reload_finished:pistol") and ticks < limit:
		await _ticks(1)
		ticks += 1
	var elapsed: float = float(ticks) * dt
	if not _log.has("reload_finished:pistol"):
		fail("reload_finished never fired, log %s" % [_log])
	elif absf(elapsed - Tune.data.pistol_reload_s) > 3.0 * dt:
		fail("reload took %.3f s, expected %.2f s" % [elapsed, Tune.data.pistol_reload_s])
	if _audio != null and _audio.call(&"get_last_cue") != &"mag_in":
		fail("finishing the reload did not play mag_in, got %s" % _audio.call(&"get_last_cue"))
	if int(_gun.call(&"in_mag", &"pistol")) != Tune.data.pistol_mag_size:
		fail("pistol magazine not refilled")
	print("EVENT ORDER (pistol dry-fire): ", _log)
	_teardown()


func test_empty_rifle_without_reserve_swaps_within_a_third_of_a_second() -> void:
	await _setup()
	_gun.call(&"set_mode", &"rifle")
	_gun.call(&"restore_ammo", {&"rifle": Vector2i(0, 0)})
	await _ticks(2)
	_log.clear()
	await _tap_fire()
	if _log.size() > 0:
		fail("empty rifle with no reserve started a reload: %s" % [_log])
	var ticks: int = 0
	while _gun.call(&"current_mode") == &"rifle" and ticks < 60:
		await _ticks(1)
		ticks += 1
	var elapsed: float = float(ticks + 2) / float(Engine.physics_ticks_per_second)
	var mode: StringName = _gun.call(&"current_mode")
	if mode == &"rifle" or elapsed > 0.3:
		fail("rifle did not swap within 0.3 s (mode %s after %.2f s)" % [mode, elapsed])
	elif int(_gun.call(&"in_mag", mode)) <= 0 and int(_gun.call(&"reserve", mode)) == 0:
		fail("swapped to %s, which has no ammo" % mode)
	_teardown()


func test_volley_reload_is_cancelled_by_a_trigger_press() -> void:
	await _setup()
	_gun.call(&"set_mode", &"volley")
	if _gun.call(&"current_mode") != &"volley":
		fail("could not equip the volley gun")
		_teardown()
		return
	await _ticks(2)
	for i: int in 2:
		await _tap_fire()
		await _ticks(40)
	_gun.call(&"reload")
	if not bool(_gun.call(&"is_reloading")):
		fail("volley did not start reloading")
	_log.clear()
	await _tap_fire()
	if bool(_gun.call(&"is_reloading")):
		fail("trigger press did not cancel the volley reload")
	if not _log.has("reload_cancelled:volley"):
		fail("no reload_cancelled event, log %s" % [_log])
	_teardown()


func test_mag_label_pulses_at_a_quarter_magazine_and_status_texts() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var hud: Node = HUD_SCENE.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	Events.weapon_mode_changed.emit(&"pistol")
	Events.ammo_changed.emit(&"pistol", 3, -1)
	if not hud.call(&"is_mag_pulsing"):
		fail("pistol at 3 rounds should pulse")
	Events.ammo_changed.emit(&"pistol", 4, -1)
	if hud.call(&"is_mag_pulsing"):
		fail("pistol at 4 rounds should not pulse")
	Events.ammo_changed.emit(&"pistol", 0, -1)
	if not str(hud.call(&"status_text")).ends_with("RELOAD"):
		fail("empty magazine should show 'R RELOAD', got '%s'" % hud.call(&"status_text"))
	Events.reload_started.emit(&"pistol", 1.0)
	if hud.call(&"status_text") != "RELOADING":
		fail("expected RELOADING, got '%s'" % hud.call(&"status_text"))
	Events.reload_finished.emit(&"pistol")
	Events.weapon_mode_changed.emit(&"rifle")
	Events.ammo_changed.emit(&"rifle", 0, 0)
	if hud.call(&"status_text") != "EMPTY - SWAP":
		fail("expected EMPTY - SWAP, got '%s'" % hud.call(&"status_text"))
	hud.get_parent().remove_child(hud)
	hud.free()
