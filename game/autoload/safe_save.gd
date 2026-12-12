class_name SafeSave
extends RefCounted
## Crash-safe save files: write to `<path>.tmp`, rename over the real file only when the write worked.
## If the rename fails the previous file is kept as `<path>.bak`. Reads never push errors.


static func write_text(path: String, text: String) -> bool:
	var tmp: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("SafeSave: cannot write %s (error %d)" % [tmp, FileAccess.get_open_error()])
		return false
	var ok: bool = file.store_string(text)
	file.flush()
	file.close()
	if not ok or FileAccess.get_open_error() != OK:
		DirAccess.remove_absolute(tmp)
		push_warning("SafeSave: write to %s failed" % tmp)
		return false
	return _commit(tmp, path)


## Saves a ConfigFile the same way. Returns true on success.
static func write_config(cfg: ConfigFile, path: String) -> bool:
	var tmp: String = path + ".tmp"
	var err: Error = cfg.save(tmp)
	if err != OK:
		DirAccess.remove_absolute(tmp)
		push_warning("SafeSave: could not save %s (error %d)" % [tmp, err])
		return false
	return _commit(tmp, path)


## Parsed JSON of the file, or null when it is missing, empty or not JSON. Never errors.
static func read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var text: String = FileAccess.get_file_as_string(path)
	if text.strip_edges() == "":
		return null
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data


## Loads a ConfigFile quietly. Returns null when missing or damaged.
static func read_config(path: String) -> ConfigFile:
	if not FileAccess.file_exists(path):
		return null
	var cfg := ConfigFile.new()
	var printing: bool = Engine.print_error_messages
	Engine.print_error_messages = false
	var err: Error = cfg.load(path)
	Engine.print_error_messages = printing
	return cfg if err == OK else null


static func _commit(tmp: String, path: String) -> bool:
	if DirAccess.rename_absolute(tmp, path) == OK:
		return true
	# Rename over an existing file failed: keep the old one as .bak, then move the new one in.
	var bak: String = path + ".bak"
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		DirAccess.rename_absolute(path, bak)
	if DirAccess.rename_absolute(tmp, path) == OK:
		return true
	if FileAccess.file_exists(bak) and not FileAccess.file_exists(path):
		DirAccess.rename_absolute(bak, path)
	DirAccess.remove_absolute(tmp)
	push_warning("SafeSave: could not replace %s" % path)
	return false
