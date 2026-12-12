# Character animation pipeline: rig, skin, coded animation, tube hair, physics

Verified: Blender 5.1.1, Godot 4.6.2, UniRig and SkinTokens as installed on NEFER's PC, 2026-12-11.
Approved by NEFER on 2026-12-11 on the Jackal Claw. Worked example: `tools/rig/characters/jackal_claw.json` + `jackal_claw_*.py`, results in `art-src/enemies/jackal_claw/rig/` (read its `CODED-ANIM-REPORT.md`: every choice and every failure of the v1–v4 runs).

## Who can run what
| Steps | Needs | Runs on |
|---|---|---|
| `skeleton` (UniRig), `skin` (SkinTokens) | CUDA GPU, the two tools with their `.venv` | **NEFER's PC only**: tasks carry `tool:rigging` |
| all other steps | Blender 5.1, Python 3 with Pillow, ffmpeg | any worker with Blender |

A rigging task is split so that only the two GPU steps wait for NEFER's PC: everything after `skin` runs from the saved `.blend` files anywhere. Machine paths come from `RIG_BLENDER`, `RIG_UNIRIG`, `RIG_SKINTOKENS`, `RIG_FFMPEG` or a file named by `RIG_MACHINE` (`tools/rig/machine.example.json`; default `~/rig-machine.json`, which NEFER's PC has); never put them in a character config.

## Steps and commands
New character: copy `jackal_claw.json`, rename, fill in the parts, skeleton names and actions; write `<name>_actions.py` (and a prep hook / hair layout if needed). Then:
```
python tools/rig/rig.py tools/rig/characters/<name>.json all            # or one step: ... <name>.json <step> [args]
python tools/rig/rig.py tools/rig/characters/<name>.json all --from bones   # resume
```
Each step saves `<work>/<name>_<stage>.blend` (work dir `.swarm/rig/<name>`, git-ignored), so any step re-runs from the one before.

