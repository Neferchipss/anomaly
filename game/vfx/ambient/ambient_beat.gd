extends RefCounted
## The Deadpump's beat (#2079): one double beat every `PERIOD_S`. Levels 4, 5 and the boss hall move to it.
## The shaders use the same numbers (`PERIOD_S`, `SECOND_S`).

const PERIOD_S := 2.4
const SECOND_S := 0.3
const DECAY_S := 0.09


## 0..1, a sharp rise on each of the two beats and a quick fall.
static func pump(t: float) -> float:
	var at: float = fposmod(t, PERIOD_S)
	return maxf(_hit(at), _hit(fposmod(at - SECOND_S, PERIOD_S)))


static func _hit(since: float) -> float:
	# The last few ms before a beat already count, so a beat lands exactly on its time.
	if since > PERIOD_S - 0.001:
		return 1.0
	return exp(-since / DECAY_S)
