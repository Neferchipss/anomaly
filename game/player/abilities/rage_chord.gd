class_name RageChord
extends Node
## Gamepad Rage is a chord: L3 and R3 pressed together, the second within `Tune.data.rage_chord_window_s`
## of the first (DESIGN, decided 2026-12-11). A single stick click does nothing.
## The InputMap keeps both stick buttons on `rage` (so Options and the glyphs show "L3 + R3"), and
## this node notes every stick click that isn't the completing half of a chord, and `just_pressed()`
## ignores the press that click made. `Rage` and the Burst read `just_pressed()`; the dash gates on Rage.
## Once the pad `rage` row is rebound to anything but exactly L3 + R3, there is no chord and this does nothing.

## Physics frame of the last stick click that was not the completing half of a chord.
static var _vetoed_physics_frame: int = -100

var _down_at_usec: Dictionary = {}  ## stick button -> Time.get_ticks_usec() of its press


func _input(event: InputEvent) -> void:
	var button := event as InputEventJoypadButton
	if button == null:
		return
	var index: int = button.button_index
	if index != JOY_BUTTON_LEFT_STICK and index != JOY_BUTTON_RIGHT_STICK:
		return
	if not button.pressed:
		_down_at_usec.erase(index)
		return
	var now: int = Time.get_ticks_usec()
	_down_at_usec[index] = now
	if not _is_chord_bound():
		return
	var other: int = JOY_BUTTON_RIGHT_STICK if index == JOY_BUTTON_LEFT_STICK else JOY_BUTTON_LEFT_STICK
	if _down_at_usec.has(other) and float(now - int(_down_at_usec[other])) / 1.0e6 <= Tune.data.rage_chord_window_s:
		_down_at_usec.erase(other)  # spent: a third click can't pair with this one again
		# The first click's press has long been skipped; make a fresh `rage` press for the chord.
		_vetoed_physics_frame = -100
		Input.action_release(&"rage")
		Input.action_press(&"rage")
		return
	# The engine already pressed `rage` for this click; `just_pressed()` will skip it.
	_vetoed_physics_frame = Engine.get_physics_frames()


## Use this instead of `Input.is_action_just_pressed(&"rage")`: the same, except that a lone stick click
## (the engine has already pressed `rage` for it) does not count.
static func just_pressed() -> bool:
	if not Input.is_action_just_pressed(&"rage"):
		return false
	return Engine.get_physics_frames() > _vetoed_physics_frame + 1


## True while the pad half of `rage` is exactly L3 + R3 (the default).
static func _is_chord_bound() -> bool:
	var sticks: int = 0
	for ev: InputEvent in InputMap.action_get_events(&"rage"):
		if ev is InputEventJoypadButton:
			var index: int = (ev as InputEventJoypadButton).button_index
			if index != JOY_BUTTON_LEFT_STICK and index != JOY_BUTTON_RIGHT_STICK:
				return false
			sticks += 1
		elif ev is InputEventJoypadMotion:
			return false
	return sticks == 2
