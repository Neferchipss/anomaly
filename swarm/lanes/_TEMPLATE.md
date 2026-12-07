# Lane: <name>

<!-- Copy to swarm/lanes/<lane-id>.md. Keep under ~150 lines. Update it in the same PR that changes how the lane works. -->

## What this lane is
One or two sentences: what part of the game lives here.

## What exists
| Thing | Where | Notes |
|---|---|---|
| e.g. Fodder enemy | res://game/enemies/fodder/fodder.tscn | chase + melee, uses Health contract |

## Rules
- Conventions specific to this lane (naming, scene structure, which nodes to use).
- Folders: only change files under this lane's `owns` paths (see swarm/lanes.json).

## Contracts this lane uses
- e.g. `health`, `event-bus` (see the Contracts thread)

## Gotchas
- Things that broke before and how to avoid them.
