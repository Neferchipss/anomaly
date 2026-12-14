extends RefCounted
## #745: a Rage shot shows its pre-clamp damage ("200!" + OVERKILL), kills have a bone-white marker
## and a short sting, and Rage gain still uses the clamped number.

const DAMAGE_NUMBERS_SCENE := preload("res://ui/damage_numbers/damage_numbers.tscn")
const CROSSHAIR_SCENE := preload("res://ui/crosshair/crosshair.tscn")
const CombatAudioScene := preload("res://audio/combat_audio.tscn")
const DamageNumbersScript := preload("res://ui/damage_numbers/damage_numbers.gd")
const DamageNumberScript := preload("res://ui/damage_numbers/damage_number.gd")
const CrosshairScript := preload("res://ui/crosshair/crosshair.gd")
const RageScript := preload("res://player/rage.gd")
const KITE_SCENE := "res://enemies/scrap_kite/scrap_kite.tscn"

var _failed: Array[String] = []
var _cues: Array = []
var _dbs: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


## Same order the gun uses: announce `hit_landed` with the clamped preview, then apply the damage.
func _shoot(target: Node3D, health: Damageable, raw: float, weak: bool, rage: bool) -> void:
	Events.hit_landed.emit(target, Vector3(0.0, 1.5, -4.0), Vector3.BACK, health.damage_for(raw, weak), weak, rage)
	health.apply_damage(raw, null, weak)


func _target(hp: float, world: Node3D) -> Array:
	var target := Node3D.new()
	var health := Damageable.new()
	health.max_health = hp
	target.add_child(health)
	world.add_child(target)
	return [target, health]


func test_rage_shot_shows_full_damage_with_bang_and_overkill() -> void:
	var ctx: Dictionary = await _spawn_numbers()
	var dn: DamageNumbersScript = ctx["dn"]
	var pair: Array = _target(60.0, ctx["world"])
	_shoot(pair[0], pair[1], 200.0, false, true)
	var active: Array[DamageNumberScript] = dn.get_active_numbers()
	if active.size() != 1:
		fail("expected 1 popup, got %d" % active.size())
	else:
		if active[0].label.text != "200!":
			fail("expected '200!', got '%s'" % active[0].label.text)
		if not active[0].tag_label.visible or active[0].tag_label.text != "OVERKILL":
			fail("expected OVERKILL tag on a 200 hit vs 60 HP")
		if active[0].tag_label.label_settings.font_color.is_equal_approx(DamageNumberScript.COLOR_WEAKPOINT):
			fail("a body hit's OVERKILL must not use the weakpoint amber")
		if not is_equal_approx(active[0].total_damage, 60.0):
			fail("total_damage must stay the clamped 60, got %s" % active[0].total_damage)
	_despawn(ctx)


func test_pistol_kill_shows_clamped_number_without_overkill() -> void:
	var ctx: Dictionary = await _spawn_numbers()
	var dn: DamageNumbersScript = ctx["dn"]
	var pair: Array = _target(60.0, ctx["world"])
	_shoot(pair[0], pair[1], 60.0, false, false)
	var active: Array[DamageNumberScript] = dn.get_active_numbers()
	if active.size() != 1:
		fail("expected 1 popup, got %d" % active.size())
	else:
		if active[0].label.text != "60":
			fail("expected '60', got '%s'" % active[0].label.text)
		if active[0].tag_label.visible:
			fail("a 60 damage kill on 60 HP is not OVERKILL")
	_despawn(ctx)


## Hot Volley asks for 1000x the health left: the popup shows the health it took, not "60000!".
func test_instant_kill_shows_the_health_it_took() -> void:
	var ctx: Dictionary = await _spawn_numbers()
	var dn: DamageNumbersScript = ctx["dn"]
	var pair: Array = _target(60.0, ctx["world"])
	var health: Damageable = pair[1]
	health.instant_kill_hit = true
	_shoot(pair[0], health, 60000.0, false, false)
	var active: Array[DamageNumberScript] = dn.get_active_numbers()
	if active.size() != 1:
		fail("expected 1 popup, got %d" % active.size())
	elif active[0].label.text != "60" or active[0].tag_label.visible:
		fail("an instant kill on 60 HP should read '60' with no tag, got '%s'" % active[0].label.text)
	_despawn(ctx)


