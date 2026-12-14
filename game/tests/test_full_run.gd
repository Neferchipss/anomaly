extends RefCounted
## The one-process run from the splash to the title again (#2119, `tools/playtest/full_run.tscn`).
## Always checked: the stage book-keeping (the 60 s stuck rule, error counting, the table).
## The whole chain takes minutes, so it runs only when the untracked file `.swarm/full_run.flag`
## (repo root) says `fast` or `bot`; add `watch` to play the opening. Run it on its own: a test run
## earlier in the same process leaves its progress in memory, and the title then offers CONTINUE.

const LogScript := preload("res://tools/playtest/full_run_log.gd")
const RUN_SCENE := "res://tools/playtest/full_run.tscn"
const FLAG := "../.swarm/full_run.flag"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_a_stage_is_stuck_after_60_s_without_progress() -> void:
	var book := LogScript.new()
	book.begin("walk", 0)
	if book.stuck(10.0, 1000):
		fail("stuck on the first sample")
	if book.stuck(10.0, 60999):
		fail("stuck before 60 s without progress")
	if book.stuck(9.0, 61500):
		fail("stuck although progress changed")
	if not book.stuck(9.0, 121500):
		fail("not stuck after 60 s without progress")


func test_a_stuck_stage_is_named_with_its_reason() -> void:
	var book := LogScript.new()
	book.begin("L1 walk to the exit", 0)
	book.end("cannot reach the exit", 75000)
	for part: String in ["L1 walk to the exit", "75 s", "cannot reach the exit"]:
		if not book.failure.contains(part):
			fail("the failure message lacks '%s': %s" % [part, book.failure])


func test_the_table_has_a_row_per_stage_with_its_worst_frame_and_errors() -> void:
	var book := LogScript.new()
	book.hook()
	book.begin("splash", 0)
	book.frame(16.0)
	book.frame(48.0)
	book.counter._log_error("f", "a.gd", 3, "boom", "", false, Logger.ERROR_TYPE_ERROR, [])
	book.counter._log_error("f", "a.gd", 4, "meh", "", false, Logger.ERROR_TYPE_WARNING, [])
	book.end("", 2500)
	book.unhook()
	if not book.table().contains("| splash | 2.5 | 48 | 1 |"):
		fail("unexpected table:\n%s" % book.table())
	if book.counter.warnings.size() != 1:
		fail("a warning was not kept apart from the errors")


## In the full run the bot fights in the level that is being played, so it must not load or free one.
func test_the_bot_drives_an_attached_world_and_leaves_it() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world: Node = (load("res://levels/test/arena_demo.tscn") as PackedScene).instantiate()
	tree.root.add_child(world)
	await tree.physics_frame
	var bot := BotRunner.new()
	bot.attached_world = world
	tree.root.add_child(bot)
	bot.start_run()
	await tree.physics_frame
	if bot.get_player() == null or not world.is_ancestor_of(bot.get_player()):
		fail("the bot did not take the attached world's player")
	bot.stop_run(false)
	if not is_instance_valid(world) or world.get_parent() != tree.root:
		fail("stopping the bot removed the world it was attached to")
	bot.queue_free()
	if is_instance_valid(world):
		world.queue_free()
	# Let the arena's deferred work and the audio settle before the process may quit.
	for i: int in 10:
		await tree.process_frame


func test_the_whole_chain_when_asked_for() -> void:
	var flag: String = ProjectSettings.globalize_path("res://").path_join(FLAG)
	var mode: String = FileAccess.get_file_as_string(flag) if FileAccess.file_exists(flag) else ""
	if not (mode.contains("fast") or mode.contains("bot")):
		print("  (whole chain skipped: .swarm/full_run.flag does not ask for it)")
		return
	var tree := Engine.get_main_loop() as SceneTree
	var run: Node = (load(RUN_SCENE) as PackedScene).instantiate()
	run.set(&"quit_when_done", false)
	run.set(&"fast", not mode.contains("bot"))
	run.set(&"watch", mode.contains("watch"))
	run.set(&"out_dir", ProjectSettings.globalize_path("res://").path_join("../.swarm/full_run_out"))
	tree.root.add_child(run)
	var ok: bool = await Signal(run, &"finished")
	var book: RefCounted = run.get(&"log_book")
	print(book.call(&"table"))
	if not ok:
		fail(String(book.get(&"failure")))
	if int(book.call(&"total_errors")) > 0:
		fail("errors pushed during the run: %s" % "\n".join(book.get(&"counter").get(&"errors")))
	if tree.current_scene != null:
		tree.current_scene.free()
	run.queue_free()
	await tree.process_frame
