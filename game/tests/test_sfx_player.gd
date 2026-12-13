extends RefCounted
## #845: footsteps by surface and the player's hurt sound play recorded takes, not the synth.

const DIR := "res://audio/sfx/player"
## id -> takes that passed the quality gate (sand takes 02-04 were too quiet)
const IDS: Dictionary = {
	&"sfx_player_footstep_sand": 1,
	&"sfx_player_footstep_concrete": 4,
	&"sfx_player_footstep_scrap": 4,
	&"sfx_player_footstep_metal": 4,
	&"sfx_player_footstep_grating": 4,
	&"sfx_player_hurt": 3,
}
## level scene -> surface its plain floor pieces sound like
const LEVELS: Dictionary = {
	"res://levels/level1/l1_a2_windmill_basin.tscn": &"sand",
	"res://levels/level2/l2_a1_crusher_pit.tscn": &"scrap",
	"res://levels/level3/l3_a2_overpass_plaza.tscn": &"concrete",
	"res://levels/level4/l4_a2_killing_yard.tscn": &"concrete",
	"res://levels/level5/l5_a1_furnace_foundry.tscn": &"grating",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_files_exist_and_load_as_audio_streams() -> void:
	for id: StringName in IDS:
		for n: int in range(1, int(IDS[id]) + 1):
			var path := "%s/%s_%02d.ogg" % [DIR, id, n]
			var stream := load(path) as AudioStream
			if stream == null:
				fail("%s does not load" % path)
			elif stream.get_length() > 0.4:
				fail("%s is %.2f s" % [path, stream.get_length()])


func test_each_surface_step_plays_a_recorded_take_never_twice_in_a_row() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio := PlayerMovementAudio.new()
	tree.root.add_child(audio)
	var played: Array = []
	audio.take_played.connect(func(id: StringName, stream: AudioStream) -> void:
		played.append([id, stream]))
	for surface: StringName in [&"sand", &"concrete", &"scrap", &"metal", &"grating"]:
		var id := StringName("sfx_player_footstep_%s" % surface)
		played.clear()
		for _i: int in 240:
			audio.step(1.0 / 60.0, true, Vector3(10.5, 0.0, 0.0), false, false, surface)
		_check_takes(id, played)
	tree.root.remove_child(audio)
	audio.free()


func test_player_damaged_plays_a_recorded_hurt_take() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio := PlayerMovementAudio.new()
	tree.root.add_child(audio)
	var played: Array = []
	audio.take_played.connect(func(id: StringName, stream: AudioStream) -> void:
		played.append([id, stream]))
	for _i: int in 12:
		Events.player_damaged.emit(10.0, 90.0, null)
		audio.step(0.5, true, Vector3.ZERO)
	_check_takes(&"sfx_player_hurt", played)
	# damage every tick (slag, fire) must not stack a hurt sound per tick
	played.clear()
	for _i: int in 30:
		Events.player_damaged.emit(0.5, 90.0, null)
		audio.step(1.0 / 60.0, true, Vector3.ZERO)
	if played.size() > 3:
		fail("hurt played %d times in 0.5 s of per-tick damage" % played.size())
	tree.root.remove_child(audio)
	audio.free()


func test_real_player_in_each_level_steps_on_its_surface_and_cries_out() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in LEVELS:
		var scene := (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(scene)
		for _i: int in 4:
			await tree.physics_frame
		var player := scene.find_child("Player", true, false) as Player
		var audio := player.get_node(^"MovementAudio") as PlayerMovementAudio
		var played: Array = []
		var on_take := func(id: StringName, stream: AudioStream) -> void:
			played.append([id, stream])
		audio.take_played.connect(on_take)
		for _i: int in 30:
			await tree.physics_frame
		# a ledge or a wall can eat one heading (the L2 pit): try the others until a step sounds
		for action: StringName in [&"move_forward", &"move_right", &"move_left", &"move_back"]:
			Input.action_press(action)
			for _i: int in 90:
				await tree.physics_frame
				if not played.is_empty():
					break
			Input.action_release(action)
			if not played.is_empty():
				break
		var want := StringName("sfx_player_footstep_%s" % LEVELS[path])
		if played.is_empty():
			fail("%s: no footstep (player at %s)" % [path, player.global_position])
		elif played[0][0] != want:
			fail("%s: stepped with %s, want %s" % [path, played[0][0], want])
		played.clear()
		(player.get_node(^"Health") as Node).call(&"apply_damage", 5.0, null)
		if played.size() != 1 or played[0][0] != &"sfx_player_hurt":
			fail("%s: damage played %s" % [path, played])
		audio.take_played.disconnect(on_take)
		tree.root.remove_child(scene)
		scene.free()


## Every take is a file from DIR for `id`, and with 2+ takes none repeats back to back.
func _check_takes(id: StringName, played: Array) -> void:
	if played.size() < 4:
		fail("%s: only %d plays" % [id, played.size()])
		return
	for i: int in played.size():
		var stream := played[i][1] as AudioStream
		if played[i][0] != id or not stream is AudioStreamOggVorbis \
				or not stream.resource_path.begins_with("%s/%s_" % [DIR, id]):
			fail("%s: played %s %s" % [id, played[i][0], stream])
			return
		if int(IDS[id]) > 1 and i > 0 and stream == played[i - 1][1]:
			fail("%s: same take twice in a row" % id)
			return
