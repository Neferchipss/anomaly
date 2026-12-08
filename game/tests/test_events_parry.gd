extends RefCounted

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_events_declares_parry_succeeded() -> void:
	if not Events.has_signal(&"parry_succeeded"):
		fail("Events is missing signal parry_succeeded")
