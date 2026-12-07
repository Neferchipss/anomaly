# Comic-book shader plan for Godot 4.6 Forward+

Task: #10 · Lane: feel · Time box: 1 hour · Date: 2026-12-07 · Versions: Godot 4.6 (Forward+, desktop target)

## Recommendation

Build Anomaly's Forgive Me Father 2–inspired comic rendering in Godot 4.6 Forward+ as a **hybrid two-layer pipeline**: (1) a **shared per-material spatial shader** (`game/shaders/comic/spatial_comic_surface.gdshader`) that implements 3-band stepped lighting (`light()`), hard specular highlights, zone-tinted shadows via a global uniform, and **shadow-band-only 45° SDF screen-space halftone dots**, paired with (2) **one Forward+ `CompositorEffect` compute post-process** at `EFFECT_CALLBACK_TYPE_POST_OPAQUE` (`game/shaders/comic/compositor_comic_outline.gd` + `.glsl`) that computes **screen-space Depth + Normal Sobel outlines** (2.5 px outer / 1.25 px inner creases at 1080p, Roystan grazing-angle bias, and distance attenuation into horizon fog), plus **selective Godot 4.5+ `stencil_mode` / inverted-hull overlays** (`material_overlay`) *only* on gameplay-critical tells (such as `#36f0ff` parryable attack rims). Doing lighting and halftone per-material while centralising world outlines in a single `POST_OPAQUE` compositor pass is the only architecture that separates dark painted albedo from real shadow bands, keeps outline thickness constant with distance across complex scrap arenas within our **≤ 1.0 ms** Quadro T2000 post-process budget, and prevents outlines from corrupting transparent VFX or Godot 4.6's pre-tonemap glow on reserved emissives.

---

## Options considered

### 1. Outline method (world + characters + gameplay tells)

| Option | How it works | Cost / risk (est. @ 1080p) | Verdict |
|---|---|---|---|
| **A. Inverted hull only** (`cull_front` `next_pass` or Godot 4.5+ `BaseMaterial3D.STENCIL_MODE_OUTLINE` / custom `stencil_mode`) | Draws every mesh twice, extruding vertices outward along normals (distance-scaled in vertex shader, Guilty Gear Xrd style). Stencil mode masks interior fragments so only the outer rim draws. | **High geometry cost:** ~1.8–2× vertex processing & draw calls across dense scrap arenas (easily >1.5–2.5 ms on Quadro T2000 in cluttered zones). **Visual gaps:** misses internal planar creases unless baked into textures; splits open on hard-edged/flat-shaded meshes unless smoothed-normal channels are authored on every asset. | **Rejected for world** — too heavy on draw calls and art-pipeline overhead for scrap environments, and misses interior architectural creases. |
| **B. Screen-space Depth + Normal edges only** (`CompositorEffect` compute pass vs. fullscreen camera quad) | One full-screen pass reads Forward+ resolved depth and `normal_roughness` buffers (`needs_normal_roughness = true`), runs a 3×3 Sobel (high) or 4-tap Roberts Cross (low) kernel, applies Roystan view-angle (`1 - N·V`) depth-threshold bias, and composites `#141012` ink at `EFFECT_CALLBACK_TYPE_POST_OPAQUE`. | **Constant scene-independent cost:** ~0.10–0.20 ms on RTX 3060 Laptop; ~0.30–0.55 ms (Sobel) or ~0.18–0.30 ms (Roberts Cross) on Quadro T2000 *(estimated from shader bandwidth; verify in Milestone 1 spike)*. **Risks:** grazing-angle floor banding if `N·V` bias is missing; distant ink soup if inner creases aren't distance-faded; `CompositorEffect` is Forward+-only (skipped on Compatibility web preview). | **Chosen as primary world & character outline** (`CompositorEffect` compute pass, *not* fullscreen `MeshInstance3D` quad, because `CompositorEffect` runs cleanly at `POST_OPAQUE` before transparent VFX/glow and supports resolved MSAA buffers). |
| **C. Hybrid: Screen-space `CompositorEffect` (all opaque geometry) + selective Godot 4.5+ `stencil_mode` hull (gameplay tells only)** | Option B draws all `#141012` ink silhouettes & creases across the scene. A tiny `material_overlay` using Godot 4.5+ `stencil_mode` (`write, compare_always, 1;` on the subject + `read, compare_not_equal, 1;` on the extruded rim) is attached *only* to active parryable attacks/projectiles (`#36f0ff`) or boss/enemy highlight states (~1–15 meshes max). | **Screen-space cost + <0.08 ms** for selective overlays. Keeps world draw calls at 1× while giving artist-exact coloured rims that read even when an enemy overlaps busy scrap geometry. Note: never overwrite `Material.next_pass` if using `BaseMaterial3D.STENCIL_MODE_OUTLINE` (Godot manages `next_pass` internally); use `GeometryInstance3D.material_overlay` or custom `stencil_mode` shaders. | **Chosen (recommended architecture)** — gets Borderlands/Sable screen-space consistency everywhere plus surgical Guilty Gear / MadWorld gameplay-tell readability. |

