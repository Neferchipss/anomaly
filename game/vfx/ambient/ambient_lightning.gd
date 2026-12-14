extends MeshInstance3D
## A strike behind the wreck now and then (#2079): at least `MIN_GAP_S` apart, one soft pulse, none with Reduce
## flashing on.

const SettingsScript := preload("res://ui/options/settings.gd")

const MIN_GAP_S := 12.0
const EXTRA_GAP_S := 9.0
const RISE_S := 0.08
const FLASH_S := 0.7

var _wait_s: float = 4.0
var _age_s: float = -1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2079
	visible = false


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if SettingsScript.shared().get_value(&"reduce_flashing") == true:
		_age_s = -1.0
		visible = false
		return
	if _age_s >= 0.0:
		_age_s += delta
		if _age_s >= FLASH_S:
			_age_s = -1.0
	_wait_s -= delta
	if _wait_s <= 0.0:
		_wait_s = MIN_GAP_S + 0.1 + _rng.randf() * EXTRA_GAP_S
		_age_s = 0.0
		(material_override as ShaderMaterial).set_shader_parameter(&"bolt_seed", _rng.randf() * 100.0)
	visible = _age_s >= 0.0
	if visible:
		var level: float = minf(_age_s / RISE_S, 1.0) * (1.0 - smoothstep(RISE_S, FLASH_S, _age_s))
		(material_override as ShaderMaterial).set_shader_parameter(&"flash", level)


func is_flashing() -> bool:
	return _age_s >= 0.0
