> Copied from the local run in `C:\Work\anomaly-swarm\motion-test` (2026-12-11, approved by NEFER). File paths below are that folder's. In the repo: `jackal_claw_rigged_v4.blend` and `jackal_claw_rigged_v4_runtime.glb` sit next to this file, the v4 contact sheets in `sheets/`, the player-view clips and sheets in `player_views/`, and the scripts, cleaned up into a per-character pipeline, in `tools/rig/` (guide: `kb/character-animation-pipeline.md`).

# Jackal Claw: coded keyframe animation test

Everything in this folder is a local experiment. Nothing was committed to git, and the original team sculpt was never modified (all work uses `src_copy.blend`).

## Outputs
- `previews/idle_side.mp4`, `previews/idle_q34.mp4`: 2.5 s loop
- `previews/run_side.mp4`, `previews/run_q34.mp4`: 0.667 s cycle, looped 3 times
- `previews/claw_attack_side.mp4`, `previews/claw_attack_q34.mp4`: 1.33 s, plus a 0.5 s hold on the last frame
- `previews/idle_sheet.png`, `previews/run_sheet.png`, `previews/claw_attack_sheet.png`: 8 labelled frames each
- `jackal_claw_rigged.glb`: mesh, armature and the actions `idle`, `run` and `claw_attack` (sampled at 30 fps, IK baked)
- `jackal_claw_rigged.blend`: the source scene, with the IK controls still live
- `scripts/`: every step as a Blender Python script (prep, prep2, rig_build, skin_import, skin_fix, anim_lib, actions, render, export)

## Mesh
- The mesh comes from the sculpt's mid-poly `Collection`: 48 objects with 2 exact duplicates removed. They were joined into one mesh, about 148k faces (roughly 270k tris).
- It was rotated to face +Y and scaled to 1.75 m, the same as the game GLB. It was then collapse-decimated to **30k tris**, and the silhouette holds up.
- Each face keeps a `part` attribute recording which sculpt object it came from. The skin fixes use it.
- **Colours:** the sculpt has no colours of its own. Each face of the sculpt mesh was coloured by sampling the game's painted `jackal_claw_albedo` texture at the nearest point on `jackal_claw.glb`, after matching the two meshes' bounds. The previews therefore use the in-game palette.

## Rig: UniRig skeleton, cleaned in code
- UniRig skeleton prediction ran with 3 seeds:
  - Seed 12345 gave 27 bones, with stray head bones and toe bones poking through the floor.
  - Seeds 777 and 4242 gave a clean 22-bone humanoid, almost identical to each other: hips, 3 spine bones, neck, head, and clavicle, upper arm, forearm and hand per side, plus thigh, shin, foot and toe per side.
  - **Seed 4242 was kept.**
- Fixed by hand in `rig_build.py`:
  - mapped the joints from UniRig's normalised space back to world space
  - **symmetrised** left and right by averaging mirrored joints, and put the spine on x = 0
  - renamed all bones; `_L` is the character's left (-X), the same convention as the game GLB's `claw_l`
  - connected the chains
  - **rebuilt the feet** from measured boot landmarks: ankle, ball and toe tip. UniRig's toe bones ended 0.1 m under the floor.
  - extended the head bone to the crown
  - shortened the hand bone to end at the gauntlet head
  - **added a `claw_L/R` bone** for the blades, so they can flex and stretch for a smear frame
  - set the bone rolls
- Controls:
  - leg **IK** (2-bone chain) with `foot_ik_L/R` targets and `knee_pole_L/R` pole targets
  - the foot copies the IK target's rotation
  - pole angles were solved numerically, so the rest pose does not move when IK is switched on
  - a `root` bone
  - arms are FK
- Inside-mesh check: a ray-parity test is unreliable on this mesh, because the parts are overlapping closed shells. The skeleton was checked visually instead with an X-ray overlay (`out/rig1.png`): no bone leaves the body.

