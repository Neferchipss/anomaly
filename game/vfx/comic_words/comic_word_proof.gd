extends Node3D
## Proof stage for #2076 / #2150: the real HUD and a Jackal Claw in the test arena. `spawn_position.x` picks
## the state: 0 damage number and weak-point number, 1 the Rage BOOM, 4/6/9 the parry words
## (the states of `parry_perfect_proof.gd`). Words are shown settled, past their pop.

const ARENA := preload("res://levels/test/test_arena.tscn")
const PLAYER := preload("res://player/player.tscn")
const HUD := preload("res://ui/hud/hud.tscn")
const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const BURST := preload("res://vfx/rage/rage_burst_vfx.tscn")

const PARRY := preload("res://vfx/parry/parry_perfect_proof.tscn")

var _state: int = -1


func _process(_delta: float) -> void:
	if _state >= 0:
		# every frame: words appear a frame or more after their state is staged
		_settle(self)
		return
	_state = roundi(global_position.x)
	global_position = Vector3.ZERO
	if _state >= 4:
		var stage: Node3D = PARRY.instantiate()
		stage.position = Vector3(_state, 0.0, 0.0)
		add_child(stage)
		return
	add_child(ARENA.instantiate())
	var player: Node3D = PLAYER.instantiate()
	player.position = Vector3(0.0, 0.0, 3.0)
	add_child(player)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	(player.get_node(^"Camera") as Camera3D).make_current()
	var claw: Node3D = CLAW.instantiate()
	claw.position = Vector3(0.0, 0.0, -1.0)
	claw.rotation.y = PI
	add_child(claw)
	claw.set_physics_process(false)
	var hud: Node = HUD.instantiate()
	add_child(hud)
	_show.call_deferred(claw, hud)


func _show(claw: Node3D, hud: Node) -> void:
	if _state == 0:
		var other := Node3D.new()
		add_child(other)
		Events.hit_landed.emit(claw, Vector3(-0.9, 1.1, -1.0), Vector3.BACK, 24.0, false, false)
		Events.hit_landed.emit(other, Vector3(0.9, 1.9, -1.0), Vector3.BACK, 60.0, true, false)
		var numbers: Node = hud.find_children("*", "DamageNumbers", true, false)[0]
		numbers.call(&"advance", 0.2)
		numbers.process_mode = Node.PROCESS_MODE_DISABLED
		return
	var burst: Node3D = BURST.instantiate()
	add_child(burst)
	burst.global_position = Vector3(0.0, 0.94, -3.0)
	burst.call(&"play", 8.0)
	burst.call(&"step", 0.12)
	burst.process_mode = Node.PROCESS_MODE_DISABLED


func _settle(node: Node) -> void:
	if node is ComicWord:
		(node as ComicWord).age_s = 1.0
		(node as ComicWord).queue_redraw()
	for child: Node in node.get_children():
		_settle(child)