| # | Step | Script | What it does | Look at, after it |
|---|---|---|---|---|
| 1 | decimate | `steps/decimate.py` | joins the sculpt collection (duplicates dropped) into one mesh with a per-face `part` attribute (`parts.json`), faces +Y, scales to height, collapse-decimates, colours from the game GLB's painted texture; exports the UniRig input; runs the prep hook (held-weapon grip) | silhouette vs the sculpt, colours, tri count |
| 2 | skeleton | `steps/unirig_skeleton.py` (+ `skeleton_score.py`) | UniRig with every seed in `skeleton.seeds`; each scored (bone count vs expected, bones outside the body, under the floor, asymmetry); best kept | the `SCORE` lines, and the best seed's bones over the mesh |
| 3 | bones | `steps/bone_cleanup.py` | rename, symmetrise L/R (`_L` = character's left = -X), spine on x = 0, connect chains, feet rebuilt from the sole, head to the crown, forearm/hand from the grip landmarks, extra bones (pistons) | `rig_xray_front.png`, `rig_xray_side.png`: no bone outside the body, toes on the floor |
| 4 | skin | `steps/skin.py` | SkinTokens `--use_skeleton` on our skeleton (`--use_transfer` crashes: off) | the log ends without a traceback |
| 4b | skin_apply | `steps/skin_apply.py` | weights to our mesh by nearest vertex; hard-surface islands 100 % to one bone; fist rigid on the hand; organic parts smoothed; max 4 bones | stress poses: arms over the head, deep lunge, spine twist |
| 5 | controls | `steps/controls.py` | leg IK (`foot_ik_*`, `knee_pole_*`, pole angle solved so the rest pose doesn't move), character constraints (pistons) | rest pose unchanged; knees bend forward |
| 6 | hair (optional) | `steps/hair.py` + layout file | tube clumps on draped guides, per-clump outline hull (preview only), one 4-bone chain per lock | 4 views of the hair; tips gathered |
| 7 | actions | `steps/actions.py` + `<name>_actions.py` | every action keyed from code (below) | the review views (below) |
| 8 | hair_bake | `steps/hair_bake.py` | hair.rs chain physics baked into each action (preview only) | `PENETRATION worst` ≥ about -0.02 m; hair in the clips |
| 9 | render + sheets | `steps/render.py`, `steps/sheets.py` | comic-look EEVEE frames, MP4 clips, one contact sheet per action (row per view) | **the review checklist below** |
| 10 | export | `steps/export.py` | `<name>_rigged_*.glb` baked (hair keys) and `_runtime` (no hair keys), every bone sampled so IK and constraints bake; preview-only objects left out | the `VERIFY` lines: actions and durations, 0 hair fcurves in runtime |

## Failure modes the Jackal run hit (check for them)
| Symptom | Cause | Fix (where) |
|---|---|---|
| Character 30 % too small, one part under the floor | the sculpt file's other collections drive a part's transform (the Jackal's `Cube_0081` drops 1.7 m) | `decimate.py` excludes every other collection before reading the mesh |
| Bones outside the mesh, stray head bones | one UniRig seed (12345) predicted 27 bones | best-of-N seeds (step 2; the score uses an axis-ray enclosure test, because ray parity and face normals both call every bone "outside" on overlapping shells), then look at the X-ray renders (step 3) |
| Toe bones under the floor (about 10 cm) | UniRig's feet | feet rebuilt from the sole landmarks: ankle, ball, toe tip (`skeleton.feet`) |
| "Bone Heat Weighting: failed to find solution" | Blender automatic weights can't solve a mesh made of separate part shells | never use them: SkinTokens + `skin_apply.py` |
| Armour, gauntlets, mask bending like rubber | predicted weights blend a hard part across two bones | rigid islands: each hard-surface island 100 % on one bone (`skin.rigid_to_*`, else its dominant bone) |
| Pistons stretch 3–4x on big reaches | a stretch-to rod spans claw to backpack | accepted for boxes (reads as telescoping); keep arms under the head in key poses, or add a second rod segment |
| Black shell over the hair, or a black lump | the inverted outline hull rendered with back faces (no culling), or a body-thick (9 mm) solidify shell on 1–2 cm strands | ink material `use_backface_culling`; one hull per clump, 2.5 mm rim on strands (`render.py`). Never export hulls: the game's comic shader draws outlines |
| Splayed, "electrocuted" hair tips | tube strands of one lock end apart | gather the strands into one rounded tip from `hair.tip_gather_from` (0.70) |
| Hair folding through the head on a fast strike | no swing limit on a 2-frame strike | per-segment swing cap (`hair_physics.swing_cap_deg`), collision spheres/capsules |
| Arm arcs unreadable with a twisted, pitched torso | world-axis Euler posing | author arms by target with `anim_lib.aim_arm` (2-bone solver, keyed as FK) |
| Wrist breaks against a rigid held weapon | full wrist aim | blend the weapon direction in at 55 % (`aim_arm(k=0.55)`) |

## House rules (NEFER)
- **Held weapons grip their handle.** Find the handle (the Jackal: the gauntlet's peg, by principal-axis fit), curl the hand into a fist around it, move the weapon rigidly so the handle crosses the palm; fist + weapon 100 % on the hand bone. Not "the weapon floats near the hand".
- **Comic cel look** in every preview: 3 hard bands, ink outline, warm ground (art bible). The previews are judged like the game.
- **Hair is tube clumps on bone chains with physics**, never cards or a rigid helmet: 3–5 strands per lock, one chain per lock, simulated (preview bake; live in game).
- **Reserved colours**: amber `#ffb21f` only on the weakpoint, cyan `#36f0ff` only for the parry tell. Hair, armour, glow and effects stay off both (the Jackal mane is burnt orange `#c8581e`, kept below the amber mask in brightness).
- Team art ships: rig the artists' sculpt, change it as needed (grip, pistons), never replace it.

## The animation set every enemy needs
| Action | Rules |
|---|---|
| `idle` | loop; independent layers on their own beats (breath, weight shift, head scan, weapon flex); feet planted on IK |
| `move` (`run`, `walk`, `fly`) | loop; planted feet move at exactly the travel speed (linear keys during stance); record `travel_mps` in the config: Godot scales playback to the real speed |
| `attack_*` | one per attack in `design/DESIGN.md`, **wind-up = the design's tell time** (the Claw: ~0.5 s cyan per swipe, 2 swipes; Pouncer: ~0.7 s crouch). Anticipation, hold, a 1–2 frame linear strike, a vector-handle hard stop, overshoot, recovery. Mark the tell frames (`render.tells`) |
| `hit_react` | short (≤ 0.3 s), additive-friendly: from the idle pose, back to it |
| `stagger` | holds for the design's stagger time (parry 1.5 s, Burst 1.5 s), weakpoint stays visible |
| `death` | ends on the ground, no pop; a weakpoint death variant if the design has one (Claw: mask pops) |
The Jackal example has only `idle`, `run`, `claw_attack` (one swipe): the rest are follow-up tasks.

## Review from the views the player sees most (required)
`render.py <action> player_views` renders from the player's eye (1.7 m, `Tune.player_eye_height_m`) with the game's vertical FOV (68°, `Tune.player_fov_deg`), the enemy facing the camera: **melee** 2.75 m, **mid** 9 m, **far** 19 m, **flank** 6 m at 30°, **above** 8 m away and 4 m up (ledge or mid-grapple). `sheets.py` makes the clips and a sheet (one row per view). Side, three-quarter and back (`secondary`) are only extra checks.
Check every action, fix, re-render:
- [ ] **Tells**: the wind-up and the cyan tell read from the front at melee and mid range, not hidden behind the body, arms or hair.
- [ ] **Attack arc**: it reads as coming AT the player (toward the camera), not across or away.
- [ ] **Clipping and deformation from the front**: weapon through the body, hair through the head, shoulder pinching, rigid parts bending.
- [ ] **Silhouette at far**: the enemy type and the attack read at 19 m.
- [ ] **Weakpoint visible** during attacks, unless the design says it's covered.
- [ ] **Foot sliding** against the ground stripes (they scroll at the travel speed; best judged from flank and side).
- [ ] **Hair or cloth popping**: no snaps, no loop seams, no frame where it jumps.

## Godot integration
- The art task delivers `<name>_rigged_runtime.glb` to `game/art/enemies/<name>/`; wiring it in is a separate `lane:enemies` task.
- The runtime GLB goes **behind the enemy's existing visual script hooks** (e.g. `JackalClawVisual`: `update_pose(delta, speed_ratio)`, `set_swipe_tell`, `set_swipe_strike`, `set_staggered`, `trigger_hit_flash`, `play_death`, the tell anchors and mesh getters). The visual script keeps its API and drives an `AnimationTree` instead of procedural pivots: a state machine idle / move (blend by `speed_ratio`, `time_scale` = speed ÷ `travel_mps`) / attack (seek to the tell and strike sections from `progress`) / stagger / death, a one-shot or additive hit react.
- **Never touch AI, hitboxes, weakpoint colliders or attack timing**: the game's timing drives the animation, not the reverse. Tell anchors become `BoneAttachment3D`s on the weapon bone; weakpoint hurtboxes may follow a bone through a `BoneAttachment3D` only if the enemy task says so.
- Materials: swap the GLB's vertex-colour materials for the comic shader by material name, as the current visual scripts do.
- Hair: one `SpringBoneSimulator3D` setting per lock (`hair_NN_1` → `hair_NN_3`, `_0` stays rigid), colliders as spheres/capsules on the same bones as `hair_physics`, values in `tools/rig/godot/README.md`. `tools/rig/godot/hair_chains.gd` (the hair.rs port) only for 1–2 hero close-ups: it costs ~0.3–0.6 ms per character in GDScript.

## Perf budget per character
| | Fodder | Hero / boss |
|---|---|---|
| Triangles (body + hair, runtime GLB) | 8k–15k (lane art budget); hair ≤ 4k of it | 20k–35k |
| Deform bones | ≤ 60 + hair chains (≤ 20 locks × 4) | ≤ 120 |
| Skin | ≤ 4 influences per vertex | same |
| Meshes / draw calls | body + hair, one material each (+ the comic outline pass) | ≤ 4 |
| Animation | 30 fps sampled, every action < 3 s except loops | |
| Hair physics | `SpringBoneSimulator3D` only (≈0.02–0.05 ms each); GDScript chains on ≤ 2 at once | |
| 12 on screen | ≤ 1 ms total for skinning + hair on the target GPU (profile it) | |
The Jackal preview mesh is 30k tris + an 8.2k mane: **over the fodder budget**. Its game build needs `mesh.target_tris` ≈ 11000 and fewer strands (3 per lock) before wiring.