> **Why `CompositorEffect` over a camera-attached fullscreen `MeshInstance3D` quad in Godot 4.6 Forward+:**
> 1. **Pipeline timing:** A spatial fullscreen quad draws in the transparent pass *after* particles and transparent decals, either outlining/obscuring muzzle flashes and smoke or being occluded incorrectly. `CompositorEffect` at `EFFECT_CALLBACK_TYPE_POST_OPAQUE` executes *after* opaque geometry and *before* sky, transparent VFX, and Godot 4.6's pre-tonemap glow.
> 2. **MSAA & `normal_roughness`:** Fullscreen spatial quads struggle with multisampled depth/normal edges under MSAA. `CompositorEffect` exposes `needs_normal_roughness = true` and `access_resolved_depth` / `access_resolved_color`, reading clean single-sampled textures.
> 3. **Cost & cleanliness:** One compute dispatch attached to `WorldEnvironment.compositor` with zero camera-child geometry hacks or frustum-culling surprises.

---

### 2. Banded lighting (`light()` spatial shader vs. post-process posterization)

| Option | How it works | Cost / risk | Verdict |
|---|---|---|---|
| **A. Custom `light()` function in shared spatial shader** (`spatial_comic_surface.gdshader`) | Overrides Godot's PBR lighting per material: computes `ndotl = dot(NORMAL, LIGHT)`, combines with `ATTENUATION` (shadows + distance/spot falloff), steps into **3 bands (lit / mid / shadow)** via narrow `smoothstep`, computes hard specular (`>= 0.85`), and tints shadows toward `global uniform vec3 comic_shadow_tint`. | **Cost:** cheaper than Godot's default Burley + Schlick-GGX PBR `light()` math (fewer ALU ops). **Risk:** `light()` loops once *per affecting light* — adding `shadow_tint` inside every loop iteration causes multi-light shadow-washout unless handled with `ambient_light_disabled` + single shadow floor (see Architecture below). | **Chosen** — preserves hand-painted albedo contrast, respects cast shadows (`ATTENUATION`), supports multi-light arenas cleanly, and keeps emissive weakpoints untouched. |
| **B. Screen-space post-process luminance posterization** | Renders standard PBR lighting, then quantizes final RGB luminance into 3 buckets in a post-process shader. | **Cost:** ~0.10 ms. **Severe visual flaw:** cannot distinguish dark painted albedo in direct sunlight (e.g., maroon wreck or `#312b2d` charcoal scrap) from bright sand in shadow — produces muddy, broken band boundaries across albedo transitions and ruins reserved colour fidelity. | **Rejected** — fails art-bible requirement that hand-painted albedo and banded lighting work cleanly together without fighting. |

---

### 3. Halftone in shadow bands

