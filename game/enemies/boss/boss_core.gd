class_name BossCore
extends Node3D
## The Core of the final boss (contract `boss`, #553). Stub: a box with 4 petals, valves
## `Valve0..Valve2` and an `Iris`. Valves are shielded until `drop_petals()`; the iris cannot be hit
## until `open_iris(s)`.

signal valve_destroyed(index: int)
signal iris_killed()

var valves: Array[Area3D] = []
var iris: Area3D
var petals: Array[MeshInstance3D] = []
var _iris_health: Damageable
var _petals_down: bool = false
var _valves_dead: Array[bool] = [false, false, false]
var _valve_enabled: bool = false
var _iris_left: float = 0.0
var _attack_kind: StringName = &""
var _attack_left: float = 0.0
var _hang_height: float = 0.0


func _ready() -> void:
	BossStub.box(self, "Body", Vector3(4.0, 4.0, 4.0), Vector3.ZERO, BossStub.HULL)
	for i: int in 4:
		var a: float = float(i) * TAU / 4.0 + TAU / 8.0
		petals.append(BossStub.box(self, "Petal%d" % i, Vector3(0.4, 4.4, 2.0),
				Vector3(cos(a), 0.0, sin(a)) * 2.4, Color("#6a6065")))
	for i: int in 3:
		var a: float = float(i) * TAU / 3.0
		var v: Area3D = BossStub.weakpoint(self, "Valve%d" % i, Vector3(0.8, 0.8, 0.8),
				Vector3(cos(a) * 1.2, 2.3, sin(a) * 1.2), Tune.data.boss_valve_hp)
		(v.get("damageable") as Damageable).died.connect(_on_valve_died.bind(i))
		BossStub.set_enabled(v, false)
		valves.append(v)
	iris = BossStub.weakpoint(self, "Iris", Vector3(1.2, 1.2, 0.6), Vector3(0.0, 0.0, 2.1),
			Tune.data.boss_iris_hp)
	_iris_health = iris.get("damageable")
	_iris_health.died.connect(_on_iris_died)
	BossStub.set_enabled(iris, false)


func drop_petals() -> void:
	_petals_down = true
	for p: MeshInstance3D in petals:
		p.visible = false


func petals_down() -> bool:
	return _petals_down


## `&"plasma"` (cyan, parryable bolt, Phase 2) or `&"breath"` (furnace cone, Phase 3).
func attack(kind: StringName) -> void:
	if is_attacking():
		return
	_attack_kind = kind
	_attack_left = 1.0 if kind == &"breath" else 0.9


func is_attacking() -> bool:
	return _attack_left > 0.0


func set_hang_height(m: float) -> void:
	_hang_height = m
	position.y = m


func hang_height() -> float:
	return _hang_height


## Shows the iris as a weakpoint for `s` seconds (ticked by `advance`).
func open_iris(s: float) -> void:
	_iris_left = s
	BossStub.set_enabled(iris, true)


func is_iris_open() -> bool:
	return _iris_left > 0.0


## Shows or hides the valves (they glow once the petals are down and the phase wants them).
func set_valves_enabled(on: bool) -> void:
	_valve_enabled = on
	for i: int in valves.size():
		if not _valves_dead[i]:
			BossStub.set_enabled(valves[i], on and _petals_down)


## Puts the valves, petals and iris back (checkpoint resume at the start of Phase 2).
func reset() -> void:
	_petals_down = false
	for p: MeshInstance3D in petals:
		p.visible = true
	for i: int in valves.size():
		_valves_dead[i] = false
		(valves[i].get("damageable") as Damageable).max_health = Tune.data.boss_valve_hp
		BossStub.set_enabled(valves[i], false)
	_iris_health.max_health = Tune.data.boss_iris_hp
	_iris_left = 0.0
	BossStub.set_enabled(iris, false)


## Marks the valves dead and the petals gone without events (debug start at Phase 3).
func retire_valves() -> void:
	drop_petals()
	for i: int in valves.size():
		_valves_dead[i] = true
		BossStub.set_enabled(valves[i], false)
		valves[i].visible = false


func kill_valve(index: int) -> void:
	if not _petals_down:
		drop_petals()
	BossStub.kill(valves[index])


func kill_iris() -> void:
	BossStub.kill(iris)


func advance(delta: float) -> void:
	if _attack_left > 0.0:
		_attack_left = maxf(_attack_left - delta, 0.0)
	if _iris_left > 0.0:
		_iris_left = maxf(_iris_left - delta, 0.0)
		if _iris_left <= 0.0 and _iris_health.health > 0.0:
			BossStub.set_enabled(iris, false)


func _on_valve_died(_source: Node, _by_weakpoint: bool, index: int) -> void:
	_valves_dead[index] = true
	BossStub.set_enabled(valves[index], false)
	valves[index].visible = false
	valve_destroyed.emit(index)


func _on_iris_died(_source: Node, _by_weakpoint: bool) -> void:
	_iris_left = 0.0
	BossStub.set_enabled(iris, false)
	iris_killed.emit()
