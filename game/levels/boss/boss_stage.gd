class_name BossStage
extends Node3D
## The boss fight as its own stage after Level 3 (#1512, DESIGN "Levels: 3 levels + the boss"). The Heart hall
## (`l5_boss_heart.tscn`, untouched: it has the Player, HUD, boss music and checkpoints) stays at the world origin,
## since its slag ring is measured from there. This node adds the screens and ambience and hands out the full kit.
## Killing the Heart emits `Events.level_completed(&"boss", t)` once, after the silence.
## A loaded save sets the clock back (`SaveSlots.apply_resume`); without one in the save, `t` is -1 (#2127).

## Seconds from the kill to `level_completed`.
const DEATH_S := BossDeathSequence.DURATION_S
const START_TOOLS: Array[StringName] = [&"grapple", &"volley", &"satchel"]

## Level id sent to `Events.level_completed`.
@export var level_id: StringName = &"boss"
## The game finishes by itself (#1984): seconds the card stays up before the credits roll (when the closing
## cinematic did not play), how
## fast they roll, and how long their last line stays before the title. Backing out of the credits
## hands the card to the player and stops this.
@export_range(1.0, 60.0, 0.5) var ending_hold_s: float = 10.0
@export_range(20.0, 100000.0, 10.0) var credits_scroll_px_s: float = 120.0
@export_range(0.0, 30.0, 0.5) var credits_end_hold_s: float = 4.0

## Seconds of play since the stage entered the tree (stops counting once completed).
var elapsed_s: float = 0.0
## False when the stage was resumed from a save that did not keep its clock.
var time_known: bool = true
var _completed: bool = false
var _boss_dead: bool = false
var _player_died: bool = false


func _enter_tree() -> void:
	if not Events.boss_defeated.is_connected(_on_boss_defeated):
		Events.boss_defeated.connect(_on_boss_defeated)
	if not Events.player_died.is_connected(_on_player_died):
		Events.player_died.connect(_on_player_died)


func _exit_tree() -> void:
	if Events.boss_defeated.is_connected(_on_boss_defeated):
		Events.boss_defeated.disconnect(_on_boss_defeated)
	if Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)


func _ready() -> void:
	var ending := get_node_or_null(^"EndingScreen") as EndingScreen
	if ending != null:
		ending.opened.connect(_roll_to_title.bind(ending), CONNECT_ONE_SHOT)
	var unlocks := get_node_or_null(^"BossHall/Player/ToolUnlocks") as ToolUnlocks
	if unlocks != null:
		unlocks.start_with(START_TOOLS)


func _process(delta: float) -> void:
	if not _completed:
		elapsed_s += delta


## The Heart is dead: it dies on screen (`BossDeathSequence`, `DEATH_S`), then the stage ends (D-004). The wait stops while paused; a death inside it
## cancels the ending.
func _on_boss_defeated() -> void:
	if _boss_dead or _completed:
		return
	_boss_dead = true
	_player_died = false
	# #2110: a late hit here would lose the ending for the whole run (`boss_defeated` never fires again)
	var health: Node = get_node_or_null(^"BossHall/Player/Health")
	if health != null:
		health.set(&"damage_immune", true)
	# #2297: the Heart dies on screen (the player only watches), then the ending follows
	var death := BossDeathSequence.new()
	death.name = "BossDeathSequence"
	add_child(death)
	death.begin(self)
	await death.finished
	if not is_inside_tree() or _player_died:
		_boss_dead = false
		return
	_completed = true
	var ending := get_node_or_null(^"EndingScreen") as EndingScreen
	if ending != null:
		ending.after_cinematic = true
	Events.level_completed.emit(level_id, maxf(elapsed_s, 0.001) if time_known else LevelExit.NO_TIME)


func _on_player_died() -> void:
	_player_died = true


## Closing cinematic (or the ending card), credits, title, with no input. The tree is paused from here, so it counts frames
## (`process_frame` still fires) and wall-clock time.
func _roll_to_title(ending: EndingScreen) -> void:
	var credits: CreditsScreen = ending.get_credits_screen()
	var taken_over: Array[bool] = [false]
	credits.closed.connect(func() -> void: taken_over[0] = true, CONNECT_ONE_SHOT)
	if ending.after_cinematic:
		var closing := play_closing(ending.results_line())
		await closing.finished
		if not is_inside_tree():
			return
		closing.queue_free()
	elif not await _wait_real(ending_hold_s):
		return
	if taken_over[0] or not ending.is_open():
		return
	if not credits.visible:
		ending.open_credits()
	var last_ms: int = Time.get_ticks_msec()
	var carry: float = 0.0
	while not taken_over[0]:
		if not await _wait_real(0.0):
			return
		var bar: VScrollBar = credits.get_scroll().get_v_scroll_bar()
		var now_ms: int = Time.get_ticks_msec()
		carry += credits_scroll_px_s * float(now_ms - last_ms) * 0.001
		last_ms = now_ms
		# the scroll position is whole pixels: keep the fraction for the next frame
		credits.scroll_by(floorf(carry))
		carry -= floorf(carry)
		if bar.max_value > 0.0 and bar.value >= bar.max_value - bar.page - 1.0:
			break
	if not await _wait_real(credits_end_hold_s) or taken_over[0] or not ending.is_open():
		return
	ending.go_to_main_menu()


## #2027: the closing cinematic over the stage.
func play_closing(results: String = "") -> ClosingCinematic:
	var closing := ClosingCinematic.new()
	closing.name = "ClosingCinematic"
	add_child(closing)
	closing.begin(self, results)
	return closing


## Waits at least one frame and `seconds` of wall-clock time, paused or not. False if the stage left the tree.
func _wait_real(seconds: float) -> bool:
	var tree: SceneTree = get_tree()
	var until_ms: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while true:
		await tree.process_frame
		if not is_inside_tree():
			return false
		if Time.get_ticks_msec() >= until_ms:
			return true
	return false
