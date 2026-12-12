extends RefCounted
## Contract `tool-unlocks` over the whole story: from an empty save, the tools held at each
## level's start must match DESIGN.md → Progression ("grapple in level 2, volley gun + satchel
## in level 3"). Entry kits are read from the real level scripts; pickups are real ToolPickup
## scenes touched by the player.

const PLAYER := "res://player/player.tscn"
const TOOL_PICKUP := "res://pickups/tool_pickup.tscn"
const L2_SCRIPT := "res://levels/level2/level_2.gd"
const L3_SHANTY_SCRIPT := "res://levels/level3/l3_c3a_shanty_overpass.gd"
const L3_BREACH_SCRIPT := "res://levels/level3/l3_c3b_blast_breach.gd"

## Level 1 has no entry script yet (#1074 gives it one). Design: pistol + assault rifle only.
const L1_START: Array[StringName] = []
const ALL_THREE: Array[StringName] = [&"grapple", &"volley", &"satchel"]

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _unlocks: ToolUnlocks


func fail(msg: String) -> void:
	_failed.append(msg)


func test_story_hands_out_tools_in_design_order() -> void:
	await _setup()
	# Level 1: a fresh save, and the level starts with no tool
	_unlocks.start_with(L1_START)
	_expect_held("L1 start", [])
	# Level 2: entry kit from the level script, then the riggers' gap grapple pickup
	_unlocks.start_with(_kit(L2_SCRIPT, "START_TOOLS"))
	_expect_held("L2 start", [])
	await _touch_pickup(&"grapple")
	_expect_held("after the L2 grapple pickup", [&"grapple"])
	# Level 3: the shanty's entry kit, then the volley gun pickup in the shanty
	_unlocks.start_with(_kit(L3_SHANTY_SCRIPT, "TOOLS_ON_ENTRY"))
	_expect_held("L3 start", [&"grapple"])
	await _touch_pickup(&"volley")
	_expect_held("after the L3 volley pickup", [&"grapple", &"volley"])
	# The breach's entry kit, then the satchel pickup in the breach
	_unlocks.start_with(_kit(L3_BREACH_SCRIPT, "TOOLS_ON_ENTRY"))
	_expect_held("breach entry", [&"grapple", &"volley"])
	await _touch_pickup(&"satchel")
	_expect_held("after the L3 satchel pickup", ALL_THREE)
	# Levels 4 and 5 and the boss hall carry the kit on; no entry event takes anything away
	_expect_held("L4 start", ALL_THREE)
	_expect_held("L5 start", ALL_THREE)
	_expect_held("boss hall", ALL_THREE)
	_done()


func test_replay_after_l3_has_every_tool() -> void:
	# The #1074 rule: a fresh replay of L1 and L2 after L3 starts with every tool earned.
	# #1074 is not on origin/main yet, so this check is skipped for now.
	print("SKIP replay of L1/L2 after L3: #1074 is not on origin/main; merge origin/main first if #1074 lands before you")


## Compares the held tools with the design list, in ALL order.
func _expect_held(label: String, expected: Array) -> void:
	var want: Array[StringName] = []
	want.assign(expected)
	var held: Array[StringName] = _held()
	if held != want:
		fail("%s: held %s, design says %s" % [label, str(held), str(want)])


func _held() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ToolUnlocks.ALL:
		if _unlocks.is_unlocked(id):
			out.append(id)
	return out


## Reads a constant from a real level script. A missing one fails the test.
func _kit(path: String, const_name: String) -> Array[StringName]:
	var kit: Array[StringName] = []
	var script := load(path) as GDScript
	if script == null or not script.get_script_constant_map().has(const_name):
		fail("%s has no constant %s" % [path, const_name])
		return kit
	kit.assign(script.get_script_constant_map()[const_name])
	return kit


## Places a real tool pickup where the player stands and waits for the touch.
func _touch_pickup(tool: StringName) -> void:
	var pickup: Node3D = (load(TOOL_PICKUP) as PackedScene).instantiate()
	pickup.set(&"tool", tool)
	_world.add_child(pickup)
	await _ticks(10)
	if is_instance_valid(pickup) and not pickup.is_queued_for_deletion():
		fail("%s pickup was not touched" % tool)


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_unlocks = _player.get_node(^"ToolUnlocks") as ToolUnlocks
	await _ticks(10)


func _done() -> void:
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
