extends Node3D
## #2019 proof capture only: test arena + HUD + a real enemy, the intro held at one moment.
## The shot camera's x picks it: 0 entrance (the Claw's hero shot), 2 name slam,
## 4 card over the held shot, 6 card without a hero shot (the Brute's spinning model).

const NONE := "res://ui/codex/proof/no_such_shot.tscn"
const SAVE := "user://hero_moment_proof.cfg"

var _state := -1
var _enemy: Node3D


func _ready() -> void:
	# ScreenshotRig is pausable by default; keep it ticking while the intro pauses the tree.
	get_parent().process_mode = Node.PROCESS_MODE_ALWAYS
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Never the player's own save.
	DirAccess.remove_absolute(SAVE)
	EnemyCodex.save_path = SAVE
	EnemyCodex.load_from_disk()


func _process(_delta: float) -> void:
	var rig_camera: Camera3D = get_parent().get(&"_camera")
	if rig_camera == null:
		return
	# The cameras stand 2 m apart, inside the test arena.
	var state: int = roundi(rig_camera.global_position.x / 2.0)
	if state == _state:
		return
	_state = state
	var intro: EnemyIntro = $Hud/EnemyIntro as EnemyIntro
	intro.set_process(false)
	intro.close()
	if _enemy != null:
		_enemy.queue_free()
	rig_camera.make_current()
	var id: StringName = &"brute" if state == 3 else &"jackal_claw"
	if state >= 10: # #2116: states 10..14 = the card of each enemy, over its own hero shot
		id = [&"jackal_claw", &"jackal_pouncer", &"scrap_kite", &"brute", &"herald"][state - 10]
	_enemy = (load(CodexEntries.find(id)["scene"]) as PackedScene).instantiate()
	_enemy.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_enemy)
	# Open floor, so the shot's camera stays clear of the arena's cover.
	_enemy.global_position = Vector3(1.5, 0.0, -5.0)
	_enemy.rotation.y = PI
	if state == 3:
		intro.shot_paths[id] = NONE
	intro.play(id, _enemy)
	var until := 30.0 # to the card
	if state < 2 and intro.hero_shot() != null:
		var plate_at: float = intro.hero_shot().get_meta(&"plate_at")
		until = plate_at * 0.6 if state == 0 else plate_at + 0.2
	var t := 0.0
	while t < until and not intro.is_card_shown():
		intro._process(0.05)
		t += 0.05
	if intro.is_card_shown():
		intro._process(0.6) # the key hint
	if state >= 10:
		_measure(intro, id)


## #2116: mean luminance of the enemy (where the lit pass has pixels) against everything else, from what
## the window shows. Printed as `LIT_BRIGHTNESS <id> enemy=.. background=.. ratio=..`.
func _measure(intro: EnemyIntro, id: StringName) -> void:
	for _i: int in 12:
		await RenderingServer.frame_post_draw
	if intro._lit == null:
		return
	var mask: Image = intro._lit.texture.get_image()
	var screen: Image = get_viewport().get_texture().get_image()
	if mask == null or screen == null:
		return
	screen.resize(mask.get_width(), mask.get_height())
	var enemy := 0.0
	var other := 0.0
	var n_enemy := 0
	var n_other := 0
	for y: int in range(0, mask.get_height(), 2):
		for x: int in range(0, mask.get_width(), 2):
			var c: Color = screen.get_pixel(x, y)
			var luma: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			if mask.get_pixel(x, y).a > 0.5:
				enemy += luma
				n_enemy += 1
			elif x > mask.get_width() * 0.45: # the free right side, clear of the plates
				other += luma
				n_other += 1
	if n_enemy == 0 or n_other == 0:
		print("LIT_BRIGHTNESS %s no enemy pixels" % id)
		return
	var line := "LIT_BRIGHTNESS %s enemy=%.3f background=%.3f ratio=%.2f" % [id, enemy / n_enemy, other / n_other,
			(enemy / n_enemy) / maxf(other / n_other, 0.0001)]
	print(line)
	var file := FileAccess.open(ProjectSettings.globalize_path("res://proof_out/lit_brightness_%s.txt" % id),
			FileAccess.WRITE)
	if file != null:
		file.store_line(line)
