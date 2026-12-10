extends SceneTree

const FILES: Array[String] = [
	"res://tests/test_stagger_halo_palette.gd",
	"res://tests/test_enemy_base.gd",
	"res://tests/test_jackal_claw.gd",
]


func _initialize() -> void:
	var bad := 0
	for path: String in FILES:
		var t: Object = load(path).new()
		for m: Dictionary in t.get_method_list():
			var n: String = m["name"]
			if n.begins_with("test_"):
				await t.call(n)
		var f: Array = t.get("_failed") if t.get("_failed") != null else []
		print("%s: %d failures %s" % [path, f.size(), f])
		bad += f.size()
	print("TOTAL FAILURES ", bad)
	quit(1 if bad > 0 else 0)
