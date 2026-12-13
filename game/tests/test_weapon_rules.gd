extends RefCounted
## DESIGN → Weapons, checked on the real Multi-F gun (`game/weapons/multi_f/multi_f.gd`):
## the 0.35 s mode switch, a volley's fire cooldown running through a switch, the 2 s stowed reload,
## switching mid-reload, the pistol and rifle reload times, and which pistol weakpoint kill drops
## which ammo. Times are counted in physics frames and allowed one frame either way.

const PLAYER := "res://player/player.tscn"
const Damageable := preload("res://combat/damageable.gd")
## `_press` ticks one frame after the press is processed; the timers started by that press ran that frame too.
const TAP_TAIL := 1

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _gun: Node
var _drops: Node
var _frame: int = 0
var _dt: float = 1.0 / 60.0
var _shot_frames: Array[int] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_mode_switch_takes_0_35_seconds() -> void:
	if not await _setup():
		return
	await _press(&"mode_rifle")
	var frames: int = await _frames_switching()
	var secs: float = (frames + TAP_TAIL) * _dt
	if absf(secs - 0.35) > _dt:
		fail("[switch 0.35 s] switch took %.4f s (%d frames), expected 0.35 s" % [secs, frames])
	if _gun.call(&"current_mode") != &"rifle":
		fail("[switch 0.35 s] mode_rifle did not equip the rifle, got %s" % [_gun.call(&"current_mode")])
	_done()


func test_volley_cooldown_keeps_running_through_a_switch_away_and_back() -> void:
	if not await _setup():
		return
	_gun.call(&"set_mode", &"volley")
	await _ticks(3)
	_shot_frames.clear()
	await _press(&"fire")
	if _shot_frames.size() != 1:
		fail("[volley cooldown] first volley shot did not fire (%d shots)" % _shot_frames.size())
		_done()
		return
	# Away and back: 0.35 s each, so the cooldown has about 0.13 s left when the volley is back.
	await _press(&"mode_rifle")
	await _frames_switching()
	await _press(&"mode_volley")
	await _frames_switching()
	var guard: int = 0
	while _shot_frames.size() < 2 and guard < 120:
		await _press(&"fire")
		guard += 1
	if _shot_frames.size() < 2:
		fail("[volley cooldown] volley never fired again after the switch")
		_done()
		return
	var gap: float = (_shot_frames[1] - _shot_frames[0]) * _dt
	var cooldown: float = 1.0 / Tune.data.volley_fire_rate
	if gap < cooldown - _dt:
		fail("[volley cooldown] second volley came %.4f s after the first, before its %.4f s cooldown: a switch skipped the pump" % [gap, cooldown])
	if gap > cooldown + 2.0 * _dt:
		fail("[volley cooldown] second volley came %.4f s after the first, expected about %.4f s" % [gap, cooldown])
	_done()


func test_mode_put_away_empty_is_full_2_s_later_from_reserve() -> void:
	if not await _setup():
		return
	_gun.call(&"set_mode", &"volley")
	_gun.call(&"restore_ammo", {&"pistol": Vector2i(12, -1), &"rifle": Vector2i(40, 160), &"volley": Vector2i(0, 24)})
	await _press(&"mode_pistol") # the empty volley is put away here
	var frames: int = 0
	while frames < 200:
		await _tick()
		frames += 1
		if int(_gun.call(&"in_mag", &"volley")) > 0:
			break
	var secs: float = (frames + TAP_TAIL) * _dt
	if int(_gun.call(&"in_mag", &"volley")) <= 0:
		fail("[stowed reload 2 s] put-away volley never refilled")
	elif secs < 2.0 - _dt:
		fail("[stowed reload 2 s] put-away volley was full at %.4f s, must wait 2 s" % secs)
	elif absf(secs - 2.0) > _dt:
		fail("[stowed reload 2 s] put-away volley refilled at %.4f s, expected 2 s" % secs)
	var mag: int = _gun.call(&"in_mag", &"volley")
	var res: int = _gun.call(&"reserve", &"volley")
	if mag != Tune.data.volley_mag_size or res != Tune.data.volley_reserve_max - Tune.data.volley_mag_size:
		fail("[stowed reload 2 s] refill left volley %d/%d, expected %d/%d taken from reserve" % [
			mag, res, Tune.data.volley_mag_size, Tune.data.volley_reserve_max - Tune.data.volley_mag_size])
	_done()


