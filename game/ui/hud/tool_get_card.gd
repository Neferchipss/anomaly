class_name ToolGetCard
extends CanvasLayer
## Comic card shown for 2.5 s when the player picks up the grapple, volley gun or satchel (#833):
## "GOT THE GRAPPLE" plus the key to press, read live from the InputMap. Once per tool per save
## (`Progress.tools_shown`). Sits bottom left, above the health panel. Never pauses the game. Hears `Events.tool_unlocked` only.

const InputGlyphsScript := preload("res://ui/hud/input_glyphs.gd")
const ProgressScript := preload("res://player/progress.gd")
const LedgerSynthScript := preload("res://audio/ledger_audio_synth.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")

const SHOW_SECONDS := 2.5
const DESIGN_SIZE := Vector2(1280.0, 720.0)
const TITLES: Dictionary[StringName, String] = {
	&"grapple": "GOT THE GRAPPLE",
	&"volley": "GOT THE VOLLEY GUN",
	&"satchel": "GOT THE SATCHEL",
}

## Replaceable for tests; defaults to the shared save.
var progress: ProgressScript
var _gamepad: bool = false
var _tool: StringName = &""
var _time_left: float = 0.0
var _sting: AudioStreamPlayer

@onready var _root: Control = %Root
@onready var _panel: Control = %Panel
@onready var _title: Label = %TitleLabel
@onready var _controls: Label = %ControlsLabel


func _ready() -> void:
	_panel.visible = false
	set_process(false)
	AudioBusesScript.ensure_loaded()
	_sting = AudioStreamPlayer.new()
	_sting.name = "Sting"
	_sting.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_sting.stream = LedgerSynthScript.build(&"mark")
	_sting.volume_db = -8.0
	add_child(_sting)
	Events.tool_unlocked.connect(_on_tool_unlocked)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()


func _process(delta: float) -> void:
	step(delta)


## Advances the show timer; `_process` calls it, tests call it directly.
func step(delta: float) -> void:
	if _time_left <= 0.0:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_panel.visible = false
		set_process(false)


func set_gamepad(gamepad: bool) -> void:
	_gamepad = gamepad
	if _tool != &"":
		_refresh()


func is_showing() -> bool:
	return _panel.visible


func title_text() -> String:
	return _title.text


func controls_text() -> String:
	return _controls.text


func controls_for(tool: StringName) -> String:
	var g: bool = _gamepad
	match tool:
		&"grapple":
			return "[%s] HOOK · [%s] LET GO AND VAULT" % [
				InputGlyphsScript.get_action_label(&"grapple", g),
				InputGlyphsScript.get_action_label(&"jump", g),
			]
		&"satchel":
			var key: String = InputGlyphsScript.get_action_label(&"satchel", g)
			return "[%s] THROW · [%s] AGAIN TO BLOW" % [key, key]
		&"volley":
			return "[%s] VOLLEY MODE" % InputGlyphsScript.get_action_label(&"mode_volley", g)
	return ""


func _on_tool_unlocked(tool: StringName) -> void:
	# In the HUD the full-screen `ItemObtainedScreen` shows these items instead (#1957).
	if not TITLES.has(tool) or get_parent().has_node(^"ItemObtainedScreen"):
		return
	var save: ProgressScript = progress if progress != null else ProgressScript.shared()
	if save.has_shown_tool(tool):
		return
	save.mark_tool_shown(tool)
	_tool = tool
	_refresh()
	_time_left = SHOW_SECONDS
	_panel.visible = true
	set_process(true)
	if _sting.stream != null:
		_sting.play()


func _refresh() -> void:
	_title.text = TITLES.get(_tool, "")
	_controls.text = controls_for(_tool)


func _fit_to_viewport() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var factor: float = minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	if factor <= 0.0:
		return
	_root.scale = Vector2(factor, factor)
	_root.size = view / factor
