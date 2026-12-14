extends SceneTree
## Plays the four film shots and saves three pictures of each (start, middle, end) into
## game/art/cinematic/film_machine/proof/. Needs a GPU window:
##   godot --path game --rendering-driver vulkan --fixed-fps 30 --resolution 1280x720 --script <abs path of this file>

const SHOTS := ["shot_1_eye", "shot_2_rise", "shot_3_foot", "shot_4_fall"]
const OUT := "res://art/cinematic/film_machine/proof/"

var _frame := 0
var _index := -1
var _node: Node = null
var _length := 0.0
var _marks: Array = []
var _stage := 0


func _initialize() -> void:
	_next()


func _next() -> void:
	if _node != null:
		_node.queue_free()
	_index += 1
	if _index >= SHOTS.size():
		quit()
		return
	_node = (load("res://art/cinematic/film_machine/%s.tscn" % SHOTS[_index]) as PackedScene).instantiate()
	root.add_child(_node)
	var player := _node.get_node("AnimationPlayer") as AnimationPlayer
	_length = player.get_animation("shot").length
	_marks = [0.1, _length * 0.5, _length - 0.05]
	_frame = 0
	_stage = 0


func _process(_delta: float) -> bool:
	if _node == null:
		return false
	_frame += 1
	var t := _frame / 30.0
	if _stage < _marks.size() and t >= _marks[_stage]:
		var img := root.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(OUT + "%s_%d.png" % [SHOTS[_index], _stage + 1]))
		_stage += 1
	if t > _length + 0.1:
		_next()
	return false