func test_dry_stowed_gun_fills_when_ammo_is_picked_up() -> void:
	if not await _setup():
		return
	_gun.call(&"restore_ammo", {&"pistol": Vector2i(12, -1), &"rifle": Vector2i(0, 0), &"volley": Vector2i(8, 24)})
	_gun.call(&"set_mode", &"rifle")
	_gun.call(&"set_mode", &"pistol")
	for i: int in 160:
		await _tick()
	_gun.call(&"add_reserve", &"rifle", 20)
	var mag: int = _gun.call(&"in_mag", &"rifle")
	var res: int = _gun.call(&"reserve", &"rifle")
	if mag != 20 or res != 0:
		fail("[stowed reload] rifle stowed at 0/0 then given 20 is %d/%d, expected 20/0" % [mag, res])
	_done()


func test_switching_mid_reload_loses_no_reserve() -> void:
	if not await _setup():
		return
	_gun.call(&"set_mode", &"rifle")
	_gun.call(&"restore_ammo", {&"pistol": Vector2i(12, -1), &"rifle": Vector2i(30, 100), &"volley": Vector2i(6, 24)})
	await _press(&"reload")
	if not bool(_gun.call(&"is_reloading")):
		fail("[reload cancel] rifle reload did not start")
		_done()
		return
	await _ticks(20)
	await _press(&"mode_volley") # switch while the rifle is mid-reload
	if bool(_gun.call(&"is_reloading")):
		fail("[reload cancel] switching mid-reload did not cancel the reload")
	var mag: int = _gun.call(&"in_mag", &"rifle")
	var res: int = _gun.call(&"reserve", &"rifle")
	if mag != 30 or res != 100:
		fail("[reload cancel] switching mid-reload left rifle %d/%d, expected 30/100" % [mag, res])
	# The put-away rifle refills from reserve after 2 s: its 10 missing rounds move, none are lost.
	await _ticks(130)
	mag = _gun.call(&"in_mag", &"rifle")
	res = _gun.call(&"reserve", &"rifle")
	if mag + res != 130:
		fail("[reload cancel] rounds lost across a mid-reload switch: %d + %d, expected 130" % [mag, res])
	if mag != 40 or res != 90:
		fail("[stowed reload 2 s] rifle after its stowed refill is %d/%d, expected 40/90" % [mag, res])
	_done()


func test_pistol_reload_1_s_and_rifle_reload_1_6_s() -> void:
	if not await _setup():
		return
	_gun.call(&"restore_ammo", {&"pistol": Vector2i(11, -1), &"rifle": Vector2i(39, 100), &"volley": Vector2i(6, 24)})
	_gun.call(&"set_mode", &"pistol")
	await _press(&"reload")
	var pistol_frames: int = await _frames_reloading()
	var pistol_secs: float = (pistol_frames + TAP_TAIL) * _dt
	if absf(pistol_secs - 1.0) > _dt:
		fail("[pistol reload 1.0 s] pistol reload took %.4f s, expected 1.0 s" % pistol_secs)
	if int(_gun.call(&"in_mag", &"pistol")) != Tune.data.pistol_mag_size:
		fail("[pistol reload 1.0 s] pistol magazine not full after its reload")
	_gun.call(&"set_mode", &"rifle") # equips at once, so the rifle has no switch delay in the way
	await _press(&"reload")
	var rifle_frames: int = await _frames_reloading()
	var rifle_secs: float = (rifle_frames + TAP_TAIL) * _dt
	if absf(rifle_secs - 1.6) > _dt:
		fail("[rifle reload 1.6 s] rifle reload took %.4f s, expected 1.6 s" % rifle_secs)
	if int(_gun.call(&"in_mag", &"rifle")) != Tune.data.rifle_mag_size:
		fail("[rifle reload 1.6 s] rifle magazine not full after its reload")
	_done()


func test_pistol_weakpoint_kill_drops_shells_when_volley_is_emptier() -> void:
	if not await _setup():
		return
	var got: Dictionary = await _kill_and_collect(100, 3)
	if got.drops != 1 or got.kind != &"ammo_volley" or got.field != &"ammo_drop_volley_shells":
		fail("[drop +4 shells] volley emptier (rifle 100, volley 3): %d drops, %s via %s, expected 1 ammo_volley via ammo_drop_volley_shells" % [got.drops, got.kind, got.field])
	if got.volley != 4:
		fail("[drop +4 shells] volley reserve grew by %d, expected +4 shells" % got.volley)
	if got.rifle != 0:
		fail("[drop +4 shells] rifle reserve grew by %d with the volley emptier" % got.rifle)
	_done()


