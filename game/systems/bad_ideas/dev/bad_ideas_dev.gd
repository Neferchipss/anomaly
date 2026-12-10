extends Node3D
## Debug entry for Bad Ideas, Looks class (#658). One staged fight; keys switch the Bad Ideas:
## 0 = all off, 1 = Ink Only, 2 = Red Ink Everywhere, 3 = Pinata Dead, K = kill the dummies again.
## Uses `BadIdeas.debug_override` so nothing touches the real save. Under the screenshot rig the shot index
## picks the mode (shot 0 all off, 1 ink, 2 red ink, 3 pinata) and each shot re-stages the kills.

const MODES: Array[Array] = [[], [&"ink_only"], [&"red_ink"], [&"pinata_dead"]]

var _dummies: Array[Node3D] = []
var _last_shot: int = -99
var _kill_in: int = -1


func _ready() -> void:
	BadIdeas.debug_override = true
	BadIdeas.set_level(&"level_1")
	_build_set()
	_apply(0)
	_stage()


func _exit_tree() -> void:
	BadIdeas.debug_override = false
	for id: StringName in BadIdeas.IDS:
		BadIdeas.set_active(id, false)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_0: _apply(0)
		KEY_1: _apply(1)
		KEY_2: _apply(2)
		KEY_3: _apply(3)
		KEY_K: _stage()


func _physics_process(_delta: float) -> void:
	var rig: Node = get_tree().current_scene
	var shot: Variant = rig.get("_shot_index") if rig != null else null
	if shot != null and int(shot) != _last_shot:
		_last_shot = int(shot)
		_apply(clampi(_last_shot, 0, MODES.size() - 1))
		_stage()
	if _kill_in > 0:
		_kill_in -= 1
		if _kill_in == 0:
			# The two outer dummies die; the middle one keeps standing so the look shows on a figure.
			for i: int in [0, 2]:
				Events.enemy_killed.emit(_dummies[i], false)
				_dummies[i].visible = false


func _apply(mode: int) -> void:
	for id: StringName in BadIdeas.IDS:
		BadIdeas.set_active(id, MODES[mode].has(id))


## Puts the dummies back and schedules their deaths a few frames later.
func _stage() -> void:
	for leftover: Node in get_tree().get_nodes_in_group(&"bad_idea_look"):
		leftover.queue_free()
	for dummy: Node3D in _dummies:
		dummy.visible = true
	_kill_in = 8


func _build_set() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.42, 0.55, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	add_child(sun)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	var floor_mesh := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = box.size
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.55, 0.52, 0.48)
	plane.material = floor_mat
	floor_mesh.mesh = plane
	floor_body.add_child(floor_mesh)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	add_child(floor_body)
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(40.0, 8.0, 1.0)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	var wall_mesh := MeshInstance3D.new()
	var wall_m := BoxMesh.new()
	wall_m.size = wall_box.size
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.4, 0.38, 0.4)
	wall_m.material = wall_mat
	wall_mesh.mesh = wall_m
	wall.add_child(wall_mesh)
	wall.position = Vector3(0.0, 4.0, -6.0)
	add_child(wall)
	for i: int in 3:
		var dummy := Node3D.new()
		var body := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.4
		capsule.height = 1.8
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.3, 0.55, 0.3)
		capsule.material = mat
		body.mesh = capsule
		body.position = Vector3(0.0, 0.9, 0.0)
		dummy.add_child(body)
		dummy.position = Vector3(-2.5 + 2.5 * i, 0.0, -2.0)
		add_child(dummy)
		_dummies.append(dummy)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 2.2, 4.5)
	cam.look_at_from_position(cam.position, Vector3(0.0, 1.0, -2.0))
	add_child(cam)
	cam.current = true
	var hud := CanvasLayer.new()
	hud.layer = 5
	var label := Label.new()
	label.text = "Bad Ideas dev: 0 off  1 Ink Only  2 Red Ink  3 Pinata  K kill again  (HUD text stays untouched)"
	label.position = Vector2(16.0, 12.0)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	hud.add_child(label)
	add_child(hud)
