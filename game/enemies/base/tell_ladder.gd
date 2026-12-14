class_name TellLadder
extends RefCounted
## D-008 (c): every enemy attack belongs to one warning step. `contact_s` is cue onset to contact for
## the cyan steps; for the heavy step (no cyan, answered by moving) it is the wind-up (the slam, like the
## jab, counts up to the blow). A new attack gets a row here (`test_tell_ladder.gd`).

const FAST := &"fast"
const COMMITTED := &"committed"
const HEAVY := &"heavy"


static func table() -> Array[Dictionary]:
	var d := Tune.data
	return [
		_row(&"claw_swipe", FAST, d.jackal_claw_swipe_tell_s),
		_row(&"brute_backhand", FAST, d.brute_backhand_tell_s),
		_row(&"boss_jab", FAST, d.boss_jab_tell_s + d.boss_arm_jab_strike_s * 0.5),
		# the lash winds up uncoloured, then lights this long before the tip arrives
		_row(&"cable_lash", FAST, minf(d.enemy_tell_fast_s, BossCable.lash_contact_s())),
		_row(&"generic_lead", FAST, d.enemy_parry_tell_lead_s),
		# these three light up at this time to contact; their wind-up before it is extra
		_row(&"pouncer_leap", COMMITTED, d.enemy_tell_committed_s),
		_row(&"kite_harpoon", COMMITTED, d.enemy_tell_committed_s),
		_row(&"boss_plasma", COMMITTED, d.enemy_tell_committed_s),
		_row(&"brute_stomp", HEAVY, d.brute_stomp_tell_s),
		_row(&"brute_charge", HEAVY, d.brute_charge_windup_s),
		_row(&"herald_blast", HEAVY, d.herald_blast_tell_s),
		_row(&"brute_gatling", HEAVY, d.brute_gatling_spinup_s),
		_row(&"boss_slam", HEAVY, d.boss_slam_tell_s + d.boss_arm_slam_strike_s * 0.5),
		_row(&"boss_sweep", HEAVY, d.boss_sweep_tell_s),
		_row(&"boss_breath", HEAVY, d.boss_core_breath_tell_s),
		_row(&"boss_swing", HEAVY, d.boss_cable_groan_s),
	]


static func _row(id: StringName, step: StringName, contact_s: float) -> Dictionary:
	return {"id": id, "step": step, "contact_s": contact_s}