## Skin: SkinTokens, with rigid-island clean-up
- Three skins were compared on the same cleaned skeleton, each deformed into 3 stress poses: arms raised with elbows at 90°, a deep lunge, and a spine twist with a forearm twist. The metric was the number of edges stretched beyond ×1.5 or squashed below ×0.6.

| skin | arms | legs | twist |
|---|---|---|---|
| UniRig | 2583 | 923 | 2461 |
| SkinTokens (`--use_skeleton`) | 1429 | 461 | 851 |
| SkinTokens + fixes (final) | **295** | **86** | **197** |
| Blender heat weights | failed ("no solution"; the mesh is many separate shells) | | |

- UniRig visibly smeared the mask and tore the loin flap. **SkinTokens won.**
- SkinTokens' `--use_transfer` crashed (it looked up the armature by a name that did not exist), so I ran it without that flag. Its output was mapped back by nearest vertex after matching bounds, and its `bone_N` ids were matched to bones by joint position.
- Weight fixes in `skin_fix.py`:
  - Every **hard-surface island** (armour, gauntlets, backpack, straps, mask, boots) is bound 100 % to its dominant bone. That is 89 of 112 islands.
  - The blades are forced onto `claw_*`, the gauntlet onto `forearm_*`, and the lower gauntlet onto `hand_*`.
  - The organic parts (body sculpt, arm skin, thighs, shins, pelvis, head sculpt) keep the predicted weights, smoothed 3 times. Every vertex is limited to 4 influences, then normalised.

## Animations (30 fps; all poses come from code, keyed as quaternion and location channels)
Every pose is a parameter dict laid over a hunched "ready" stance: hips dropped 7 cm, torso pitched about 30° forward, head pulled up, elbows bent, feet wider and toes out. Arms in the run and the attack are **authored by target**: a small 2-bone solver places the wrist, elbow and claw direction in the torso's heading frame, and the result is keyed as plain FK rotations. Pure world-axis Euler posing produced unreadable arcs once the torso was twisted and pitched, so this solver replaced it.

- **idle** (75 f loop):
  - Six independent layers run on their own beats, so nothing moves in sync: 2 breaths (chest and clavicles), a slow left-right weight shift (hips sway and roll), and claw flexes on each side at different times.
  - Head scan: a 3-frame snap to the left with overshoot and settle, a hold, then a snap to the right into a canine **head tilt**, and back.
  - The chest follows the head 5 frames late (overlap).
  - Feet stay planted on IK. There is a Cycles modifier for the loop.
- **run** (20 f cycle):
  - Body keys at contact (0/10), down (2/12), passing (5/15) and up (8/18).
  - Hips: bob of 10 cm, yaw ±9°, roll ±5°. Spine counter-rotates, and the head is kept level.
  - Arms swing on an arc beside the body, and the **claws trail the arm by 3 frames**, then whip forward (follow-through).
  - Feet: the IK target is keyed **every frame during stance with LINEAR interpolation**. The ball of the planted foot moves backwards at exactly 2.475 m/s, the run speed. The heel rolls up about the ball (the toes stay on the floor), then the leg kicks up behind, tucks under the hips and reaches forward.
  - The ground stripes in the preview scroll at the same speed, so planted feet should look locked to the ground.
- **claw_attack** (40 f, right claw):
  - f0–4: a small counter-move (anticipation of the anticipation).
  - f8: a breakdown on the wind-up arc.
  - f12: full coil: sinks 13 cm, the torso twists back about 50°, the claw is high over the head, the left arm braces, and the front foot steps in 20 cm on IK.
  - f12–16: a moving hold with an extra "cock" at f15. Handles are flattened (ease in and out).
  - **f16→17→18: the strike, linear interpolation.** f17 is a smear frame: the blades are stretched to 1.7× along the bone, with volume kept.
  - f18: a **vector-handle** hard stop on impact, with a slight squash (0.9).
  - f20: overshoot.
  - f18–25: held impact.
  - f31: recovery breakdown.
  - f40: back to the idle pose, with the front foot stepping back.
  - The preview shows a cyan ring on the claw from f4 to f16 to stand in for the game's parry tell. It is a render-only object and is **not** in the GLB.

