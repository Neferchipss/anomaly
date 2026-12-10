extends RefCounted
## #843: every weapon sound id plays its recorded file (not the synth), takes never repeat back to back.

const WeaponAudioScript := preload("res://audio/weapons/weapon_audio.gd")
const WEAPON_AUDIO_SCENE := preload("res://audio/weapons/weapon_audio.tscn")
const GUN_SCENE := preload("res://weapons/multi_f/multi_f.tscn")
const AudioBusesScript := preload("res://audio/audio_buses.gd")

## id -> [take key in WeaponAudio, minimum takes, max seconds]
const IDS: Dictionary = {
	"sfx_weapon_pistol_fire": [&"pistol", 4, 0.31],
	"sfx_weapon_rifle_fire": [&"rifle", 4, 0.23],
	"sfx_weapon_volley_fire": [&"volley", 3, 0.56],
	"sfx_weapon_mode_switch": [&"mode_switch", 3, 0.26],
	"sfx_weapon_reload_pistol": [&"reload_pistol", 2, 1.01],
	"sfx_weapon_reload_rifle": [&"reload_rifle", 2, 1.61],
	"sfx_weapon_reload_volley": [&"reload_volley", 2, 2.01],
	"sfx_weapon_dry_fire": [&"dry_fire", 2, 0.15],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _mount() -> WeaponAudioScript:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var audio: WeaponAudioScript = WEAPON_AUDIO_SCENE.instantiate() as WeaponAudioScript
	tree.root.add_child(audio)
	return audio


func _unmount(audio: Node) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if audio.is_inside_tree():
		tree.root.remove_child(audio)
	audio.free()


func _is_file_backed(stream: AudioStream) -> bool:
	return stream is AudioStreamOggVorbis and stream.resource_path.ends_with(".ogg") \
			or stream is AudioStreamOggVorbis and stream.get_length() > 0.0


func test_files_exist_and_load_as_audio_streams() -> void:
	for id: String in IDS:
		var min_takes: int = int(IDS[id][1])
		var max_len: float = float(IDS[id][2])
		var found: int = 0
		for n: int in range(1, 9):
			var path: String = "res://audio/sfx/weapons/%s_%02d.ogg" % [id, n]
			if not FileAccess.file_exists(ProjectSettings.globalize_path(path)):
				continue
			found += 1
			var stream: AudioStream = null
			if ResourceLoader.exists(path):
				stream = ResourceLoader.load(path) as AudioStream
			else:
				stream = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path))
			if stream == null:
				fail("%s does not load as an AudioStream" % path)
				continue
			if stream.get_length() <= 0.02 or stream.get_length() > max_len:
				fail("%s length %.3f s outside 0.02..%.2f s" % [path, stream.get_length(), max_len])
		if found < min_takes:
			fail("%s has %d takes, expected at least %d" % [id, found, min_takes])


func test_every_id_is_loaded_by_weapon_audio() -> void:
	var audio: WeaponAudioScript = _mount()
	for id: String in IDS:
		var key: StringName = IDS[id][0]
		var takes: Array = audio.get_takes(key)
		if takes.size() < int(IDS[id][1]):
			fail("%s: WeaponAudio loaded %d takes for %s" % [id, takes.size(), key])
		for take: Variant in takes:
			if not _is_file_backed(take as AudioStream):
				fail("%s: take is not a file-backed Ogg stream" % id)
	_unmount(audio)