| Option | How it works | Cost / risk | Verdict |
|---|---|---|---|
| **A. Procedural 45° SDF screen-space halftone inside the spatial shader** | Uses `FRAGCOORD.xy` rotated 45° (`mat2(0.7071, -0.7071, 0.7071, 0.7071)`), scaled by `VIEWPORT_SIZE.y / 1080.0` for a constant 5 px cell at 1080p. Computes circular SDF distance, anti-aliases with `fwidth()`, and applies dots **only where `shadow_band_mask > 0`** (denser as `N·L * ATTENUATION` drops deeper into shadow). Fades dots smoothly from **20 m → 35 m** (linear view depth) to prevent moiré shimmer. | **Cost:** ~12–18 ALU ops per shadowed pixel, zero extra texture fetches (~0.05–0.10 ms). **Risk:** slight "screen-door" swim during fast camera rotation (mitigated by limiting dots strictly to shadow bands at subtle contrast, 20–35 m fade, and disabling TAA). | **Chosen** — exact shadow-only masking (sunlit dark surfaces stay clean), zero UV seam breaks on modular scrap kits, resolution-independent crisp dots. |
| **B. Post-process screen-space halftone on scene luminance** | Runs halftone dots in the post-process shader wherever pixel luminance falls below a threshold. | **Risk:** falsely stamps halftone dots onto sunlit dark-painted textures (charcoal scrap, dark maroon wreck, dark enemy boots), muddying silhouettes. | **Rejected** — breaks albedo/shadow separation. |
| **C. World-space / triplanar SDF halftone (Hi-Fi RUSH style)** | Projects 3D/triplanar halftone grid locked to world or object coordinates. | **Cost:** higher ALU (3× projections or derivative scaling per distance mip) and visible stretching/seams across chaotic angular scrap geometry; requires per-asset tuning to keep screen dot size uniform. | **Rejected for Milestone 1** — overkill for fast FPS movement; revisit only if playtests flag screen-space dot swim as distracting. |

---

## Architecture: per-material vs. post-process vs. environment

```text
┌────────────────────────────────────────────────────────────────────────────┐
│ 1. GLOBAL SHADER UNIFORMS (defined in project.godot by lane:core)          │
│    comic_shadow_tint : vec3   (updated per zone from art-bible swatches)   │
│    comic_ink_color   : vec3   (#141012 default)                            │
│    comic_halftone_on : bool   (quality setting toggle for Quadro T2000)    │
└────────────────────────────────────────────────────────────────────────────┘
                                      │
          ┌───────────────────────────┴───────────────────────────┐
          ▼                                                       ▼
┌──────────────────────────────────────┐   ┌──────────────────────────────────────────┐
│ 2. PER-MATERIAL SPATIAL SHADER       │   │ 3. ONE POST-PROCESS (WorldEnvironment)   │
│ game/shaders/comic/                  │   │ game/shaders/comic/                      │
│   spatial_comic_surface.gdshader     │   │   compositor_comic_outline.gd + .glsl    │
│                                      │   │                                          │
│ • render_mode ambient_light_disabled │   │ Stage: EFFECT_CALLBACK_TYPE_POST_OPAQUE  │
│ • Albedo (hand-painted trim/map)     │   │ Flags: needs_normal_roughness = true     │
│ • light():                           │   │        access_resolved_depth = true      │
│   - 3 bands (0.65 / 0.30, AA 0.02)   │   │        access_resolved_color = true      │
│   - Inside LIGHT_IS_DIRECTIONAL:     │   │                                          │
│     mix() shadow tint floor → lit    │   │ • Guard Reverse-Z sky (raw_depth == 0.0) │
│     band using (LIGHT_COLOR / PI)    │   │   so horizon normals never NaN/false-hit │
│     (no fragment() EMISSION bleed,   │   │ • Decode view normals to signed [-1, 1]  │
│     no multi-light shadow stacking)  │   │   (normalize(raw_nr.xyz * 2.0 - 1.0);    │
│   - Local lights add banded energy   │   │   normal_roughness_compatibility() re-   │
│     only (+=), punching through dots │   │   encodes normals into [0, 1] for .w)    │
│   - hard spec (threshold 0.85)       │   │ • Depth Sobel (outer 2.5 px @ 1080p)     │
│   - shadow-band-only 45° SDF         │   │   with Roystan (1 - N·V) grazing bias    │
│     halftone (5 px @ 1080p,          │   │ • Normal Sobel (inner 1.25 px @ 1080p),  │
│     fade 20–35 m, fwidth AA)         │   │   faded 15 m → 35 m (20 m silhouette!)   │
│ • Reserved emissive mask channel     │   │ • Blend ink toward fog color 40–160 m    │
│   bypasses halftone & shadow floor   │   │ • Composite #141012 ink over opaque buf  │
│                                      │   │                                          │
│ Selective gameplay overlay:          │   │ Stage: EFFECT_CALLBACK_TYPE_POST_        │
│ • GeometryInstance3D.material_overlay│   │   TRANSPARENT (tiny optional pass):      │
│   with Godot 4.5+ stencil_mode       │   │ • Subtle paper grain (<= 2.5% amp)       │
│   ONLY for parryable cyan (#36f0ff)  │   │                                          │
│                                      │   │ WorldEnvironment:                        │
│                                      │   │ • Flat depth fog: 40 m → 180 m (sky col) │
│                                      │   │ • Glow threshold >= 1.2 (reserved only!) │
│                                      │   │ • AA: SMAA 1x (4.5+) or MSAA 2x; NO TAA  │
└──────────────────────────────────────┘   └──────────────────────────────────────────┘
```

