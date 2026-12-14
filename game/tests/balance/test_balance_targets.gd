extends RefCounted
## Balance targets from `design/BALANCE.md`, computed from `Tune.data` alone (pure math: no scenes,
## no frames). Assumes 100% hits and no travel time. Add a target: see `kb/guides/balance-runs.md`.
##
## A check listed in `KNOWN_GAPS` is already outside its target today: it prints a WARN line with
## the computed number and the target instead of failing. The orchestrator opens a balance pass
## per entry; when one is fixed, delete its entry and the check becomes a hard failure.

## Reference arena: Level 1, Arena 1, Wave 1 (`levels/level1/l1_a1_wave_1.tres`): 2 Jackal Claws.
const REF_ARENA_CLAWS := 2
## Arena where Rage unlocks (Windmill Basin), D-008 (a): its waves, the assumed share of kills that are
## weakpoint kills, and the assumed parries.
const BASIN_WAVES := [
	"res://levels/level1/l1_a2_wave_1.tres",
	"res://levels/level1/l1_a2_wave_2.tres",
	"res://levels/level1/l1_a2_wave_3.tres",
]
const BASIN_WEAKPOINT_SHARE := 0.6
const BASIN_PARRIES := 4

## Skill-tree numbers written in design/DESIGN.md -> Progression (D-005). Only nodes with a number
## that can shorten a kill are guarded; the rest (Slow Burn, Riposte, Quick Winch...) do not
## change a kill time.
const NODE_QUICK_HANDS_SWITCH_S := 0.20
const NODE_HAWK_VOLLEY_FULL_M := 9.5
const NODE_SECOND_ROUND_WEAKPOINT_DAMAGE := 250.0
const MAX_NODE_KILL_TIME_CHANGE := 0.25

