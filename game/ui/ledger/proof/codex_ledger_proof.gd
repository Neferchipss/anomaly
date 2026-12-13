extends Node3D
## #2033 proof capture only: the Codex and the Ledger in the Deadpump look, over a dark backdrop.
## Private Codex and Ledger saves (the player's own are never touched): the Jackal Claw and the
## Brute are met, the Scrap Kite is not. Shot 0 the Claw, shot 1 the Brute, shot 2 the unmet Kite,
## shot 3 the Claw turned (the callouts stay on the mask and the claw), shot 4 Level 1's Ledger.

const CodexScene := preload("res://ui/codex/codex_screen.tscn")
const LedgerScene := preload("res://ui/ledger/ledger_page.tscn")
const LedgerScript := preload("res://autoload/ledger.gd")
const CODEX_SAVE := "user://codex_ledger_proof_codex.cfg"

var _rig: Node
var _codex: CodexScreen
var _ledger_page: Control
var _applied: int = -1


func _ready() -> void:
	_rig = get_parent()
	while _rig != null and _rig.name != "ScreenshotRig":
		_rig = _rig.get_parent()
	# Keep ticking while a page pauses the tree.
	if _rig != null:
		_rig.process_mode = Node.PROCESS_MODE_ALWAYS
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.remove_absolute(CODEX_SAVE)
	EnemyCodex.save_path = CODEX_SAVE
	EnemyCodex.load_from_disk()
	EnemyCodex.mark_seen(&"jackal_claw")
	EnemyCodex.mark_seen(&"brute")
	_codex = CodexScene.instantiate() as CodexScreen
	add_child(_codex)
	_codex.open()


func _physics_process(_delta: float) -> void:
	var index: int = int(_rig.get(&"_shot_index")) if _rig != null else 0
	if index == _applied or index < 0:
		return
	_applied = index
	match index:
		0:
			_codex.select(&"jackal_claw")
		1:
			_codex.select(&"brute")
		2:
			_codex.select(&"scrap_kite")
		3:
			_codex.select(&"jackal_claw")
			_codex.model_view().turn(-0.9, 0.25)
		_:
			_codex.close()
			_open_ledger()


func _open_ledger() -> void:
	var ledger: Node = LedgerScript.new()
	ledger.autosave = false
	for i: int in range(7):
		ledger.report_salvage(&"level_1", StringName("s%d" % i))
	for id: StringName in [&"l1_boot", &"l1_work_card"]:
		ledger.report_remnant(&"level_1", id)
	ledger.report_secret(&"level_1", &"open", false)
	add_child(ledger)
	_ledger_page = LedgerScene.instantiate() as Control
	_ledger_page.set(&"ledger", ledger)
	var layer := CanvasLayer.new()
	layer.layer = 22
	add_child(layer)
	layer.add_child(_ledger_page)
	_ledger_page.call(&"open", &"level_1", "Level 1")