func test_killing_blow_over_the_health_left_shows_raw() -> void:
	var ctx: Dictionary = await _spawn_numbers()
	var dn: DamageNumbersScript = ctx["dn"]
	var pair: Array = _target(100.0, ctx["world"])
	_shoot(pair[0], pair[1], 90.0, false, false)
	dn.clear_all()
	_shoot(pair[0], pair[1], 40.0, false, false) # 10 left: 40 is 4x
	var active: Array[DamageNumberScript] = dn.get_active_numbers()
	if active.size() != 1 or active[0].label.text != "40!":
		fail("expected '40!' on a killing blow, got %d popups" % active.size())
	elif not active[0].tag_label.visible:
		fail("expected OVERKILL on a killing blow at 4x the health left")
	_despawn(ctx)


func test_rage_gain_uses_the_clamped_damage() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	tree.root.add_child(world)
	var rage: Node = RageScript.new()
	world.add_child(rage)
	var pair: Array = _target(20.0, world)
	_shoot(pair[0], pair[1], 500.0, true, true)
	# plus the D-008 bonus for the weakpoint kill
	var expected: float = minf(20.0 * Tune.data.rage_gain_per_weakpoint_damage
			+ Tune.data.rage_gain_weakpoint_kill, Tune.data.rage_max)
	if not is_equal_approx(rage.meter, expected):
		fail("Rage gain should use the clamped 20 damage: expected %s, got %s" % [expected, rage.meter])
	world.get_parent().remove_child(world)
	world.free()


func test_damaged_raw_signal_carries_the_unclamped_amount() -> void:
	var health := Damageable.new()
	health.max_health = 60.0
	var seen: Array = []
	health.damaged_raw.connect(_collect_raw.bind(seen))
	var dealt: float = health.apply_damage(200.0, null)
	if dealt != 60.0 or seen != [[200.0, 60.0, 60.0, false]]:
		fail("dealt %s, damaged_raw %s" % [dealt, seen])
	health.free()


func _collect_raw(raw: float, dealt: float, before: float, _s: Node, weak: bool, seen: Array) -> void:
	seen.append([raw, dealt, before, weak])


func test_kill_marker_colours() -> void:
	var ch: CrosshairScript = await _spawn_crosshair()
	Events.enemy_killed.emit(null, false)
	if ch.get_hit_marker_color() != Color("f4ecdf"):
		fail("normal kill marker should be #f4ecdf, got %s" % ch.get_hit_marker_color())
	if ch.hit_marker_by_weakpoint:
		fail("normal kill is not a weakpoint kill")
	ch._process(1.0)
	Events.hit_landed.emit(null, Vector3.ZERO, Vector3.BACK, 50.0, false, true)
	if ch.get_hit_marker_color() != Color("ff2d3a"):
		fail("Rage hit marker should be #ff2d3a, got %s" % ch.get_hit_marker_color())
	ch._process(1.0)
	Events.enemy_killed.emit(null, true)
	if not ch.hit_marker_by_weakpoint or ch.hit_marker_kind != CrosshairScript.HitMarkerKind.KILL:
		fail("weakpoint kill should be a KILL marker with the amber core flag")
	if ch.get_hit_marker_color() != Color("f4ecdf"):
		fail("weakpoint kill fill should stay bone-white around the amber core")
	ch.get_parent().remove_child(ch)
	ch.free()


## Records only the kill stings: a weakpoint kill also layers #844's recorded ding-pop after its sting.
func _on_sound(cue: StringName, _s: AudioStream, p: Node) -> void:
	if cue != CombatAudio.CUE_KILL_STING and cue != CombatAudio.CUE_KILL_STING_WEAKPOINT:
		return
	_cues.append(cue)
	_dbs.append(float(p.get(&"volume_db")))


func test_kill_sting_plays_once_and_weakpoint_is_bigger() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: CombatAudio = CombatAudioScene.instantiate() as CombatAudio
	tree.root.add_child(audio)
	audio.sound_played.connect(_on_sound)
	Events.enemy_killed.emit(null, false)
	if _cues != [CombatAudio.CUE_KILL_STING] or not is_equal_approx(_dbs[0], -6.0):
		fail("expected one kill sting at -6 dB, got %s %s" % [_cues, _dbs])
	_cues.clear()
	_dbs.clear()
	Events.enemy_killed.emit(null, true)
	if _cues != [CombatAudio.CUE_KILL_STING_WEAKPOINT] or not is_equal_approx(_dbs[0], -3.0):
		fail("expected one weakpoint sting at -3 dB, got %s %s" % [_cues, _dbs])
	var small: AudioStreamWAV = audio.get_stream(CombatAudio.CUE_KILL_STING) as AudioStreamWAV
	var big: AudioStreamWAV = audio.get_stream(CombatAudio.CUE_KILL_STING_WEAKPOINT) as AudioStreamWAV
	var small_ms: float = small.data.size() / 2.0 / small.mix_rate * 1000.0
	var big_ms: float = big.data.size() / 2.0 / big.mix_rate * 1000.0
	if absf(small_ms - 50.0) > 1.0 or absf(big_ms - 90.0) > 1.0:
		fail("sting lengths should be 50 / 90 ms, got %.1f / %.1f" % [small_ms, big_ms])
	audio.get_parent().remove_child(audio)
	audio.free()


