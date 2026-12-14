extends RefCounted
## #1517: the story beats follow their arenas into the 3 levels. Each marker carries `story_beat` text, stands
## over walkable floor on the route, and `StoryCaptions` shows it when the player's camera gets there.

const CaptionsScene := preload("res://ui/story/story_captions.tscn")
const BEATS: Dictionary = {
	"res://levels/level2/level_2.tscn": ["StoryBeat_ScorchedBusHull"],
	"res://levels/level3/level_3.tscn": [
		"StoryBeat_FailedLastStand", "StoryBeat_FailedLastStandGallery",
		"StoryBeat_WhatTheWreckWasHarvesting", "StoryBeat_TheWreckWakesUp",
	],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_each_level_shows_its_story_beats_on_the_route() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in BEATS:
		var level: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(level)
		tree.current_scene = level
		for i: int in 4:
			await tree.physics_frame
		var found: Dictionary = {}
		for node: Node in level.find_children("StoryBeat_*", "Node3D", true, false):
			if node.has_meta(&"story_beat"):
				found[String(node.name)] = node
		var names: Array = found.keys()
		names.sort()
		var want: Array = (BEATS[path] as Array).duplicate()
		want.sort()
		if names != want:
			fail("%s has beats %s, expected %s" % [path, names, want])
		for beat: String in found:
			var marker: Node3D = found[beat]
			var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
			var ray := PhysicsRayQueryParameters3D.create(marker.global_position, marker.global_position + Vector3.DOWN * 4.0)
			if space.intersect_ray(ray).is_empty():
				fail("%s: no floor within 4 m under %s at %s" % [path, beat, marker.global_position])
			var captions: StoryCaptions = CaptionsScene.instantiate() as StoryCaptions
			var camera := Camera3D.new()
			level.add_child(camera)
			camera.global_position = marker.global_position
			camera.make_current()
			level.add_child(captions)
			await tree.process_frame
			await tree.process_frame
			var label: Label = captions.get_node("%CaptionLabel") as Label
			if str(marker.get_meta(&"story_beat")).begins_with("[") or label.text.begins_with("[") or label.text.is_empty():
				fail("%s: %s shows no caption, or placeholder text" % [path, beat])
			captions.free()
			camera.free()
		tree.root.remove_child(level)
		tree.current_scene = null
		level.free()
