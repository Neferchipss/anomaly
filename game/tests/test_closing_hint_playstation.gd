extends RefCounted
## #2348: the ending film's skip hint names the button the pad in hand really has.

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_pad_hint_follows_the_pad_name() -> void:
	var before: String = InputGlyphs.joy_name_override
	InputGlyphs.joy_name_override = "PS5 Controller"
	var ps: String = ClosingCinematic.hint_text(true)
	var want: String = "Hold " + InputGlyphs.pad_button_label(JOY_BUTTON_A) + " to skip"
	if ps != want or ps == "Hold A to skip":
		fail("PlayStation hint was '%s', wanted '%s'" % [ps, want])
	InputGlyphs.joy_name_override = "Xbox Series Controller"
	var xbox: String = ClosingCinematic.hint_text(true)
	if xbox != "Hold A to skip":
		fail("Xbox hint was '%s'" % xbox)
	var keys: String = ClosingCinematic.hint_text(false)
	if keys != "Hold ENTER to skip":
		fail("keyboard hint was '%s'" % keys)
	InputGlyphs.joy_name_override = before
