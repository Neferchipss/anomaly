# Jackal Claw v4 tube mane in Godot: SpringBoneSimulator3D or a hair.rs port

The mane in `jackal_claw_rigged_v4_runtime.glb`:
- **17 locks.** Each lock is a clump of 3–5 tube strands (58 strands, 8,236 tris, mesh `mane`).
- **One chain per lock:** `hair_NN_0..3`, 4 bones plus a tip.
  - Locks `00`–`11` hang from `head`; `12`–`16` (the nape fan) hang from `neck`.
- **Hair tracks:** they are present but hold still at the rest pose. The exporter samples every bone so the leg IK and pistons bake. The runtime simulation drives the hair.
- **Outline shell:** `mane_hull` is a Blender preview-only outline shell and is not in the GLB. The comic shader's own outline does that job in game.

The preview MP4s (`previews/*_v4.mp4`) use `scripts/hair_chains_sim.py`, a Python port of `crates/sandbox/src/hair.rs`, with these values:
- ROOT_HZ 3.0, TIP_HZ 1.1, ZETA 0.35, MAX_SPEED 5 m/s
- 3 passes, 8 substeps per 30 fps frame
- footfall kick 0.5 m/s on each run contact
- skin-anchored goals
- 9 spheres and 5 capsules (head, neck, chest, upper back, traps, shoulders, backpack tubes, collars, harness)

## The two options

| | (a) `SpringBoneSimulator3D` (Godot 4.4+, C++) | (b) `hair_chains.gd`: GDScript port of hair.rs |
|---|---|---|
| Model | VRM-style spring bones: stiffness toward the initial pose, drag, gravity, sphere/capsule colliders | Exactly the preview's model: a spring-to-goal per point with frequency falling root→tip (3.0 → 1.1 Hz) and damping ratio ζ, length passes, collisions after lengths, velocity without the collision pushes, speed cap, footfall `kick()` |
| Matches the preview | Roughly; it needs re-tuning by eye (see the mapping below) | Same equations and constants, so it is the closest match without hand tuning |
| Footfall bounce | No built-in kick; an `external_force` pulse on contact approximates it | `kick()` on the run contact, as in hair.rs |
| Skin-riding goals | No | Not in the GDScript yet: goals ride the parent bone (head or neck). The preview anchors near-skin points to skin vertices, which mostly matters for the nape fan on a hunched back. |
| Cost per Jackal (estimate, profile it) | ≈ 0.02–0.05 ms (native: 17 settings × 3 joints) | ≈ 0.3–0.6 ms at 2 substeps × 2 passes (68 points × about 14 collider tests per pass ≈ 4k simple vector ops in GDScript). About 1.5–2.5 ms at the preview's 8 × 3. |
| **12 Jackals on screen** | **≈ 0.3–0.6 ms per frame** | **≈ 4–7 ms per frame** (2 × 2). That is too much of a 16.6 ms frame alongside AI and VFX; 1–2 hero Jackals is fine. |
| Maintenance | Engine-supported, inspector-editable | Our code; easy to tune and to match the preview, but it's GDScript |

The costs are estimates from operation counts. Measure both with the Godot profiler on the target hardware before committing.

## Recommendation
**Use (a) `SpringBoneSimulator3D` on every Jackal.** It is native, so the cost for a crowd of 12 is negligible, and it has colliders built in.

**Keep (b) `hair_chains.gd` as an optional hero LOD.** Switch the nearest 1–2 Jackals (within about 6 m, or the one being parried) to `HairChains` and disable their `SpringBoneSimulator3D`. The close-up then gets the exact preview behaviour: the root-to-tip spring falloff, the footfall bounce and the attack whip.

If the hair.rs feel turns out to matter for every Jackal, port `hair_chains.gd` to C# or a GDExtension (C++). That would cost roughly the same as (a).

## (a) SpringBoneSimulator3D settings that approximate the preview
- One setting per lock: `root_bone` = `hair_NN_1` (bone `_0` stays rigid on the head or neck), `end_bone` = `hair_NN_3`, `extend_end_bone` = true (direction +Y, length 0.12).
- `stiffness` 1.4 for locks `00`–`04` and 2.0 for the rest. Use a `stiffness_damping_curve` falling from 1.0 at the root to 0.4 at the tip, to imitate 3.0 → 1.1 Hz.
- `drag` 0.35, roughly ζ 0.35 at these frequencies.
- `gravity` 0. hair.rs adds no gravity because the authored shape already hangs.
- `radius` 0.022 (the clump half-thickness).
- **Colliders.** Use `SpringBoneCollisionSphere3D` and `SpringBoneCollisionCapsule3D` children. Rest centres below are in Blender coordinates; Godot maps (x, y, z) to (x, z, -y).

| type | bone | rest centre or ends | radius |
|---|---|---|---|
| sphere | `head` | (0, 0.12, 1.56) | 0.11 |
| sphere | `neck` | (0, -0.02, 1.40) | 0.085 |
| sphere (chest) | `spine_03` | (0, 0.05, 1.25) | 0.15 |
| sphere (upper back) | `spine_03` | (0, -0.14, 1.30) | 0.12 |
| sphere (backpack tubes) | `spine_03` | (±0.46, -0.30, 1.40) | 0.13 |
| sphere (collars) | `spine_03` | (±0.46, -0.30, 1.20) | 0.07 |
| sphere (harness) | `spine_03` | (0, -0.30, 1.18) | 0.10 |
| capsule | `neck` | along the `neck` bone | 0.07 |
| capsule (traps) | `spine_03` | (0, -0.05, 1.38) to (±0.24, -0.02, 1.27) | 0.06 |
| capsule (shoulders) | `upperarm_L` / `upperarm_R` | along each bone | 0.07 |

- **Footfall:** on each run contact, set `external_force = Vector3(0, -2.5, 0)` for one frame.

## (b) hair_chains.gd setup
```gdscript
var hair := HairChains.new()
$Model/Skeleton3D.add_child(hair)
hair.setup_jackal_mane()        # 17 chains, the same spheres and capsules as the preview
# in the run state, on each foot contact (animation call track, or the locomotion code):
hair.kick()
```
- Defaults: `substeps` 2 and `passes` 2, cheaper than the preview's 8 × 3. That is stable at 60 fps. Raise them for a hero close-up.
- Collision clearance: the preview never pushes a point further than its rest shape already sits, because the nape locks lie on the neck. In the GDScript the nape fan may jitter against the neck and upper-back spheres. If it does, shrink those two radii by 2 cm.
- The script turns bones with shortest-arc rotations, root first, in skeleton space. It expects bone `+Y` along the chain, which is how the GLB imports.
- The method names target Godot 4.4 (`SkeletonModifier3D._process_modification`). Check them against the version you ship.