### Key shader details to get right in Godot 4.6 Forward+

1. **Multi-light shadow-tint correctness (`light()` gotcha):**
   In Godot 4, `light()` executes once per light touching the fragment, `LIGHT_COLOR` is pre-multiplied by `PI`, and Forward+ automatically multiplies accumulated `DIFFUSE_LIGHT` by `ALBEDO` after the `light()` loop (so accumulate normalized `LIGHT_COLOR / PI` without re-multiplying `ALBEDO`).
   - **Never** add `shadow_tint` unconditionally inside `light()` (a room with 1 sun + 3 point lights would stack `4× shadow_tint` and turn shadows milky), and **never** put the shadow floor into `fragment()` `EMISSION` (that bleeds shadow tint onto sunlit faces and pushes bright surfaces past `1.0` into pre-tonemap glow).
   - Instead, use `render_mode ambient_light_disabled;` and inside `if (LIGHT_IS_DIRECTIONAL)` **blend (`mix`)** between the zone shadow floor (`comic_shadow_tint * shadow_floor`) and the stepped lit band (`(LIGHT_COLOR / PI) * band_val`), so lit pixels get zero shadow-tint bleed and shadowed pixels get the zone tint exactly once. Local `OmniLight3D`/`SpotLight3D` lights (`!LIGHT_IS_DIRECTIONAL`) only add positive banded illumination (`DIFFUSE_LIGHT += (LIGHT_COLOR / PI) * local_band * ATTENUATION`), naturally punching clean lit pockets through shadowed areas. For interior zones without a sun (e.g., Zone 5 Inside the Factory), keep a dim key `DirectionalLight3D` (shadows off if enclosed, or very low energy) or expose a per-zone `use_local_shadow_floor` fallback.
   - Apply the **45° SDF halftone** against the directional shadow term (or attenuate it as local light lifts a fragment out of shadow) so muzzle flashes and spotlights cleanly punch holes through shadow halftone!
