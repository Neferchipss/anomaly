extends CanvasLayer
## Proof sheet for the skill tree's brain (#523). Runs a short scenario on its own
## Skills node (own save file, the player's save is untouched) and draws each step.

const SkillsScript := preload("res://autoload/skills.gd")
const SkillTreeScript := preload("res://core/skill_tree.gd")
const SAVE := "user://skills_proof.cfg"

var _y: float = 96.0


func _ready() -> void:
	_rect(Vector2.ZERO, Vector2(1280, 720), Color("14110f"))
	_text("Skill tree brain: points, purchases, spending window, save", Vector2(24, 24), 28)
	DirAccess.remove_absolute(SAVE)
	var skills: Node = SkillsScript.new()
	skills.save_path = SAVE
	add_child(skills)
	_line(skills, "New game: %d nodes in the tree" % SkillTreeScript.NODES.size(), SkillTreeScript.NODES.size() == 18)
	skills.award(&"arena:l1_a1_dry_cistern", 1)
	_line(skills, "Cleared the first arena (+1 point)", skills.points_earned() == 1)
	var bought: bool = skills.buy(&"quick_hands")
	_line(skills, "Buy quick_hands: %s" % ("bought" if bought else "refused"), bought)
	skills._on_arena_started(&"l1_a2_windmill_basin")
	var closed_buy: bool = skills.buy(&"scavenger")
	_line(skills, "Arena running, buy scavenger: %s (tree closed)" % ("bought" if closed_buy else "refused"), not closed_buy)
	skills._on_arena_cleared(&"l1_a2_windmill_basin")
	_line(skills, "Arena cleared: tree open again, +1 point", skills.is_open() and skills.points_earned() == 2)
	var reloaded: Node = SkillsScript.new()
	reloaded.save_path = SAVE
	add_child(reloaded)
	var same: bool = reloaded.points_earned() == skills.points_earned() and reloaded.owned_ids() == skills.owned_ids()
	_line(reloaded, "Reloaded from the save file: same points and nodes", same)
	skills.refund_all()
	_line(skills, "Refund all: every point back", skills.points_free() == skills.points_earned())
	DirAccess.remove_absolute(SAVE)


func _line(skills: Node, what: String, ok: bool) -> void:
	_rect(Vector2(24, _y), Vector2(14, 14), Color("3d9a50") if ok else Color("c0392b"))
	_text(what, Vector2(52, _y - 10), 22)
	var state: String = "points %d earned, %d free, owned %s, tree %s" % [skills.points_earned(), skills.points_free(), skills.owned_ids(), "open" if skills.is_open() else "closed"]
	_text(state, Vector2(52, _y + 18), 15, Color("a89f91"))
	_y += 76.0


func _rect(at: Vector2, size: Vector2, color: Color) -> void:
	var rect := ColorRect.new()
	rect.position = at
	rect.size = size
	rect.color = color
	add_child(rect)


func _text(value: String, at: Vector2, font_size: int, color := Color("efe6d8")) -> void:
	var label := Label.new()
	label.text = value
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)
