class_name SatchelRefundLimit
extends RefCounted
## One shared limit for every free satchel refund (D-005 A §3): Return Charge and the parry satchel
## drop both call `try_claim()`, so together they pay at most once per `skill_return_charge_limit_s`.

static var _last_s: float = -INF
## Added to the real clock; tests move it forward instead of waiting.
static var clock_offset_s: float = 0.0


static func _now_s() -> float:
	return Time.get_ticks_msec() / 1000.0 + clock_offset_s


## True (and starts the limit) if no refund was paid within the limit.
static func try_claim() -> bool:
	var now: float = _now_s()
	if now - _last_s < Tune.data.skill_return_charge_limit_s:
		return false
	_last_s = now
	return true


static func reset() -> void:
	_last_s = -INF
	clock_offset_s = 0.0