## Time
About 40 minutes of wall-clock time, from the first inspection to the export. Of that, about 3 minutes was UniRig and SkinTokens inference and about 4 minutes was EEVEE rendering. The rest was scripting and the iteration loops: 3 contact-sheet passes on the attack and 2 on the run.

## Known flaws
- **Mechanical overlap:** the backpack's pistons and the shoulder linkages are rigid parts on the spine and arm bones. On big arm raises they separate from or intersect the gauntlets (visible in the coil). Fixing this needs extra bones (aim or stretch-to constraints) for the pistons.
- On the impact frames, the twisted shoulder and the deep spine pitch crumple the organic shoulder skin a little. The rigid shoulder pads poke into the upper arm.
- The run reads less well from the side, because the heavy gauntlets hide the legs. The q34 view is better.
- The left arm in the coil pose is functional but stiff, and has no secondary motion.
- Foot roll: the ankle is keyed per frame during stance, but in the swing the toe bend is only approximate. There is no proper reverse-foot rig, so contact frames have no heel-strike pivot.
- The decimated mesh has faceting on the body sculpt, and the vertex colours are per-face, so the tiny details of the paint are lost.
- The GLB contains an extra `Icosphere` mesh on re-import into Blender; it looks like the importer's bone-display shape rather than something exported. The actions re-import at their correct durations (2.5 s, 0.667 s, 1.33 s).
- There is no stagger or death animation; they were out of scope.

## v2 held claws
This round follows NEFER's request, including the correction to grip the handle peg. The v1 files are kept unchanged; everything new has `_v2` in its name.

**Outputs**
- Previews:
  - `previews/idle_side_v2.mp4`, `previews/idle_q34_v2.mp4`
  - `previews/run_side_v2.mp4`, `previews/run_q34_v2.mp4`
  - `previews/claw_attack_side_v2.mp4`, `previews/claw_attack_q34_v2.mp4`
- Contact sheets: `previews/idle_sheet_v2.png`, `previews/run_sheet_v2.png`, `previews/claw_attack_sheet_v2.png`
- Before/after: `previews/before_after_v2.png` (stance and the f18 strike, v1 next to v2)
  - The v2 three-quarter camera sits a little further back, because the raised claw left the frame.
- Grip close-ups:
  - `out/grip_closeup.png`: both hands in rest, 4 views each
  - `out/grip_closeup_stance.png`: both hands posed in the stance
- Export: `jackal_claw_rigged_v2.glb` and `jackal_claw_rigged_v2.blend`
- Scripts: `scripts/v2_prep.py`, `rig_build_v2.py`, `skin_fix_v2.py`, `actions_v2.py`, `render_v2.py`, `export_v2.py`, `grip_closeup.py`

**What changed**
- **Grip on the peg.** The handle is the gauntlet's own dark grey peg (sculpt part `PM3D_Cylinder3D1_2`). I measured its axis with a principal-component fit: 0.16 m long, radius about 0.03 m.
  - **Fist:** each open sculpted hand was curled into a fist around a bar of the peg's radius, using a scripted bend about the knuckle line. Splayed digits (thumb and index) get extra curl so they wrap over the grip.
  - **Moving the claw:** the claw set (gauntlet, head, blades and peg) was moved as one rigid piece. The peg sits in the fist with its axis across the palm, and the gauntlet axis is aligned with the hand direction.
  - **Result:** the gauntlet lies along the forearm on the pinky side, like a tonfa or katar. The blades reach past the fist, and the forearm is bare. The move was about 0.2 m, so the silhouette stays close to the sculpt.
  - There are no finger bones; the fist is a static reshape of the mesh. The earlier "grip at the gauntlet's inner end" version was dropped after the correction.
