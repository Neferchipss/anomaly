extends RefCounted

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_fails_on_purpose() -> void:
	fail("on purpose")