func test_pistol_weakpoint_kill_drops_rounds_when_rifle_is_emptier() -> void:
	if not await _setup():
		return
	var got: Dictionary = await _kill_and_collect(10, 20)
	if got.drops != 1 or got.kind != &"ammo_rifle" or got.field != &"ammo_drop_rifle_rounds":
		fail("[drop +20 rounds] rifle emptier (rifle 10, volley 20): %d drops, %s via %s, expected 1 ammo_rifle via ammo_drop_rifle_rounds" % [got.drops, got.kind, got.field])
	if got.rifle != 20:
		fail("[drop +20 rounds] rifle reserve grew by %d, expected +20 rounds" % got.rifle)
	if got.volley != 0:
		fail("[drop +20 rounds] volley reserve grew by %d with the rifle emptier" % got.volley)
	_done()


func test_pistol_weakpoint_kill_drops_nothing_when_both_are_full() -> void:
	if not await _setup():
		return
	var got: Dictionary = await _kill_and_collect(160, 24)
	if got.drops != 0:
		fail("[drop nothing] both big guns full, but %d drops appeared" % got.drops)
	if got.rifle != 0 or got.volley != 0:
		fail("[drop nothing] both big guns full, but reserves grew by rifle %d / volley %d" % [got.rifle, got.volley])
	_done()


func _setup() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if not ResourceLoader.exists(PLAYER):
		fail("%s does not exist" % PLAYER)
		return false
	_dt = 1.0 / Engine.physics_ticks_per_second
	_frame = 0
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	var found: Array = _player.find_children("MultiF", "", true, false)
	if found.is_empty():
		fail("player has no MultiF node")
		_done()
		return false
	_gun = found[0]
	_drops = _player.get_node("AmmoDrops")
	await _ticks(10)
	_gun.call(&"set_mode", &"pistol")
	_shot_frames.clear()
	Events.weapon_fired.connect(_on_fired)
	return true


func _done() -> void:
	for action: StringName in [&"fire", &"reload", &"mode_next", &"mode_prev", &"mode_pistol", &"mode_rifle", &"mode_volley"]:
		Input.action_release(action)
	if Events.weapon_fired.is_connected(_on_fired):
		Events.weapon_fired.disconnect(_on_fired)
	Engine.time_scale = 1.0
	if _world != null and is_instance_valid(_world):
		_world.get_parent().remove_child(_world)
		_world.free()


## One pistol weakpoint kill at the player's feet, then the pickup is left to be collected.
## Sets the big guns' reserves first; returns the drops seen, the pickup kind and amount field,
## and how much each big gun's reserve grew.
func _kill_and_collect(rifle_reserve: int, volley_reserve: int) -> Dictionary:
	_gun.call(&"set_mode", &"pistol")
	_gun.call(&"restore_ammo", {&"pistol": Vector2i(12, -1), &"rifle": Vector2i(40, rifle_reserve), &"volley": Vector2i(6, volley_reserve)})
	var rifle_before: int = _gun.call(&"reserve", &"rifle")
	var volley_before: int = _gun.call(&"reserve", &"volley")
	await _kill(_player.position, true)
	var drops: int = _drops.get_child_count()
	var kind: StringName = &""
	var field: StringName = &""
	if drops > 0:
		var pickup: Node = _drops.get_child(0)
		kind = pickup.get(&"pickup_kind")
		field = pickup.get(&"amount_field")
	await _ticks(5)
	return {
		"drops": drops,
		"kind": kind,
		"field": field,
		"rifle": int(_gun.call(&"reserve", &"rifle")) - rifle_before,
		"volley": int(_gun.call(&"reserve", &"volley")) - volley_before,
	}


func _kill(at: Vector3, by_weakpoint: bool) -> void:
	var enemy := Node3D.new()
	enemy.position = at
	var damageable := Damageable.new()
	enemy.add_child(damageable)
	_world.add_child(enemy)
	damageable.apply_damage(10000.0, null, by_weakpoint)
	enemy.free()
	await _ticks(1)
	Engine.time_scale = 1.0


func _tick() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.physics_frame
	_frame += 1


func _ticks(count: int) -> void:
	for i: int in count:
		await _tick()


## Taps an action the way test_multi_f_volley_switch.gd does: held for one physics frame, then a frame of rest.
func _press(action: StringName) -> void:
	Input.action_press(action)
	await _tick()
	Input.action_release(action)
	await _tick()


## Ticks while the gun is switching; returns how many frames that took.
func _frames_switching() -> int:
	var frames: int = 0
	while bool(_gun.call(&"is_switching")) and frames < 120:
		await _tick()
		frames += 1
	return frames


## Ticks while a reload runs; returns how many frames that took.
func _frames_reloading() -> int:
	var frames: int = 0
	while bool(_gun.call(&"is_reloading")) and frames < 300:
		await _tick()
		frames += 1
	return frames


func _on_fired(_mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	_shot_frames.append(_frame)