## check id -> {computed, target, note}. Filled in by hand when a target is found broken.
## Values are the numbers measured when this file was written (task #614).
const KNOWN_GAPS := {
	"claw_body_ttk_rifle": {
		"computed": "0.40 s",
		"target": "1.0-2.0 s (about 1.5 s)",
		"note": "60 HP / 12 dmg = 5 rounds at 10/s",
	},
	"brute_weakpoint_path_pistol": {
		"computed": "2.67 s",
		"target": "4.5-8 s (about 6 s)",
		"note": "#2253 asked for a quarter less Brute health; drum and tank thresholds scaled with it",
	},
	"brute_body_ttk_pistol": {
		"computed": "11.67 s",
		"target": ">= 15 s",
		"note": "#2253: 900 HP / 30 dmg = 30 pistol shots",
	},
	"skill_node_guard": {
		"computed": "Second Round 28% of a Brute",
		"target": "<= 25%",
		"note": "#2253: 250 damage against 900 HP",
	},
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


# ---- computation (all from a Tuning resource) ----------------------------------------------------

## Seconds to fire `shots` rounds: (shots - 1) gaps at the fire rate, plus a reload for every
## full magazine emptied before the last shot.
static func fire_time(shots: int, fire_rate: float, mag_size: int, reload_s: float) -> float:
	if shots <= 0:
		return 0.0
	var reloads: int = (shots - 1) / mag_size
	return float(shots - 1) / fire_rate + float(reloads) * reload_s


static func shots_to_deal(total_damage: float, per_shot: float) -> int:
	return int(ceil(total_damage / per_shot - 0.0001))


static func rifle_ttk(t: Tuning, health: float, weakpoint: bool) -> float:
	var per_shot: float = t.rifle_damage * (t.weakpoint_multiplier if weakpoint else 1.0)
	return fire_time(shots_to_deal(health, per_shot), t.rifle_fire_rate, t.rifle_mag_size, t.rifle_reload_s)


## Pistol time to break the Brute's drum and tank, hitting only those two weakpoints.
static func brute_weakpoint_path_s(t: Tuning) -> float:
	var per_shot: float = t.pistol_damage * t.weakpoint_multiplier
	var shots: int = shots_to_deal(t.brute_drum_break_damage, per_shot) \
		+ shots_to_deal(t.brute_tank_break_damage, per_shot)
	return fire_time(shots, t.pistol_fire_rate, t.pistol_mag_size, t.pistol_reload_s)


static func brute_body_ttk_pistol_s(t: Tuning) -> float:
	return fire_time(shots_to_deal(t.brute_max_health, t.pistol_damage), t.pistol_fire_rate,
		t.pistol_mag_size, t.pistol_reload_s)


static func rage_weakpoint_damage_for_full_bar(t: Tuning) -> float:
	return t.rage_max / t.rage_gain_per_weakpoint_damage


## Reference arena clear time with the assault rifle, one target after another.
static func reference_arena_s(t: Tuning, weakpoint: bool) -> float:
	return float(REF_ARENA_CLAWS) * rifle_ttk(t, t.jackal_claw_max_health, weakpoint)


# ---- checks: each returns "" when it holds, or a message naming the target and the number ---------

static func check_claw_weakpoint_ttk(t: Tuning) -> String:
	var v: float = rifle_ttk(t, t.jackal_claw_max_health, true)
	if v > 0.6:
		return "Jackal Claw weakpoint TTK (assault rifle) is %.2f s, target <= 0.6 s" % v
	return ""


static func check_claw_body_ttk(t: Tuning) -> String:
	var v: float = rifle_ttk(t, t.jackal_claw_max_health, false)
	if v < 1.0 or v > 2.0:
		return "Jackal Claw body TTK (assault rifle) is %.2f s, target 1.0-2.0 s (about 1.5 s)" % v
	return ""


static func check_brute_weakpoint_path(t: Tuning) -> String:
	var v: float = brute_weakpoint_path_s(t)
	if v < 4.5 or v > 8.0:
		return "Brute weakpoint path (pistol, drum + tank) is %.2f s, target 4.5-8 s (about 6 s)" % v
	return ""


static func check_brute_body_ttk(t: Tuning) -> String:
	var v: float = brute_body_ttk_pistol_s(t)
	if v < 15.0:
		return "Brute body-only TTK (pistol) is %.2f s, target >= 15 s" % v
	return ""


static func check_rage_full_bar(t: Tuning) -> String:
	var v: float = rage_weakpoint_damage_for_full_bar(t)
	if v < 900.0 or v > 1100.0:
		return "Rage full bar needs %.0f weakpoint damage, target about 1000 (900-1100)" % v
	return ""


static func check_weakpoint_advantage(t: Tuning) -> String:
	var wp: float = reference_arena_s(t, true)
	var body: float = reference_arena_s(t, false)
	var faster: float = 1.0 - wp / body if body > 0.0 else 0.0
	if faster < 0.35:
		return "Weakpoint play clears Level 1 Arena 1 Wave 1 only %.0f%% faster than body shots (%.2f s vs %.2f s), target >= 35%%" \
			% [faster * 100.0, wp, body]
	return ""


static func check_skill_node_guard(t: Tuning) -> String:
	var msgs: PackedStringArray = PackedStringArray()
	# Hawk: volley full damage out to 9.5 m instead of the base distance.
	var hawk: float = NODE_HAWK_VOLLEY_FULL_M / t.volley_falloff_start_m - 1.0
	if hawk > MAX_NODE_KILL_TIME_CHANGE:
		msgs.append("Hawk widens the volley full-damage range by %.0f%%" % (hawk * 100.0))
	# Second Round: a 250 weakpoint shot as a share of the Brute's health.
	var second: float = NODE_SECOND_ROUND_WEAKPOINT_DAMAGE / t.brute_max_health
	if second > MAX_NODE_KILL_TIME_CHANGE:
		msgs.append("Second Round removes %.0f%% of a Brute's health" % (second * 100.0))
	# Quick Hands: switch time saved against the Brute weakpoint path (one switch in front of it).
	var path: float = brute_weakpoint_path_s(t) + t.mode_switch_s
	var quick: float = (t.mode_switch_s - NODE_QUICK_HANDS_SWITCH_S) / path
	if quick > MAX_NODE_KILL_TIME_CHANGE:
		msgs.append("Quick Hands cuts the Brute weakpoint path by %.0f%%" % (quick * 100.0))
	if msgs.is_empty():
		return ""
	return "Skill-tree node changes a kill time by more than 25%%: %s" % "; ".join(msgs)


## Claws in the Basin's waves (they are all Claws).
static func basin_claws() -> int:
	var total := 0
	for path: String in BASIN_WAVES:
		for spawn: Resource in (load(path) as Resource).get(&"spawns"):
			total += int(spawn.get(&"count"))
	return total


## Full bars earned over the Basin: the start, the damage and kill gains of weakpoint kills, and the
## parries. Body kills pay nothing. Ignores drain (it stops at the start value) and the gain lost
## while Rage is active.
static func basin_activations(t: Tuning) -> int:
	var per_kill: float = t.jackal_claw_max_health * t.rage_gain_per_weakpoint_damage \
		+ t.rage_gain_weakpoint_kill
	var total: float = t.rage_unlock_arena_start \
		+ float(basin_claws()) * BASIN_WEAKPOINT_SHARE * per_kill \
		+ float(BASIN_PARRIES) * t.rage_gain_parry
	return int(total / t.rage_max)


static func check_basin_activations(t: Tuning) -> String:
	var n: int = basin_activations(t)
	if n < 1 or n > 2:
		return "Windmill Basin gives %d Rage activations at a 60%% weakpoint share, target 1-2" % n
	return ""


# ---- tests ---------------------------------------------------------------------------------------

## Hard failure unless `id` is a known gap; then print the gap and pass.
func _verdict(id: String, message: String) -> void:
	if message == "":
		if KNOWN_GAPS.has(id):
			print("NOTE balance %s is now within target; remove it from KNOWN_GAPS" % id)
		return
	if KNOWN_GAPS.has(id):
		var gap: Dictionary = KNOWN_GAPS[id]
		print("WARN KNOWN GAP %s: computed %s, target %s (%s) -> %s" \
			% [id, gap["computed"], gap["target"], gap["note"], message])
		return
	fail(message)


func test_claw_weakpoint_ttk_rifle() -> void:
	_verdict("claw_weakpoint_ttk_rifle", check_claw_weakpoint_ttk(Tune.data))


func test_claw_body_ttk_rifle() -> void:
	_verdict("claw_body_ttk_rifle", check_claw_body_ttk(Tune.data))


func test_brute_weakpoint_path_pistol() -> void:
	_verdict("brute_weakpoint_path_pistol", check_brute_weakpoint_path(Tune.data))


func test_brute_body_ttk_pistol() -> void:
	_verdict("brute_body_ttk_pistol", check_brute_body_ttk(Tune.data))


func test_rage_full_bar_weakpoint_damage() -> void:
	_verdict("rage_full_bar", check_rage_full_bar(Tune.data))


func test_rage_activations_in_windmill_basin() -> void:
	_verdict("basin_activations", check_basin_activations(Tune.data))


func test_weakpoint_advantage_reference_arena() -> void:
	_verdict("weakpoint_advantage", check_weakpoint_advantage(Tune.data))


func test_skill_node_guard() -> void:
	_verdict("skill_node_guard", check_skill_node_guard(Tune.data))


func test_known_gaps_are_printed_table() -> void:
	var t: Tuning = Tune.data
	print("BALANCE computed vs target:")
	print("  claw WP TTK rifle      %.2f s   (<= 0.6)" % rifle_ttk(t, t.jackal_claw_max_health, true))
	print("  claw body TTK rifle    %.2f s   (1.0-2.0)" % rifle_ttk(t, t.jackal_claw_max_health, false))
	print("  brute WP path pistol   %.2f s   (4.5-8)" % brute_weakpoint_path_s(t))
	print("  brute body TTK pistol  %.2f s   (>= 15)" % brute_body_ttk_pistol_s(t))
	print("  rage full bar          %.0f dmg  (about 1000)" % rage_weakpoint_damage_for_full_bar(t))
	print("  Basin activations      %d       (1-2)" % basin_activations(t))
	print("  WP advantage L1A1W1    %.0f%%     (>= 35)" % ((1.0 - reference_arena_s(t, true) / reference_arena_s(t, false)) * 100.0))
	for id: String in KNOWN_GAPS:
		var gap: Dictionary = KNOWN_GAPS[id]
		print("  KNOWN_GAPS %s: computed %s, target %s" % [id, gap["computed"], gap["target"]])