func test_fire_and_switch_play_files_and_never_repeat_a_take() -> void:
	var audio: WeaponAudioScript = _mount()
	for key: StringName in [&"pistol", &"rifle", &"volley"]:
		var previous: AudioStream = null
		var seen: Dictionary = {}
		for i: int in range(24):
			Events.weapon_fired.emit(key, Vector3.ZERO, Vector3.FORWARD)
			var played: AudioStream = audio.get_last_played_stream()
			if not _is_file_backed(played):
				fail("%s shot %d did not play a file-backed stream" % [key, i])
			if played == previous:
				fail("%s played the same take twice in a row (shot %d)" % [key, i])
			if audio.get_last_played_bus() != AudioBusesScript.BUS_SFX:
				fail("%s did not route to the SFX bus" % key)
			if absf(audio.get_last_played_pitch() - 1.0) > 0.0301:
				fail("%s pitch %.4f outside +-3%%" % [key, audio.get_last_played_pitch()])
			seen[played] = true
			previous = played
		if seen.size() < 2:
			fail("%s used only %d takes in 24 shots" % [key, seen.size()])
	# Mode switch: alternate modes so each announcement plays.
	var last_switch: AudioStream = null
	var modes: Array[StringName] = [&"rifle", &"volley", &"pistol"]
	for i: int in range(12):
		Events.weapon_mode_changed.emit(modes[i % 3])
		var played: AudioStream = audio.get_last_played_stream()
		if not _is_file_backed(played):
			fail("mode switch %d did not play a file" % i)
		if played == last_switch:
			fail("mode switch played the same take twice in a row")
		last_switch = played
	_unmount(audio)


func test_reload_and_dry_fire_play_files_from_the_gun_signals() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var gun: Node3D = GUN_SCENE.instantiate() as Node3D
	tree.root.add_child(gun)
	var audio: WeaponAudioScript = gun.get_node_or_null("WeaponAudio") as WeaponAudioScript
	if audio == null:
		fail("multi_f.tscn has no WeaponAudio child, so the real game plays no gun sound")
		tree.root.remove_child(gun)
		gun.free()
		return
	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		var key: StringName = StringName("reload_%s" % mode)
		var previous: AudioStream = null
		for i: int in range(8):
			gun.emit_signal(&"reload_started", mode)
			var played: AudioStream = audio.get_last_played_stream()
			if not _is_file_backed(played) or not (played in audio.get_takes(key)):
				fail("reload_started(%s) did not play one of the %s takes" % [mode, key])
			if played == previous:
				fail("reload %s repeated a take" % mode)
			previous = played
	var prev_dry: AudioStream = null
	for i: int in range(8):
		gun.emit_signal(&"dry_fired", &"pistol")
		var dry: AudioStream = audio.get_last_played_stream()
		if not _is_file_backed(dry) or not (dry in audio.get_takes(&"dry_fire")):
			fail("dry_fired did not play a dry_fire take")
		if dry == prev_dry:
			fail("dry fire repeated a take")
		prev_dry = dry
	if audio.get_reload_play_count() != 24 or audio.get_dry_play_count() != 8:
		fail("play counts wrong: reload %d dry %d" % [audio.get_reload_play_count(), audio.get_dry_play_count()])
	if audio.get_last_played_bus() != AudioBusesScript.BUS_SFX:
		fail("reload/dry did not route to the SFX bus")
	tree.root.remove_child(gun)
	gun.free()


func test_gun_emits_reload_and_dry_signals() -> void:
	var gun: Node3D = GUN_SCENE.instantiate() as Node3D
	var got: Array = []
	gun.connect(&"reload_started", func(m: StringName) -> void: got.append(&"reload_" + m))
	gun.connect(&"dry_fired", func(m: StringName) -> void: got.append(&"dry_" + m))
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(gun)
	# Spend the pistol magazine, then reload: the signal carries the mode.
	var ammo: Dictionary = gun.get("_ammo")
	ammo[&"pistol"].in_mag = 0
	gun.call(&"reload")
	if not got.has(&"reload_pistol"):
		fail("MultiF.reload() did not emit reload_started(pistol), got %s" % [got])
	tree.root.remove_child(gun)
	gun.free()


func test_the_player_scene_carries_the_gun_audio() -> void:
	# The gun (and so its WeaponAudio child) ships inside the player, which every level instances.
	var packed: PackedScene = load("res://player/player.tscn") as PackedScene
	var state: SceneState = packed.get_state()
	var found: bool = false
	for i: int in range(state.get_node_count()):
		if state.get_node_instance(i) != null and state.get_node_instance(i).resource_path == "res://weapons/multi_f/multi_f.tscn":
			found = true
	if not found:
		fail("player.tscn no longer instances multi_f.tscn, so the gun audio would not be in the game")