2. **Reverse-Z sky guard & `normal_roughness` decoding in `CompositorEffect` GLSL:**
   - Godot 4.6 Forward+ uses a **Reverse-Z** depth buffer (`1.0` at near plane, `0.0` at far plane / sky). At `POST_OPAQUE`, sky pixels have `raw_depth == 0.0` and zeroed normals in `normal_roughness`. Always guard `raw_depth == 0.0` (treating sky as far clip and skipping normal-crease comparisons across sky pixels) so horizon silhouettes don't produce `NaN` from `normalize(vec3(0.0))` or false normal edges.
   - Forward+ stores packed view-space normals and roughness in `render_scene_buffers.get_texture("forward_clustered", "normal_roughness")`. Note that Godot's `normal_roughness_compatibility(vec4)` helper unpacks roughness into `.w` and returns normals re-encoded in `[0, 1]` (requiring `corrected_nr.xyz * 2.0 - 1.0` to get signed `[-1, 1]` view normals). Because our outline pass only needs signed view-space normals (not roughness), decode directly via `normalize(raw_nr.xyz * 2.0 - 1.0)` on non-sky pixels (`raw_depth > 0.0`), or use `normal_roughness_compatibility(raw_nr).xyz * 2.0 - 1.0` if roughness is ever sampled too.
3. **Grazing-angle depth threshold bias (Roystan method):**
   Linearize depth from `render_scene_buffers.get_texture("render_buffers", "depth")` (or `get_depth_layer(view)`) using the camera inverse projection matrix (`INV_PROJECTION_MATRIX`, which natively handles Reverse-Z). Compute `ndotv = 1.0 - max(dot(view_normal, view_dir), 0.0)`, ramp it above a grazing threshold (~0.5), and scale the depth-edge threshold up (e.g. `1.0 + 7.0 * grazing`) so shallow-angle wasteland floors never turn black while true silhouettes stay razor sharp.
4. **Two-tier line weight & 20 m silhouette protection:**
   - **Outer silhouette (depth edge):** sample radius scaled by `round(2.5 * VIEWPORT_SIZE.y / 1080.0)` (~2.5 px @ 1080p); attenuates smoothly into fog from `40 m → 160 m`.
   - **Inner creases (normal edge):** sample radius scaled by `max(1.0, round(1.25 * VIEWPORT_SIZE.y / 1080.0))` (~1.25 px @ 1080p); **fades out from `15 m → 35 m`** so an enemy at 20 m retains a crisp outer silhouette without collapsing into internal black line noise.
5. **Godot 4.6 pre-tonemap glow & tonemapper colour preservation:**
   In Godot 4.6, **glow runs before tonemapping** (`kb/guides/godot-rules.md`). Set `glow_hdr_threshold >= 1.2` and `glow_intensity` low so regular lit comic surfaces (`<= 1.0`) have **zero soft bloom**, while reserved emissive materials (`#ffb21f` weakpoints, `#36f0ff` parry rims, `#9dff4a` grapples) emit at `energy 1.5–2.2` to trigger tight, unmistakable pops. Compare `TONEMAP_LINEAR` vs. `TONEMAP_AGX` (low desaturation) in the Milestone 1 spike — default `AgX`/`ACES` can wash out saturated sunset oranges (`#d96743`) and magenta armour (`#c23a6e`).
6. **Anti-aliasing: SMAA 1x (Godot 4.5+) or MSAA 2x — never TAA:**
   TAA smears 45° halftone dots and causes ghosting halos behind crisp ink silhouettes during FMF2/DOOM-speed camera whips. Prefer **SMAA 1x** (built into Godot 4.5+, cheap, zero temporal ghosting) or **MSAA 2x** with `CompositorEffect` resolved buffers.
7. **Low-quality fallback for FURY's Quadro T2000 (≤ 1.0 ms rule in `swarm/lanes/feel.md`):**
   - `High` (default on RTX 3060+): 3×3 Sobel depth+normal `CompositorEffect`, 45° SDF halftone, 2% paper grain, SMAA 1x.
   - `Low` (fallback for Quadro T2000 if > 1.0 ms): 4-tap Roberts Cross depth+normal `CompositorEffect` (~55% fewer texture fetches), halftone toggled via `comic_halftone_on` (or wider 6 px cell), paper grain disabled.
