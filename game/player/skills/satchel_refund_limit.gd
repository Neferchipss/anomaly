class_name SatchelRefundLimit
extends RefCounted
## One shared limit for every free satchel refund (D-005 A §3): Return Charge and the parry satchel
## drop both call `try_claim()`, so together they pay at most once per `skill_return_charge_limit_s`.

## Summed physics deltas can stop a hair short of zero.
const TIME_EPSILON := 0.0001

## Game time until the next claim; `advance()` counts it down, so it stops while paused.
static var _left_s: float = 0.0


static func advance(delta: float) -> void:
	_left_s = maxf(_left_s - delta, 0.0)


## True (and starts the limit) if no refund was paid within the limit.
static func try_claim() -> bool:
	if _left_s > TIME_EPSILON:
		return false
	_left_s = Tune.data.skill_return_charge_limit_s
	return true


static func reset() -> void:
	_left_s = 0.0
