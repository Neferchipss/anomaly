# Knowledge base

Read this index, then only the entries your task needs. Your lane file (`swarm/lanes/<lane>.md`) lists the ones that matter for your lane.

## Project documents
| Document | What it is |
|---|---|
| [design/DESIGN.md](../design/DESIGN.md) | The game: pitch, pillars, mechanics, scope, milestones. Every task traces back to it. |
| [art-bible](art-bible.md) | How it should look. |
| [guides/references](guides/references.md) + [references/](references/INDEX.md) | References first: find games that do it best, break them down, match the quality in our style. Every visual or audio task. |
| [design/BALANCE.md](../design/BALANCE.md) | Balance targets and the agents' test-and-balance loop. Any `type:balance` task, and any change to a number. |
| [CREDITS.md](../CREDITS.md) | Third-party assets and their licences. |
| [design/decisions/](../design/decisions/) | Council decisions: brief, research, proposals, ballots, result. Read the `result.md` of any decision your task cites. |
| [swarm/GROWTH.md](../swarm/GROWTH.md) | **Every task**: metrics, the Learned line, infeasible results, protected files, how routing and retros work. |
| [swarm/COUNCIL.md](../swarm/COUNCIL.md) | **Any `type:council` task**: how proposals, critiques and ballots work. |

## Guides — how we do things here
| Guide | Read when |
|---|---|
| [worker-setup-windows](guides/worker-setup-windows.md) | Setting up a machine to run workers: tools, the limited GitHub token, running `scripts/worker.mjs`. For people, not agents. |
| `scripts/agent-tools.mjs` | The fixed commands for status, syncing `main`, commits, tests, proof capture, PRs, blocked/infeasible (`node scripts/agent-tools.mjs` lists them). The only commands Antigravity workers can run. |
| [release](guides/release.md) | Shipping the Windows game: Godot 4.6.2 and templates, the test and export commands, `CREDITS.md`, launching the build and the release checklist. |
| [worker-quickstart](guides/worker-quickstart.md) | Your first task, or you're unsure what to do next. The whole protocol on one page. |
| [godot-rules](guides/godot-rules.md) | Any task that touches GDScript, scenes or shaders. |
| [proof-capture](guides/proof-capture.md) | Every task: how to make and attach the proof image your PR needs. |
| [reveal-reel](guides/reveal-reel.md) | Filming gameplay video or stills: the tool that plays and films staged shots by itself. |
| [headless-tests](guides/headless-tests.md) | A "Done when" line a machine can check. |
| [balance-runs](guides/balance-runs.md) | Running headless bot balance playthroughs (`agent-tools.mjs botrun`), reading telemetry JSON, and checking `design/BALANCE.md` targets. |
| [image-generation](guides/image-generation.md) | Any `tool:imagegen` task: concept art, reference sheets, textures, UI art with Nano Banana; the rules (never as proof, recipe files, art bible first). |
| [blender-to-godot](guides/blender-to-godot.md) | Any art task, or wiring an art asset into the game. |
| [level-textures](guides/level-textures.md) | Any level texture task: the trim-sheet set, making it with Nano Banana, applying it to kit pieces (UVs, albedo-detail shader), and the checks before review. |
| [sam3d-props](sam3d-props.md) | Making simple props from one image with Meta SAM 3D: the pipeline, cost, what lifts and fails, and the game-ready step. |
| [art-bible](art-bible.md) | **Every visual task** (art, levels, ui, feel): the look we're building toward. |
| [character-animation-pipeline](character-animation-pipeline.md) | Rigging, skinning, coded animation, tube hair and hair physics for any character (`tools/rig/`), the player-view review checklist, and wiring the rigged GLB into Godot. UniRig/SkinTokens steps: `tool:rigging` (NEFER's PC). |

## Research — answers to specific questions
Notes in `research/`, one per `type:research` task, named `<issue-number>-<topic>.md`. Template: [research/_TEMPLATE.md](research/_TEMPLATE.md).

| Note | Question |
|---|---|
| [10-comic-shader](research/10-comic-shader.md) | Best comic-book shading references and Godot 4.6 Forward+ implementation plan (outlines, 3-band lighting, halftones, art-bible starting values, risks) |
| [brute-ttk-balance](research/brute-ttk-balance.md) | Brute drum 400 to 500 and tank 300 to 390: weakpoint path 3.0 s to 5.0 s, health accounting, Rage per Brute |
| [32-enemy-roster](research/32-enemy-roster.md) | How arena shooters build enemy rosters (pointer to the D-001 research) and which sites refuse automated reading |
| [106-combat-rules](research/106-combat-rules.md) | How fast arena FPS games structure combat rules, resource loops, parry, grapple, blast-jumping, Rage modes, and weapon switching (pointer to D-002 research) |
| [108-level-structure](research/108-level-structure.md) | How compact movement-shooter campaigns structure levels, arena pacing, verticality, sightlines, lock-ins, and navigation (pointer to D-003 research) |
| [286-skill-tree](research/286-skill-tree.md) | How short action shooters structure tool upgrades, single-currency economies, spend timing/respec, FPS STK breakpoints, and anti-power-creep guards (pointer to D-005 research) |

## Skills — procedures you run (in `.claude/skills/`)
| Skill | Use it for |
|---|---|
| `godot-screenshot-rig` | Rendering real screenshots of a Godot scene from scripted camera positions. Proof captures and visual checks. |
| `blender` | Driving Blender (MCP or `blender -b`): modelling, UVs, baking, export. Its UE5 export steps don't apply here; export glTF per blender-to-godot. |
| `game-retopo` | Turning a dense or generated mesh into a clean game mesh: retopology, UVs, bake, LODs, with an automatic topology grader. The default for art. |
| `manual-retopo` | Hand-quality, designed topology for **hero assets only** (`asset:hero`): edge flow on every design line, deformation loops, scripted patch fills. Its examples come from vehicles; the method applies to characters and weapons too. |
| `reference-inspector` | Matching a model, material or render to a reference image by measurement instead of by eye. |

## Keeping this useful
- Every guide says which Godot/Blender version it was verified with and when. If you find it wrong for the current version, fix it in your PR.
- Hit a gotcha that cost you time? Add it to the matching guide (or lane file) **in the same PR**. One line is enough.
- No guide for something that keeps coming up? Add one and a line to this index. Keep guides under ~150 lines.
- A guide that agents follow step by step every time should become a skill; tell the orchestrator in your PR notes.
- `kb/references/team-art-sources.md`: the team artists' Jackal, Brute and base08 kit sources, and the rule that the game builds from them
