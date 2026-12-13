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