8. **Web preview (Compatibility renderer):**
   `CompositorEffect` is Forward+-only and does not execute in Compatibility. The shared `spatial_comic_surface.gdshader` (`light()` 3-band shading, shadow tinting, halftone, hard spec) runs cleanly in Compatibility without changes, keeping the web preview stylized and readable without compromising the desktop Forward+ pipeline.

---

## Starting values to put in `kb/art-bible.md` → Rendering rules

*(Proposed refinements to the current *starting* values in `kb/art-bible.md` lines 11–20; orchestrator logs as `pending-ok` for NEFER once verified by Milestone 1 captures.)*

| Element | Rule | Starting value (confirmed / refined) |
|---|---|---|
| **Outlines** | Screen-space Depth + Normal `CompositorEffect` at `POST_OPAQUE`, resolution-scaled (`height / 1080`), with grazing-angle `N·V` bias; selective `stencil_mode` overlay only for coloured gameplay tells | Outer silhouette **2.5 px**, inner creases **1.25 px** at 1080p; ink `#141012` (never `#000000`); inner creases fade **15 m → 35 m**; outer ink blends into fog **40 m → 160 m**; depth thresh ~`0.15` (linear-scaled, grazing boost `×7`), normal thresh ~`0.45` |
| **Light** | Shared spatial `light()` shader with 3 hard bands (**lit / mid / shadow**), `ambient_light_disabled` + single shadow floor so multi-light arenas don't wash out | **3 bands**; edges at `N·L * ATTENUATION` = **0.65** (lit/mid) and **0.30** (mid/shadow); AA edge feather **0.02** (`smoothstep`); band brightness **1.0 / 0.68 / 0.35** |
| **Shadow texture** | 45° SDF halftone dots in the spatial shader, masked **strictly to shadow bands** (never sunlit dark albedo), denser in deeper shadow, `fwidth` AA | **5 px** dot cell at 1080p (resolution-scaled), **45°** grid; dot radius `0.0 → 0.36` of cell across shadow depth; fades smoothly **20 m → 35 m** to eliminate moiré |
| **Highlights** | Hard-edged specular shapes in `light()`; no soft bloom on regular surfaces | Specular threshold **0.85** (`smoothstep` feather **0.02**); `glow_hdr_threshold >= 1.2` so only reserved emissives (`energy 1.5–2.2`) glow |
| **Colour** | Saturated mids, shadows tinted toward the active zone's shadow swatch via `global uniform vec3 comic_shadow_tint` (never neutral grey) | Zone swatches from `kb/art-bible.md` (`#505358`, `#312b2d`, `#363a23`, `#2f393b` / `#281819`); verify `TONEMAP_LINEAR` vs. low-desat `TONEMAP_AGX` in spike |
| **Fog / distance** | Flat depth fog (`FOG_MODE_DEPTH`) toward sky/haze colour; keeps 20 m combat silhouettes and the wreck landmark crisp | Starts **40 m**, full at **180 m**; matches sky haze `#6f7376` / horizon `#d96743` |
| **Post & AA** | Slight paper grain; no motion blur, no chromatic aberration, **no TAA** (smears halftones/ink) | Paper grain **≤ 2.5%** amplitude; AA = **SMAA 1x** (Godot 4.5+) or MSAA 2x |

---

