extends Node3D
## Proof scene for the Rage dash look (#1151): a corridor, a crosshair, and a stand-in for
## `Player/Abilities/RageDash` that `RageDashFx` listens to. `dash` (held by `screenshot_rig`
## `input_hold`) starts a 0.15 s dash like the real one. Uses its own camera so the rig's per-shot
## FOV and position writes do not touch the picture.

const RageDashFxScript := preload("res://vfx/rage/rage_dash_fx.gd")
const DASH_TIME_S := 0.15


## Stands in for the real RageDash node: same signals, same 0.15 s.
class StandInDash:
	extends Node

	signal started(direction: Vector3)
	signal ended()


var _body: CharacterBody3D
var _dash: StandInDash
var _camera: Camera3D
var _left_s: float = 0.0
var _prev_pressed: bool = false


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#2b2a33")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#d8d2c4")
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 25.0, 0.0)
	add_child(sun)
	_build_corridor()

	_body = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	_body.add_child(shape)
	var abilities := Node.new()
	abilities.name = "Abilities"
	_body.add_child(abilities)
	_dash = StandInDash.new()
	_dash.name = "RageDash"
	abilities.add_child(_dash)
	_body.position = Vector3(0.0, 0.05, 0.0)
	add_child(_body)

	_camera = Camera3D.new()
	_camera.fov = 68.0
	_camera.position = Vector3(0.0, 1.7, 0.0)
	_camera.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	add_child(_camera)

	var hud := CanvasLayer.new()
	hud.layer = 5
	add_child(hud)
	for size: Vector2 in [Vector2(26.0, 3.0), Vector2(3.0, 26.0)]:
		var bar := ColorRect.new()
		bar.color = Color("#f4efe2")
		bar.size = size
		bar.position = Vector2(640.0, 360.0) - size * 0.5
		hud.add_child(bar)

	var fx: Node = RageDashFxScript.new()
	fx.name = "RageDashFx"
	add_child(fx)
	fx.call(&"bind_dash", _dash)
	# the rig makes its own camera current; take the picture from ours
	_camera.current = true


func _physics_process(delta: float) -> void:
	if not _camera.current:
		_camera.current = true
	_body.velocity.y -= 20.0 * delta
	_body.move_and_slide()
	var pressed: bool = Input.is_action_pressed(&"dash")
	if pressed and not _prev_pressed and _left_s <= 0.0:
		_left_s = DASH_TIME_S
		_dash.started.emit(Vector3(0.0, 0.0, -1.0))
	_prev_pressed = pressed
	if _left_s > 0.0:
		_left_s -= delta
		if _left_s <= 0.0:
			_dash.ended.emit()


func _build_corridor() -> void:
	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30.0, 1.0, 60.0)
	floor_col.shape = box
	floor_body.add_child(floor_col)
	floor_body.position = Vector3(0.0, -0.5, -20.0)
	add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = box.size
	floor_mesh.mesh = slab
	floor_mesh.material_override = _mat(Color("#6b6256"))
	floor_body.add_child(floor_mesh)
	for i in 8:
		for side: float in [-1.0, 1.0]:
			var pillar := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(1.0, 4.0, 1.0)
			pillar.mesh = pm
			pillar.material_override = _mat(Color("#8a3b4a") if i % 2 == 0 else Color("#3f8f8a"))
			pillar.position = Vector3(side * 5.0, 2.0, -4.0 - i * 5.0)
			add_child(pillar)


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m
