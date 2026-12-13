extends RefCounted
## Task #1252: at the same accuracy and seed, a bot aiming 50% of hits at weakpoints clears a real
## arena faster than one aiming 20%. The 35% target itself is reported in
## kb/research/bot-weakpoint-and-modes.md, not asserted here.

const ARENA := "res://levels/level1/l1_a1_dry_cistern.tscn"
const SEED := 1252
const ACCURACY := 1.0
const SEEDS := 16
const LIMIT_S := 90.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_fifty_percent_weakpoint_share_clears_faster_than_twenty() -> void:
	# The gap is about 5% and a round still varies by a few percent between runs (2026-12-13: -3.8% to +7.8% on
	# unchanged combat code). So a slower first round is checked on fresh seeds, and only two slower rounds fail.
	var first: String = await _round(SEED)
	if first.is_empty():
		return
	var second: String = await _round(SEED + SEEDS)
	if not second.is_empty():
		fail("%s; again on fresh seeds: %s" % [first, second])


## Runs both bots on `SEEDS` seeds from `first_seed`. Returns what went wrong, or "".
func _round(first_seed: int) -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hi: Dictionary = await BotSweep.run_arena_seeds(tree, ARENA, BotSweep.WP_HIGH, ACCURACY, first_seed, SEEDS, LIMIT_S, 4.0)
	var lo: Dictionary = await BotSweep.run_arena_seeds(tree, ARENA, BotSweep.WP_LOW, ACCURACY, first_seed, SEEDS, LIMIT_S, 4.0)
	# Median, not mean: one run that gets stuck counts as the 90 s limit and would swamp a mean of 8.
	var t_hi: float = float(hi["median_s"])
	var t_lo: float = float(lo["median_s"])
	print("[bot_weakpoint_advantage] median 50%% wp: %.2f s (mean %.2f, cleared %d/%d), 20%% wp: %.2f s (mean %.2f, cleared %d/%d), speed-up %.1f%%" % [
			t_hi, float(hi["time_s"]), int(hi["cleared_n"]), SEEDS, t_lo, float(lo["time_s"]), int(lo["cleared_n"]), SEEDS, BotSweep.speedup_pct(t_hi, t_lo)])
	if int(hi["cleared_n"]) * 2 <= SEEDS:
		return "50%% weakpoint runs cleared only %d of %d within %.0f s" % [int(hi["cleared_n"]), SEEDS, LIMIT_S]
	if not (t_hi < t_lo):
		return "50%% weakpoint share (%.2f s) was not faster than 20%% (%.2f s)" % [t_hi, t_lo]
	return ""
