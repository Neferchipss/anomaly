extends Node3D
## Proof stage for #564: the real boss heart in a hall of rib walls, a girder and crimson-shifting
## lights, with `BossFeel` listening. The boss starts at Phase 1; every rising edge of `jump`
## (or Space) advances one phase (so the capture shows before / slow motion / after).

const BossHeartScene := preload("res://enemies/boss/boss_heart.tscn")
const FeelScript := preload("res://vfx/boss/boss_feel.gd")

var _boss: Node3D
var _prev_pressed: bool = false
var _shown: int = 1
var _auto_fired: bool = false
var autoplay: bool = true
const AUTOPLAY_FRAME := 58
## #1121: with autoplay the heart wakes at WAKE_FRAME (a shot can precede it); Phase 3 at LAMP_FRAME.
const WAKE_FRAME := 70
const LAMP_FRAME := 200
var _woke: bool = false


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.05, 0.06)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.35, 0.37, 0.4)
	e.ambient_light_energy = 0.9
	env.environment = e
	add_child(env)
	_add_box("Floor", Vector3(60, 0.4, 60), Vector3(0, -0.2, 0), Color(0.5, 0.48, 0.46))
	for i: int in 6:
		var rib := _add_box("Rib%d" % i, Vector3(1.2, 14, 3), Vector3(-24 + (i % 2) * 48, 7, -22 + (i / 2) * 18), Color(0.3, 0.27, 0.25))
		rib.add_to_group(&"boss_rib")
	for i: int in 3:
		var g := _add_box("Girder%d" % i, Vector3(50, 0.8, 1.0), Vector3(0, 15, -16 + i * 16), Color(0.3, 0.27, 0.25))
		g.add_to_group(&"boss_girder")
	for p: Vector3 in [Vector3(-10, 11, 0), Vector3(10, 11, 0), Vector3(0, 11, -14)]:
		var light := OmniLight3D.new()
		light.position = p
		light.omni_range = 55.0
		light.light_energy = 9.0
		light.light_color = Color(0.9, 0.95, 1.0)
		light.add_to_group(&"boss_hall_light")
		add_child(light)
	_boss = BossHeartScene.instantiate()
	add_child(_boss)
	var feel := FeelScript.new()
	_boss.add_child(feel)
	if not autoplay:
		_boss.call_deferred(&"begin")


func _process(_delta: float) -> void:
	var pressed: bool = Input.is_action_pressed(&"jump") or Input.is_key_pressed(KEY_SPACE)
	if pressed and not _prev_pressed and is_instance_valid(_boss):
		_shown += 1
		print("[BOSS-FEEL-PROOF] phase ", _shown)
		var next: int = _shown
		if next <= 4:
			Events.boss_phase_changed.emit(next) # visuals only: the stage does not drive the real phases
	_prev_pressed = pressed
	# the capture rig cannot press keys reliably: `--autoplay` fires Phase 2 on a fixed frame
	if autoplay and not _woke and Engine.get_process_frames() >= WAKE_FRAME:
		_woke = true
		_boss.call(&"begin")
	if autoplay and _woke and not _auto_fired and Engine.get_process_frames() >= LAMP_FRAME:
		_auto_fired = true
		_shown = 3
		Events.boss_phase_changed.emit(3)


func _add_box(n: String, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	var b := BoxMesh.new()
	b.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	b.material = mat
	m.mesh = b
	m.position = pos
	add_child(m)
	return m
