extends Node3D
## Level 1 side task (#1514): a loop-back shortcut from the Windmill Basin to the Dry Cistern. The `Gate`
## shutter in the doorway between them slams shut (chevrons) when the basin's arena starts and stays shut
## after it is cleared. With the grapple (picked up on the next link), the short detour is to yank `WinchHook`
## up in the Rigger's Gap: that opens the gate, lights `ReturnHook` on the basin's drop-in ledge and the
## warm-white lamp, and uncovers a Salvage crate on the ledge. Same "yank a hook to open it" rule as
## `SecretPocket`.

const ARENA_ID := &"l1_a2_windmill_basin"
const CACHE_PATH := ^"../Ledger/Props/BasinCrateWestDune"

var is_open: bool = false

@onready var _gate: BlastShutter = $Gate
@onready var _winch: GrapplePoint = $WinchHook
@onready var _return: GrapplePoint = $ReturnHook
@onready var _lamp: Node3D = $OpenLamp
@onready var _cache: Node3D = get_node_or_null(CACHE_PATH) as Node3D


func _ready() -> void:
	_return.enabled = false
	_lamp.visible = false
	_show_cache(false)
	Events.arena_started.connect(_on_arena_started)
	Events.grapple_started.connect(_on_grapple_started)
	Events.arena_cleared.connect(_on_arena_cleared)


func _exit_tree() -> void:
	if Events.arena_started.is_connected(_on_arena_started):
		Events.arena_started.disconnect(_on_arena_started)
	if Events.grapple_started.is_connected(_on_grapple_started):
		Events.grapple_started.disconnect(_on_grapple_started)
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)


func _on_arena_started(arena_id: StringName) -> void:
	if arena_id == ARENA_ID and not is_open:
		_gate.lock()


## CONTINUE / LOAD GAME restore the basin as cleared without ever emitting `arena_started` (#2379).
func _on_arena_cleared(arena_id: StringName) -> void:
	if arena_id == ARENA_ID and not is_open:
		_gate.lock(true)


func _on_grapple_started(point: Node3D) -> void:
	if point == _winch and not is_open:
		open()


func open() -> void:
	is_open = true
	_gate.unlock()
	_return.enabled = true
	_winch.enabled = false
	_lamp.visible = true
	_show_cache(true)


func _show_cache(shown: bool) -> void:
	if _cache == null:
		return
	_cache.visible = shown
	_cache.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