## Risks and mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| **Grazing-angle depth false positives** on flat arena floors/ramps | Large black streaks across floors when looking down corridors | Mandatory Roystan `(1 - N·V)` depth-threshold scaling; verify at eye height (1.7 m) looking down a 30 m floor in Milestone 1 spike. |
| **Distant ink soup / 20 m silhouette collapse** | Cluttered scrap geometry merges into black blobs, hiding enemies | Fade inner normal creases (`15 m → 35 m`), blend outer outlines into fog (`40 m → 160 m`), enforce ≥ 2 cm / 5 cm asset bevels (`kb/art-bible.md`), and verify 20 m enemy silhouette shot in `swarm/shots.json`. |
| **Halftone moiré or "screen-door" swim** during fast FPS turns | Visual fatigue or shimmering shadows | `fwidth()` SDF anti-aliasing, distance fade `20 m → 35 m`, shadow-band-only masking, disable TAA, and keep halftone intensity subtle (darken shadow by ~20–25%, not pure black). |
| **Multi-light shadow tint stacking / lit-face bleed** in `light()` | Arena point lights turn shadows milky, or a `fragment()` `EMISSION` shadow floor bleeds into sunlit surfaces and triggers pre-tonemap glow | `render_mode ambient_light_disabled` + `mix()` zone shadow tint inside `if (LIGHT_IS_DIRECTIONAL)` with `(LIGHT_COLOR / PI)`; local lights add positive banded diffuse only; test with 1 DirectionalLight3D + 4 OmniLight3D in spike. |
| **Godot 4.6 pre-tonemap glow & AgX hue shift** | Saturated sunset/armour colours wash out or regular surfaces bloom | Clamp `glow_hdr_threshold >= 1.2`; side-by-side capture of `Linear` vs. `AgX` on zone swatches and Jackal Claw colours in Milestone 1 spike. |
| **Quadro T2000 frame budget (> 1.0 ms post-process)** | Drops below 60 fps on FURY's machine | Profile `CompositorEffect` GPU time on Quadro T2000; ship `low` preset switching 9-tap Sobel → 4-tap Roberts Cross and disabling paper grain / optional halftone. |
| **Forward+ Reverse-Z sky & `normal_roughness` quirks** | NaN/garbage normal outlines along horizon sky, or broken normal creases under MSAA | Guard `raw_depth == 0.0` (Reverse-Z sky), set `needs_normal_roughness = true` + `access_resolved_depth` + `access_resolved_color`, decode view normals to signed `[-1, 1]` (`normalize(raw_nr.xyz * 2.0 - 1.0)` or `normal_roughness_compatibility(raw_nr).xyz * 2.0 - 1.0`), and test under both SMAA 1x and MSAA 2x. |
| **Hard-edge seams on selective `stencil_mode` parry hulls** | Gaps in `#36f0ff` parry outline on angular weapons/enemies | Require smoothed normals (or averaged smooth-normal bake in vertex color/UV2) on enemy/projectile meshes that use the selective stencil hull overlay. |

---

## Evidence

- **From published GDC talks, developer breakdowns, and Godot 4.6 official docs (not yet benchmarked in a live scene):** No `game/project.godot` exists in this repo yet, so GPU timings (Quadro T2000 / RTX 3060 Laptop) and exact threshold constants (`0.15` depth, `0.45` normal, `Linear` vs. `AgX`) are **from docs & reference analysis, not yet verified by live captures**.
- Every value in the table above is calibrated against `kb/references/comic-shading.md` and `kb/art-bible.md` and must be locked with before/after GPU captures and frame timings in the Milestone 1 comic shader spike task.

## Sources

