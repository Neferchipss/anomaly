extends Resource
## One mode of the Multi-F Gun. The resource names the mode and how its trigger works;
## every number is read from `Tune.data.<id>_*` (contract `tuning`).

## `&"pistol"`, `&"rifle"` or `&"volley"` (contract `event-bus`), also the tuning prefix.
@export var id: StringName
## Keeps firing while `fire` is held; otherwise one shot per press.
@export var automatic: bool = false


func damage() -> float:
	return _tuned("damage")


func fire_rate() -> float:
	return _tuned("fire_rate")


func mag_size() -> int:
	return _tuned("mag_size")


## `-1` is infinite.
func reserve_max() -> int:
	return _tuned("reserve_max")


func reload_s() -> float:
	return _tuned("reload_s")


func spread_deg() -> float:
	return _tuned("spread_deg")


## Damage fraction at `distance_m`: 1 up to `falloff_start_m`, then linear down to `falloff_min`
## at `falloff_end_m` and beyond. A mode without those tuning fields has no falloff.
func falloff(distance_m: float) -> float:
	var end: Variant = _tuned("falloff_end_m")
	if end == null:
		return 1.0
	var t: float = clampf(inverse_lerp(_tuned("falloff_start_m"), end, distance_m), 0.0, 1.0)
	return lerpf(1.0, _tuned("falloff_min"), t)


func pellets() -> int:
	var count: Variant = _tuned("pellets")
	return int(count) if count != null else 1


func _tuned(field: String) -> Variant:
	return Tune.data.get("%s_%s" % [id, field])
