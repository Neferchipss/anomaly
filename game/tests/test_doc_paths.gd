extends RefCounted
## Doc paths (#1396): every back-ticked path in kb/*.md, design/*.md and swarm/*.md that starts
## with game/, kb/, design/, swarm/, scripts/ or res:// must exist, so a worker following a guide
## never lands on a renamed or cut file. Tokens with `*`, `<` or an ellipsis are patterns and are skipped.

const DIRS: Array[String] = ["kb", "design", "swarm"]
const PREFIXES: Array[String] = ["game/", "kb/", "design/", "swarm/", "scripts/", "res://"]
## Paths a doc names on purpose although they are absent (each needs a reason).
const ALLOW: Array[String] = [
	# Local-only folder of third-party images, never committed (kb/art-bible.md).
	"design/refs/moodboard/",
	# A folder a spike may be moved to; it is only created when a spike needs it (swarm/PROTOCOL.md).
	"game/spikes/",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _root() -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()


func _exists(token: String) -> bool:
	var rel: String = token
	if rel.begins_with("res://"):
		rel = "game/" + rel.trim_prefix("res://")
	var abs_path: String = _root().path_join(rel).trim_suffix("/")
	return FileAccess.file_exists(abs_path) or DirAccess.dir_exists_absolute(abs_path)


func test_every_doc_path_exists() -> void:
	var token_re := RegEx.create_from_string("`([^`\\s]+)`")
	for d: String in DIRS:
		var dir: DirAccess = DirAccess.open(_root().path_join(d))
		if dir == null:
			fail("cannot open %s" % d)
			continue
		for fname: String in dir.get_files():
			if not fname.ends_with(".md"):
				continue
			var text: String = FileAccess.get_file_as_string(_root().path_join(d).path_join(fname))
			for m: RegExMatch in token_re.search_all(text):
				var token: String = m.get_string(1)
				var starts := false
				for p: String in PREFIXES:
					if token.begins_with(p):
						starts = true
				if not starts or token.contains("*") or token.contains("<") or token.contains("\u2026") or token in ALLOW:
					continue
				if not _exists(token):
					fail("%s/%s: `%s` does not exist" % [d, fname, token])