- **One rigid unit.** The claw parts stay in the skinned mesh at 100 % weight on `hand_L/R`. The fist is also 100 % hand, blended over the 3.5 cm before the wrist. `claw_L/R` bones were removed. The smear frame now stretches the `hand` bone (and with it the fist and claw).
- **Arm bones re-fitted.** The forearm now ends at the real skin wrist instead of running inside the gauntlet. The hand bone runs from the wrist through the fist. I re-ran SkinTokens on the new skeleton and re-applied the rigid-island fixes.
- **Pistons (team art kept), per side:**
  - `pack_socket` sits on the backpack collar (bound to `spine_03`).
  - `piston_cyl` (the grey cylinder, cap and the two link blocks) rides on the claw as a child of `hand`. A **Damped Track** aims it at the backpack socket.
  - `piston_rod` (the two thin rods) hangs from the collar. A **Stretch To** (no volume change) points it at the cylinder's mouth.
  - The rods therefore telescope as the claw moves. They are simple boxes, so stretching them reads as extension, not distortion.
  - Fix: the backpack collar caps were moved to `spine_03`. The predicted skin had put them on the upper arm, so they floated with the arms.
- **Arm solver:** `aim_arm` now aims the hand, and the claw follows. With no claw direction given, the wrist stays straight so the gauntlet lies along the forearm. An explicit claw direction is only blended in at 55 %, so the wrist never breaks hard against the rigid gauntlet.
- **Re-keyed** idle, run and claw_attack, keeping v1's timing:
  - same holds, the linear 2-frame strike, the vector-handle impact stop and the overshoot
  - same run contact, down, passing and up poses with IK foot planting
  - idle claw flex is now a small wrist flex and twist, so the whole claw tilts
- **Wind-up left arm fixed.** v1's left arm was a stiff brace. It now has secondary motion:
  - a small pull-back at f4
  - it rises to a guard at f8–16 with the claw aimed at the target, set in the world heading so it no longer crosses the body
  - it pushes forward slightly at the cock (f15)
  - it yanks back as a counterweight on the strike (f17–18), overshoots (f20), settles (f25) and recovers
- **Run:** in the back-swing the claw now trails roughly level, so the longer held claw never touches the ground.

**Remaining flaws (v2)**
- Fingers:
  - The fist is a single procedural bend, so up close the fingertips are slightly spiky and the thumb wrap is approximate (see the side views in `grip_closeup.png`).
  - There are no finger bones, so the grip cannot tighten or loosen.
- In the rest pose the claws now reach the ground. That does not matter for animation, but the GLB's bind pose shows it.
- Pistons:
  - On big reaches the rods stretch to about 3–4 times their sculpted length (the arm raised over the head in the coil, or the strike).
  - The cylinder unit can clip the hip and side when the claw is held low and tight to the body.
  - The dependency between the rods and the cylinder sits inside one armature. Blender resolves it correctly, but Godot receives it baked into the GLB.
- With the arm raised in the coil, the gauntlet top end, now near the fist, can clip the forearm for a frame or two when the wrist blend is at its limit.
- Everything listed under the v1 known flaws still applies (decimated mesh, approximate foot roll, no stagger or death animation).

**Time:** about 45 extra minutes. That includes a discarded first pass that gripped the gauntlet's inner end, before the correction to use the peg.

## v3 mane
The v3 mane sits on the v2 held-claw rig. The v2 files are untouched.

**Outputs**
- Previews:
  - `previews/idle_side_v3.mp4`, `previews/idle_q34_v3.mp4`
  - `previews/run_side_v3.mp4`, `previews/run_q34_v3.mp4` (looped 3 times)
  - `previews/claw_attack_side_v3.mp4`, `previews/claw_attack_q34_v3.mp4`
