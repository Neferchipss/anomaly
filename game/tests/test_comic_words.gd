extends RefCounted
## #2076: every in-world comic word (CLANG!, PERFECT, PERFECT x3, damage and weak-point numbers,
## break words, the Rage BOOM) is drawn by `ComicWord`, never in the default font.

const ParryScene := preload("res://vfx/parry/parry_feedback.tscn")
const NumbersScene := preload("res://ui/damage_numbers/damage_numbers.tscn")
const BurstScene := preload("res://vfx/rage/rage_burst_vfx.tscn")
const BreakFxScene := preload("res://vfx/comic_words/break_fx.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _check_word(node: Node, what: String) -> void:
	var script: Script = node.get_script() if node != null else null
	if script == null or script.resource_path != "res://vfx/comic_words/comic_word.gd":
		fail("%s is not a ComicWord" % what)
		return
	var font: Font = (node as Label).get_theme_font(&"font")
	if font == null or font == ThemeDB.fallback_font or font.resource_path.is_empty():
		fail("%s uses the default font" % what)


func _add(scene: PackedScene) -> Node:
	var node: Node = scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	return node


func test_parry_words() -> void:
	var fx: Node = _add(ParryScene)
	var enemy := Node3D.new()
	fx.add_child(enemy)
	Events.parry_succeeded.emit(enemy)
	_check_word(fx.call(&"clang_label", 0), "CLANG!")
	for streak: int in [1, 3]:
		fx.call(&"_spawn_perfect", streak)
		var label: Label = fx.get(&"_perfect_label")
		if label.text != ("PERFECT" if streak == 1 else "PERFECT x3"):
			fail("word is %s" % label.text)
		_check_word(label, label.text)
	_check_word(fx.get(&"_full"), "+FULL")
	fx.free()


func test_damage_numbers() -> void:
	var numbers: Node = _add(NumbersScene)
	for weak: bool in [false, true]:
		var target := Node3D.new()
		numbers.add_child(target)
		Events.hit_landed.emit(target, Vector3.ZERO, Vector3.UP, 42.0, weak, false)
	var active: Array = numbers.call(&"get_active_numbers")
	if active.size() != 2:
		fail("expected 2 numbers, got %d" % active.size())
	for popup: Variant in active:
		_check_word(popup.label, "number")
		_check_word(popup.tag_label, "number tag")
	numbers.free()


func test_rage_word_and_break_word() -> void:
	var burst: Node = _add(BurstScene)
	burst.call(&"play", 8.0)
	var word: Variant = burst.get(&"word")
	if word == null:
		fail("no BOOM word")
	else:
		_check_word(word, "BOOM")
	burst.free()
	var source: String = FileAccess.get_file_as_string("res://vfx/comic_words/break_fx.gd")
	if not source.contains("ComicWord.new()"):
		fail("break words are not ComicWords")


func test_letters_are_seeded_per_word() -> void:
	var script: Script = load("res://vfx/comic_words/comic_word.gd")
	if script == null:
		fail("no ComicWord helper")
		return
	var a: Array = script.call(&"letter_jitter", "CLANG!")
	if a != script.call(&"letter_jitter", "CLANG!"):
		fail("same word must get the same letters")
	if a == script.call(&"letter_jitter", "PERFEC"):
		fail("different words must differ")
	if a.size() != 6 or a[0] == a[1]:
		fail("each letter must be rotated and scaled on its own")