## Review of #1084: a Kite defers every lethal hit (it falls, then dies), and that path must still
## send the pre-clamp number, so a Rage kill on a real Kite shows the raw damage and OVERKILL.
func test_rage_kill_on_a_scrap_kite_shows_raw_and_overkill() -> void:
	var ctx: Dictionary = await _spawn_numbers()
	var dn: DamageNumbersScript = ctx["dn"]
	var kite: Node3D = (load(KITE_SCENE) as PackedScene).instantiate()
	kite.set("ai_enabled", false)
	kite.set("auto_cleanup_on_death", false)
	kite.position = Vector3(0.0, 1.5, -4.0)
	(ctx["world"] as Node3D).add_child(kite)
	await (Engine.get_main_loop() as SceneTree).process_frame
	var health: Damageable = Damageable.find_on(kite)
	var raw: float = roundf(health.health * 3.0)
	_shoot(kite, health, raw, false, true)
	var active: Array[DamageNumberScript] = dn.get_active_numbers()
	if health.health > 0.0:
		fail("a %s Rage shot should take the Kite to 0 HP, %s left" % [raw, health.health])
	if active.size() != 1:
		fail("expected 1 popup on the Kite, got %d" % active.size())
	else:
		if active[0].label.text != "%d!" % roundi(raw):
			fail("Kite Rage kill should show '%d!', got '%s'" % [roundi(raw), active[0].label.text])
		if not active[0].tag_label.visible or active[0].tag_label.text != "OVERKILL":
			fail("Kite Rage kill at 3x its health should show OVERKILL")
	_despawn(ctx)


## A resisted body hit and a weakpoint kill on the same target in one frame: the overkill belongs to
## the weakpoint popup only, not to the resisted one that was touched a moment earlier.
func test_overkill_goes_only_to_the_popup_the_hit_updated() -> void:
	var ctx: Dictionary = await _spawn_numbers()
	var dn: DamageNumbersScript = ctx["dn"]
	var cabled := GDScript.new()
	cabled.source_code = "extends Node3D\nvar body_damage_scale: float = 0.5\n"
	cabled.reload()
	var target := Node3D.new()
	target.set_script(cabled)
	var health := Damageable.new()
	health.max_health = 60.0
	target.add_child(health)
	(ctx["world"] as Node3D).add_child(target)
	_shoot(target, health, 10.0, false, false)
	_shoot(target, health, 200.0, true, true)
	var resisted: DamageNumberScript = null
	var normal: DamageNumberScript = null
	for popup: DamageNumberScript in dn.get_active_numbers():
		if popup.is_resisted:
			resisted = popup
		else:
			normal = popup
	if resisted == null or normal == null:
		fail("expected a resisted and a normal popup on the cabled target")
	else:
		if resisted.overkill_extra > 0.0 or resisted.label.text.ends_with("!"):
			fail("the resisted body popup must not get the weakpoint kill's overkill ('%s')" % resisted.label.text)
		if normal.overkill_extra <= 0.0 or not normal.is_overkill:
			fail("the weakpoint kill popup should carry the overkill and OVERKILL")
		if not normal.tag_label.label_settings.font_color.is_equal_approx(DamageNumberScript.COLOR_WEAKPOINT):
			fail("a weakpoint kill's OVERKILL is amber")
	_despawn(ctx)


func _spawn_numbers() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.7, 3.0)
	cam.current = true
	world.add_child(cam)
	var dn: DamageNumbersScript = DAMAGE_NUMBERS_SCENE.instantiate() as DamageNumbersScript
	world.add_child(dn)
	tree.root.add_child(world)
	cam.look_at(Vector3(0.0, 1.7, -4.0), Vector3.UP)
	await tree.process_frame
	return {"world": world, "dn": dn}


func _despawn(ctx: Dictionary) -> void:
	var world: Node = ctx["world"]
	world.get_parent().remove_child(world)
	world.free()


func _spawn_crosshair() -> CrosshairScript:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var ch: CrosshairScript = CROSSHAIR_SCENE.instantiate() as CrosshairScript
	tree.root.add_child(ch)
	await tree.process_frame
	return ch