- Contact sheets: `previews/idle_sheet_v3.png`, `previews/run_sheet_v3.png`, `previews/claw_attack_sheet_v3.png`
- Close-up still of the mane in 4 views: `previews/mane_closeup_v3.png`
- Concept comparison: `previews/concept_vs_model_v3.png`
- Shape history:
  - `out/mane_v3_final_4view.png`: the shape NEFER approved
  - `out/mane_restyle_compare.png`: the pre-restyle and first restyle passes, one above the other
- Export:
  - `jackal_claw_rigged_v3.glb`: preview variant, with the hair physics baked into all 3 actions
  - `jackal_claw_rigged_v3_runtime.glb`: game variant, with the hair keys stripped so the hair bones hold their rest pose
  - `jackal_claw_rigged_v3.blend`
- `godot_spring_bones.md`: the `SpringBoneSimulator3D` setup for Godot.
- Scripts: `scripts/mane_build.py`, `actions_v3.py`, `hair_sim.py`, `hair_measure.py`, `render_v3.py`, `mane_toon.py`, `export_v3.py`

**Mane**
- **17 flat flame locks, 5,746 tris** (338 each; the budget was 8k). Every lock is in one skinned mesh, `mane`.
- **Shape:** each lock's centreline is a Blender Bezier curve (auto handles). Around it I built a flat ribbon tube in code instead of using bevel-to-mesh:
  - elliptical rings about 2.6× wider than thick
  - a petal width profile (narrow root, full body, one soft point)
  - a 20° twist and an S-curve: it rises, sweeps back, then flicks up slightly
  - Bevel-to-mesh produced hooked caps and forked tips, so I dropped it.
- **Layout:** big / medium / small rhythm, as the restyle asked:
  - 2 hero crown locks, 0.55 m and 0.50 m long, sweeping far back
  - 3 medium and 3 small locks
  - 4 face-framing ruff locks behind the ears, curving back and out
  - 5 nape locks fanned over the upper back, stopping above the harness at z 1.22
- **Colour:** burnt orange, kept clear of the amber weakpoint mask, which stays the brightest warm element on the head.
  - The vertex colours hold base `#c8581e` with one smooth gradient to `#5a1e0e` at the roots.
  - The preview's cel bands are a material ramp, not vertex paint: shadow `#8a2f12` and a thin highlight `#e07a32`, driven by N·L on smooth normals.
  - Each lock gets its own ink outline from the inverted hull, so the locks also separate by line.
- **Getting there took several passes of orchestrator feedback:** horns, then a bush, then a mohawk, then flat ribbons, then the restyle, then fixes to the back view and the bands. Everything is logged in this conversation's out/ images.

**Bones**
- Each lock has a chain `hair_NN_0..3` (68 bones in total). Bone `_0` is rigid; the weights blend smoothly between neighbouring bones along the lock.
- Locks `00`–`11` hang from `head` and the nape fan `12`–`16` from `neck`, so the nape follows the torso.

**Physics preview** (`hair_sim.py`, a custom verlet solver)
- **Solver:** each chain has 5 particles. The 2 root particles are pinned to the parent bone's rest-follow position. The 3 free particles get:
  - gravity at 2.5 m/s², deliberately low so the stylised locks hold their shape
  - a spring toward the rest-follow pose: 0.032 / 0.022 / 0.016 per substep, softer toward the tip
  - damping of 0.055 per substep
  - 8 substeps per frame
  - length constraints between particles
  - **per-bone swing limits of 35° / 50° / 65°** from root to tip
  - **10 collision spheres:** head, neck, chest, both shoulders, both backpack tubes, both collars and the harness. A sphere never pushes a joint further out than its rest pose already sits, so the nape locks lying on the body don't jitter.
- **Wind:**
  - The run adds a 2.475 m/s headwind (it is an in-place run).
  - The idle gets a slow gentle breeze.
- **Looping and baking:**
  - Idle and run are each simulated for 3 cycles (the run gets 4), and the last cycle is baked, so the loops close.
  - The attack gets a 45-frame settle on frame 0 first, then plays through.
  - The bake keys every frame on the hair bones, with linear interpolation and a Cycles modifier on the loops.