- [Forgive Me Father 2 — Steam & Byte Barrel DevLogs](https://store.steampowered.com/news/app/2272250): primary comic-FPS rendering inspiration (thick ink silhouettes, stark lit/shadow contrast, 8-angle sprite readability).
- [GDC 2024: *3D Toon Rendering in 'Hi-Fi RUSH'* (YouTube)](https://www.youtube.com/watch?v=gdBACyIOCtc) · [GDC Vault](https://www.gdcvault.com/play/1034720/3D-Toon-Rendering-in-Hi): 3-band cel shading, zone-coloured shadow tinting, procedural SDF halftone dots & 45° shadow hatching at 60 fps.
- [80.lv: Borderlands-style weapon & inking breakdown](https://80.lv/articles/making-a-compact-gun-in-the-borderlands-style/) · [Borderlands 3 Steam](https://store.steampowered.com/app/397540/Borderlands_3/): pairing screen-space Depth+Normal Sobel outlines with hand-inked surface textures in a fast FPS.
- [GDC 2022: *The Art of 'Sable'* (GDC Vault)](https://www.gdcvault.com/play/1027721/The-Art-of-Sable-Imperfection) · [Game Developer postmortem](https://www.gamedeveloper.com/marketing/how-shedworks-refined-the-art-of-sable-in-pursuit-of-readability): *ligne claire* depth+normal outlines, flat sky-matched desert fog, and distant landmark readability.
- [PlatinumGames: MadWorld official page & dev blog](https://www.platinumgames.com/official-blog/tag/madworld): binary high-contrast comic shading and isolated reserved gameplay accent colour.
- [GDC 2015: *GuiltyGearXrd's Art Style* (YouTube)](https://www.youtube.com/watch?v=yhGjCzxJV3E): inverted-hull outline math, distance scaling, and smoothed-normal requirements.
- [Roystan: Outline Shader Tutorial](https://roystan.net/articles/outline-shader.html) · [Alexander Ameye: Rendering Outlines](https://alexanderameye.github.io/outlineshader.html): Depth+Normal edge detection and view-normal (`1 - N·V`) grazing-angle depth-threshold bias.
- [Godot Docs (stable): The Compositor](https://docs.godotengine.org/en/stable/tutorials/rendering/compositor.html) · [Compositor Class](https://docs.godotengine.org/en/stable/classes/class_compositor.html): Forward+ `CompositorEffect`, `EFFECT_CALLBACK_TYPE_POST_OPAQUE`, `needs_normal_roughness`, `normal_roughness_compatibility()`, and MSAA resolved buffers.
- [Godot Docs (stable): Spatial Shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html) · [BaseMaterial3D](https://docs.godotengine.org/en/stable/classes/class_basematerial3d.html): `light()` function (`ATTENUATION`, `LIGHT_IS_DIRECTIONAL`, `ambient_light_disabled`) and Godot 4.5+ `stencil_mode` / `STENCIL_MODE_OUTLINE` (`material_overlay` vs. `next_pass`).

## Consequences

- **Guides & lane files updated in this PR:**
  - Added `kb/references/comic-shading.md` and indexed it in `kb/references/INDEX.md`.
  - Indexed this note in `kb/INDEX.md`.
  - Recorded Godot 4.6 Forward+ comic-shader gotchas (`CompositorEffect` `POST_OPAQUE`, Reverse-Z sky guard `raw_depth == 0.0`, signed `[-1, 1]` normal decoding vs. `normal_roughness_compatibility`, `LIGHT_IS_DIRECTIONAL` shadow `mix()` & `LIGHT_COLOR / PI`, no TAA with halftones, `material_overlay` over `next_pass` for `STENCIL_MODE_OUTLINE`) in `swarm/lanes/feel.md`.
- **Art bible update (for orchestrator → `pending-ok`):** Once Milestone 1 spike captures confirm the refined starting values above (inner-crease fade 15–35 m, halftone fade 20–35 m, `glow_hdr_threshold >= 1.2`, SMAA 1x / no TAA), propose updating `kb/art-bible.md` → Rendering rules.
- **Follow-up tasks the orchestrator should create:**
  1. **`lane:core`:** Register global shader parameters in `game/project.godot` (`comic_shadow_tint: Color`, `comic_ink_color: Color`, `comic_halftone_on: bool`) once the Godot project is bootstrapped.
  2. **`lane:feel` (Milestone 1 spike):** Build `game/shaders/comic/spatial_comic_surface.gdshader` + `compositor_comic_outline.gd`/`.glsl` on a test arena with a 5 m & 20 m enemy silhouette stand-in, a 30 m grazing-angle floor, multi-light setup, and zone swatches; capture proof shots, compare `Linear` vs. `AgX`, and time GPU cost on RTX 3060 Laptop and Quadro T2000 (verifying `low` fallback ≤ 1.0 ms).
  3. **`lane:feel`:** Add selective `stencil_mode` `material_overlay` shader for `#36f0ff` parryable attack outlines once combat/enemy prototypes exist.
