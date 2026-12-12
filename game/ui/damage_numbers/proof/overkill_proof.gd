extends Node3D
## Proof for #745: the three hit-marker looks (kill, Rage hit, weakpoint kill) in the top row and
## the number styles below (Rage "200!" + OVERKILL, pistol kill 60, weakpoint, killing blow).

const CROSSHAIR_SCENE := preload("res://ui/crosshair/crosshair.tscn")
const NUMBERS_SCENE := preload("res://ui/damage_numbers/damage_numbers.tscn")
const CrosshairScript := preload("res://ui/crosshair/crosshair.gd")

const VIEW := Vector2i(1280, 720)


func _ready() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	var bg := ColorRect.new()
	bg.color = Color("1d1a1c")
	bg.size = Vector2(VIEW)
	ui.add_child(bg)

	var numbers: DamageNumbers = _numbers_viewport(ui)
	_fire_numbers(numbers)

	var captions: Array[String] = ["KILL", "RAGE HIT", "WEAKPOINT KILL"]
	for i: int in 3:
		var crosshair: CrosshairScript = _crosshair_viewport(ui, i)
		var label := Label.new()
		label.text = captions[i]
		label.position = Vector2(60.0 + 400.0 * i, 270.0)
		label.add_theme_font_size_override(&"font_size", 22)
		ui.add_child(label)
		_freeze_marker(crosshair, i)


func _crosshair_viewport(ui: CanvasLayer, index: int) -> CrosshairScript:
	# A full 1280x720 viewport (the crosshair scales to it), magnified 3x and cropped to its centre.
	var frame := Control.new()
	frame.position = Vector2(40.0 + 400.0 * index, 20.0)
	frame.size = Vector2(360.0, 240.0)
	frame.clip_contents = true
	ui.add_child(frame)
	var container := SubViewportContainer.new()
	container.size = Vector2(1280.0, 720.0)
	container.scale = Vector2(3.0, 3.0)
	container.position = frame.size * 0.5 - Vector2(640.0, 360.0) * 3.0
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.transparent_bg = true
	container.add_child(vp)
	frame.add_child(container)
	var crosshair: CrosshairScript = CROSSHAIR_SCENE.instantiate() as CrosshairScript
	vp.add_child(crosshair)
	return crosshair


func _freeze_marker(crosshair: CrosshairScript, index: int) -> void:
	match index:
		0:
			crosshair._trigger_hit_marker(CrosshairScript.HitMarkerKind.KILL, false)
		1:
			crosshair._trigger_hit_marker(CrosshairScript.HitMarkerKind.RAGE, false)
		_:
			crosshair._trigger_hit_marker(CrosshairScript.HitMarkerKind.KILL, true)
	# hold the flash at its full-opacity frame for the capture
	crosshair.hit_marker_remaining_s = crosshair.hit_marker_duration_s * 0.5
	crosshair.set_process(false)


func _numbers_viewport(ui: CanvasLayer) -> DamageNumbers:
	var container := SubViewportContainer.new()
	container.position = Vector2(0.0, 320.0)
	container.size = Vector2(1280.0, 400.0)
	container.stretch = true
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 400)
	container.add_child(vp)
	ui.add_child(container)
	var world := Node3D.new()
	vp.add_child(world)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.7, 3.0)
	cam.current = true
	world.add_child(cam)
	var numbers: DamageNumbers = NUMBERS_SCENE.instantiate() as DamageNumbers
	world.add_child(numbers)
	cam.look_at(Vector3(0.0, 1.7, -4.0), Vector3.UP)
	return numbers


func _fire_numbers(numbers: DamageNumbers) -> void:
	# [x, hp, raw damage, weakpoint, rage shot]
	var shots: Array = [
		[-12.0, 100.0, 40.0, false, false],
		[-6.0, 60.0, 60.0, false, false],
		[0.0, 60.0, 200.0, false, true],
		[6.0, 60.0, 200.0, true, true],
		[12.0, 12.0, 20.0, true, false],
	]
	for shot: Array in shots:
		var target := Node3D.new()
		var health := Damageable.new()
		health.max_health = shot[1]
		target.add_child(health)
		add_child(target)
		var point := Vector3(float(shot[0]), 1.5, -4.0)
		var weak: bool = shot[3]
		var rage: bool = shot[4]
		Events.hit_landed.emit(target, point, Vector3.BACK, health.damage_for(shot[2], weak), weak, rage)
		health.apply_damage(shot[2], null, weak)
	numbers.set_process(false)
	numbers.advance(0.2)