- **Measured hero-lock bend** (total over the chain, from `hair_measure.py`):
  - **Run:** about 3° to 15° per step. The bob gives a visible lag and overshoot, and the headwind holds the locks back.
  - **Attack:** the locks lag back about 10° in the wind-up. The strike whips them to about 75–80° at f20, the overshoot settles through f24–f32, and they are calm by f36.
  - **Idle:** gentle; the head snaps at f18 and f37 send 12–22° of sway through the locks.
- **Swing-limit fix:** the first bake had no swing limits. On the two-frame strike the root bones folded by up to 113° and the crown went through the head. The limits fixed it: no bone in run or idle now exceeds 60°. In the attack, 12 tip or mid bones briefly reach 61–79° between f17 and f22. That is the whip; the roots stay within their limit.

**Godot**
- Use `jackal_claw_rigged_v3_runtime.glb` with one `SpringBoneSimulator3D` setting per lock (`hair_NN_1` → `hair_NN_3`, so the root stays rigid). Suggested values:
  - stiffness 1.4 for hero and medium locks, 2.0 for the rest
  - drag 0.35, gravity 0.25 downward, radius 0.03
  - the same 10 collision spheres as the preview
- The full setup, a GDScript snippet and the motion targets to match are in `godot_spring_bones.md`.
- The runtime GLB's hair tracks hold constant at rest. The exporter has to sample every bone, or the IK and piston constraints wouldn't bake.

**Known flaws (v3)**
- From directly behind and above, the two hero locks still fan into a V above the crown. Fixing that would mean changing the front and side views, which are approved.
- The baked hair is approximate:
  - Collisions are spheres only, so locks can touch the backpack tubes' sides during the strike.
  - The swing limit is a clamp, not a constraint-solver joint limit, so the attack whip has a slightly abrupt peak.
- `SpringBoneSimulator3D` (4.4) has no per-joint angle limit. Getting the attack whip without folding may need a small clamp modifier in Godot (see the doc).
- The cel-band preview material is Blender-only. In game, the project's comic shader does the banding, so the band placement will differ a little.
- The mane mesh has no UVs; the albedo is vertex colour only.
- The run hair motion is modest, about 12° per step, because the stiffness is tuned for the attack. A separate run stiffness in Godot (for example 1.0) would give more bounce.

**Time:** about 1 h 15 min for v3. Most of it went on the 7 shape and shading rounds driven by review feedback; the physics, bake and export took about 20 minutes.


## v4 tube mane (approved v4b shape + hair.rs chain physics)

**Shape.** The approved v3 mane is rebuilt with Unbled's method (`scripts/mane_v4b_build.py`):
- **Guides:** taken from the v3 centrelines, then draped. The drift is clamped to 2 cm or less.
- **Locks:** 17 clumps with 3–5 tube strands each, 58 strands in all.
  - The tips are combed together into a rounded cap.
  - Lumps are ±4% and fade out over the last third.
- **Tri counts:**
  - `mane`: 8,236 tris.
  - `mane_hull`: 3,128 tris. This is the outline shell, used only in the Blender previews. It is never exported.
- **Bones:** one 4-bone chain per lock, `hair_NN_0..3`.
  - Locks 00–11 hang from `head`.
  - Locks 12–16 (the nape fan) hang from `neck`.

**Physics.** `scripts/hair_chains_sim.py` ports the chain model of `crates/sandbox/src/hair.rs` to Python for the preview bake. Each chain has 5 points: one per joint plus the tip.

Per substep (8 per 30 fps frame):
1. **Spring:** each point springs to its authored-shape goal.
   - `acc = w²(goal − x) − 2ζw·v`
   - `w` runs from 3.0 Hz at the root to 1.1 Hz at the tip; ζ is 0.35.
