extends "res://ui/codex/proof/hero_moment_proof.gd"
## #2205 proof capture only: the five entrance cards (the parent's states 10..14, camera x 20..28),
## then the Codex with every enemy met (x 30) and the boss bar with its title (x 32).

const CodexScreenScene := preload("res://ui/codex/codex_screen.tscn")

var _codex: CodexScreen


func _process(delta: float) -> void:
	var camera: Camera3D = get_parent().get(&"_camera")
	if camera == null:
		return
	var state: int = roundi(camera.global_position.x / 2.0)
	if state < 15:
		super(delta)
		return
	if state == _state:
		return
	_state = state
	var intro: EnemyIntro = $Hud/EnemyIntro as EnemyIntro
	intro.close()
	camera.make_current()
	if _enemy != null:
		_enemy.queue_free()
		_enemy = null
	if state == 15:
		for entry: Dictionary in CodexEntries.ENTRIES:
			EnemyCodex.mark_seen(entry["id"])
		($Hud as CanvasLayer).visible = false
		_codex = CodexScreenScene.instantiate() as CodexScreen
		add_child(_codex)
		_codex.open()
		_codex.select(&"jackal_pouncer")
	else:
		_codex.queue_free()
		($Hud as CanvasLayer).visible = true
		var pips := $Hud.find_child("BossPips", true, false) as BossPips
		var counts: Array[int] = [4, 3, 4]
		pips.on_boss_started(counts)