2. **Constraints:** 3 passes of three steps each.
   - Lengths, root to tip.
   - A swing cap per segment against its goal direction: 18/40/58/72°. This is a safety rail, as in v3.
   - Collisions: the anchor skin plane, 5 capsules (neck, both traps, both upper arms) and 9 spheres (head, neck, chest, upper back, backpack tubes ×2, collars ×2, harness).
3. **Velocity:** `(x − prev − pushes)/h`. Any component still heading into the collider is removed, and the speed is capped at 5 m/s.

Other details:
- **Run:** the figure's travel is subtracted each frame (`x -= moved`, 2.475 m/s), and each contact (f0, f10) kicks the points down by 0.5·(0.3 + 0.7·k/4) m/s.
- **Skin-riding goals:** 27 of the 68 points lie within 10 cm of the skin. Each is anchored to a 3-vertex frame on the evaluated body mesh (the head is excluded). Its goal blends from the parent-carried place toward the skin-carried place along the lock: fully for the nape, up to 45% for head locks.
- **Collision clearance:** a point is never pushed further out than its rest shape already sits.
- **Bake:**
  - idle: 3 loops simulated, the last one kept.
  - run: 4 cycles, the last one kept.
  - claw_attack: a 45-frame settle, then the clip.
  - Keys are linear with CYCLES on the loops, so the loops are seamless.
- **Penetration check:** the worst point sits 1.4 cm inside its clearance. The clearance is the collider radius plus the 2.2 cm clump half-thickness, so no point enters a collider.

**How it reads.**
- idle: a slow sway, with lag after the head moves.
- run: the mane streams back and dips on each footfall.
- claw_attack: the mane lags through the wind-up, whips forward over the head on the strike (f8–16), overshoots, and settles by f36–40.

**Outputs.**
- Clips: `previews/{idle,run,claw_attack}_{side,q34}_v4.mp4`. The run clip plays the cycle 3×; the attack holds its last frame for 0.5 s.
- Sheets: `previews/*_sheet_v4.png`.
- `jackal_claw_rigged_v4.glb`: hair baked.
- `jackal_claw_rigged_v4_runtime.glb`: the hair tracks hold the rest pose (the exporter samples every bone).
- `jackal_claw_rigged_v4.blend` and `jackal_anim_v4b.blend`.
- `godot_hair_chains.md` and `hair_chains.gd`.
- Tuning values: `tmp/hair_chains_tuning.json`.

**Known flaws.**
- On the run the hero locks bend up to about 120° in total, because the 1.1 Hz tips trail a 2.5 m/s figure by roughly 25 cm. If that looks too windswept, raise TIP_HZ to about 1.5.
- The nape tips hit the swing cap on the strike, which can show as a brief stiff moment.
- The GDScript port has no skin-riding goals yet.
- The run in the preview is in place. In game, `x -= moved` comes from the real velocity.

## Reactions (#954): hit_react, stagger, death, death_weakpoint

| Action | Frames (30 fps) | What happens |
|---|---|---|
| `hit_react` | 9 (0.3 s) | head and chest snap back and aside, claws flare; feet never move; starts and ends on idle f0 |
| `stagger` | 45 (1.5 s) | the parry: claws thrown wide, a step back, a dazed sway with the mask showing, back to idle f0 |
| `death` | 48 (1.6 s) | knees give out, pitches forward onto its face |
| `death_weakpoint` | 42 (1.4 s) | the head snaps back (the mask pop is a game effect on f1-3), drops onto its seat, topples onto its back |

- The deaths are grounded per frame: `ground()` shifts `root` so the lowest vertex of the posed body sits on the floor.
  The other actions key `root` at rest, so a death's drop never leaks into them.
- Arm targets flip 180 deg when the chest leans back past upright (`chest_R` reads the chest's up vector). Poses with
  `level=True` author the arms in the world frame instead.
- The preview hair sim has no floor collider, so in the deaths some locks pass into the ground. The game simulates the
  hair live and needs a floor collider if that shows.
