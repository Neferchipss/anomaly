# Archviz in Blender (3.0 → 5.3)

> File map for cross-references in this doc: **01** = `python-api-versions.md`, **02** = `game-pipeline-ue5.md`, **03** = `lookdev-rendering.md`, **04** = `archviz.md` (Part A) + `addon-tooldev.md` (Part B), **05** = `modeling.md`; helper scripts (`mlib.py`, `compat.py`) live in `~/.claude/skills/blender/scripts/`. Research-time scratch paths (`scratch_py/...`) are historical; the tested scripts there are kept in `~/blender-skill-research/scratch_py/`.

**Contents:** A0. Version facts that matter for archviz · A1. Getting models in · A2. Units & scale · A3. Modular building tools (status Nov 2026) · A4. Materials at real-world scale · A5. Interior lighting · A6. Cutting Cycles interior noise and render time (RTX 3060 6 GB) · A7. Camera · A8. Asset libraries · A9. Glass, curtains, and other translucency · A10. Organizing huge scenes · A11. Exporting archviz to UE5 and Twinmotion · A12. Archviz gotchas & known issues


## PART A — ARCHVIZ

### A0. Version facts that matter for archviz

| Ver | Archviz-relevant change | Src |
|---|---|---|
| 3.0 | Asset Browser introduced; Cycles X (no branched path, no tiles to tune) | [K] |
| 3.2 | Proxies removed, library overrides only | [V] overrides manual |
| 3.5 | Cycles Light Tree (many-lights sampling); bgl deprecated | [K] |
| 4.0 | AgX default view transform; Principled v2; light linking (Cycles) | [K]/03 |
| 4.1 | `layout.panel()`; asset_libraries.new/remove API; auto-smooth → modifier | [V] 4.1 py notes |
| 4.2 LTS | Extensions platform; Archimesh, Magic UV etc. moved from bundled to extensions | [V] |
| 4.3 | Light/shadow linking in EEVEE | 03 |
| 4.5 LTS | **Last version with built-in COLLADA** | [V] devtalk |
| 5.0 | COLLADA removed. **Sky Texture "Multiple Scattering" mode** (old Nishita = "Single Scattering", marked legacy). Render passes renamed (DiffCol→Diffuse Color, Z→Depth…), which breaks old comp setups. "Use Nodes" removed for materials/world. Light linking overridable in lib overrides. Unbiased volumes default. Point Density node removed. | [V] 5.0 rendering/cycles notes |
| 5.1 | Cycles GPU 5–10% faster; Bonsai 0.9 needs 5.1+ (Py 3.13) | [V] |
| 5.2 LTS (2026-07-14) | **Principled "Thin Wall"** (window glass, paper, leaves). **Cycles Texture Cache (.tx)**. Simplify → Texture Resolution %. Online/remote asset libraries; Essentials gets online assets; "Asset Libraries" prefs page. World "Cast Shadows" options. Light/shadow linking "copy to selected". OptiX needs driver ≥ 575. | [V] 5.2 cycles/rendering/assets notes |
| 5.3 (2026-11-10) | **Asset-library extensions** + remote library access tokens + per-version asset files (`asset@b5_3.blend`). **Project system** (`.blender_project`, `{project_root}` path templates, project asset libraries, per-project OCIO config incl. ACES 1.3/2.0). Viewport **DLSS denoiser** (NVIDIA, driver ≥ 620). Principled **dispersion**; anisotropic rough glass. **Vulkan default on Windows/Linux**. Linked packed IDs: only directly linked ones saved. | [V] 5.3 assets/core/cycles notes; Vulkan [C] linuxjournal |

### A1. Getting models in

#### SketchUp 2023 → Blender (user has SU 2023; see also the `sketchup` skill for the SU side)
Routes, best first:
1. **Native .skp importer add-on.** Keeps components as instances, tags as collections, scenes as cameras, and UVs.
   - `martijnberger/sketchup_importer`: free, uses the SketchUp SDK, Windows/macOS only. The last release is **0.24, "Blender 4.4"**, and the README says "Blender 4.x, Python 3.11". **Not confirmed for 5.x** (5.1 uses Python 3.13, so the compiled `.pyd` probably won't load) [V github releases]. Its known bug: groups with multiple transformations can import wrong, so explode and regroup them in SU.
   - **skppy** (dante.dex, Aug 2026): pure-Python reader/writer, imports SKP ≤ 2026 and exports 2026/2017, runs on any OS. It is beta, about 75% AI-written by the author's own account, and slow on big files [C] https://blenderartists.org/t/skppy-and-sketchup-skp-import-export/1649961
   - Paid options claiming 5.x support: SimLab SKP Importer (claims 5.1), SKP Editor (claims SU 2013–2026, Blender 3.2–5.2), Easy Warehouse [C vendor claims].
   - Version trap: a newer .skp than the importer's SDK fails to load. **Save As an older SU version** [C] https://forums.sketchup.com/t/sketchup-pro-2024-files-created-in-2025-doesnt-import-to-blender/310104
2. **FBX from SU Pro 2023** (File > Export > 3D Model). Set units to meters or mm in the SU FBX options, enable "Export texture maps", and tick "Swap YZ" off/on as needed (Blender's FBX importer handles axis conversion). Components arrive as separate meshes; whether they come in as instanced data is [?].
3. **glTF/GLB**: SketchUp has native GLB export only in newer versions. The SU help page documents it, and SU 2025 added PBR materials in USD/GLB [V help.sketchup.com, SU 2025 notes]. **SU 2023 has no native glTF**, so it needs a third-party exporter extension [C]. glTF is always meters and Y-up, and Blender's importer converts it cleanly, so units are the most predictable of the three.
4. **DAE/COLLADA**: Blender **5.0+ has no built-in COLLADA** [V]. Options are the community "COLLADA I/O" extension (pycollada; the 1.0.1 "B5Collada" release supports 5.0; on 5.2 alpha the zip must be repacked into a folder; imported objects come in unnamed and the geometry needs cleanup) [C] https://forum.blender.org/t/collada-i-o-extension/42779, a paid "Dae Importer for 5.0+" [C], or **open the file in Blender 4.5 LTS, import, and save a .blend**. DAE from SU is known to drop faces with holes or duplicate faces [C].
- After any SU import: **Merge by Distance** (SU exports split vertices per face), **recalculate normals** (SU back faces show as the blue/grey side), delete edge-only geometry, **apply scale**, and fix materials. SU textures are sRGB JPG with no PBR maps, so rebuild materials and keep only the colour/UV mapping. SU's per-face materials and "default material" on groups → on the Blender side, assign by material slot [K].

#### CAD / BIM
- **Bonsai** (ex-BlenderBIM), IFC authoring and import. Install from Get Extensions. **0.9.0 (2026-09-29) requires Blender ≥ 5.1**, and `0.9.0-post1-py311` is the build for 4.2–5.0 [V] https://extensions.blender.org/add-ons/bonsai/versions/. The user's 5.1 is fine with the main build. The known failure is "No module named ifcopenshell" when the build doesn't match the Blender Python version, so install the build that matches [C osarch].
- For pure visualization of IFC: import with Bonsai, then convert IFC objects to plain meshes before heavy shading. Bonsai's IFC-native objects carry extra data and handlers that slow down large scenes [K].
- DWG/DXF: Blender's DXF importer is a legacy add-on with spotty 4.2+/5.x status [?]. Better: export from CAD as IFC/FBX/OBJ, or trace a plan image or SVG (Import SVG → curves → extrude for walls) [K].
- SketchUp → **Twinmotion** directly: Twinmotion imports `.skp` natively plus Datasmith from the SU plugin [V Epic TM docs].

### A2. Units & scale
- Scene > Units: **Metric, Unit Scale 1.0**, Length = Millimeters or Centimeters for *display only*. **Never change Unit Scale for archviz** if anything goes to UE, physics, or add-ons. Many tools assume 1 BU = 1 m [K; 01 §7.9].
- UE uses cm. The FBX exporter's default "FBX Units Scale" handling converts 1 m → 100 UU, and glTF is meters, which UE converts. Verify with a 1 m reference cube before batch export (02 covers FBX scale flags).
- **Apply scale (Ctrl+A)** on every imported or modelled architectural part. Non-uniform object scale breaks box mapping, bevel widths, Solidify thickness, array spacing, and texel density [C osarch].
- Reference dimensions [K]: door 0.9 × 2.1 m; ceiling 2.6–3.0 m; counter 0.9 m; table 0.75 m; chair seat 0.45 m; window sill 0.9 m; wall 0.1–0.3 m. If a render "looks like a dollhouse", scale and camera height are the first suspects.

### A3. Modular building tools (status Nov 2026)
| Tool | Type | Status | Notes |
|---|---|---|---|
| **Archimesh** | Python mesh generators (rooms from points, doors, windows, kitchen cabinets, shelves, stairs, roofs) | Extension **1.2.5 (May 2024)**, "4.2 LTS and newer", offered "as-is, limited support" [V] | Dated geometry, but fine for blockouts |
| **Archipack** | Parametric walls/doors/windows/roofs/stairs with automatic boolean openings | Free "lite/community" version (self-install) + paid PRO (Gumroad); separate install paths for ≤4.2 and 4.3+ [V setup page]. 5.x support not stated [?] | Most "SketchUp-like" parametric walls in Blender |
| **BagaPie 11** | GN-based: walls, floors, windows, stairs, pipes, scatter, arrays, boolean helpers, Node Wrangler-like tools | Free, on the Extensions platform, 4.2+ [C cgchannel/80.lv] | Separate paid asset packs |
| **HiFi Architecture Builder** | Building generator | Extension, dev says 5.x compatible [C] | — |
| **Home Builder 5** | Cabinetry/furniture-oriented | Extension [C] | — |
| **Bonsai** | Full BIM walls/slabs/openings with IFC semantics | 0.9.0 (5.1+) [V] | Heavy, but produces real architecture |
| Paid GN tools | Procedural Openings (5.2+), Fenestra (windows), ArchBuilder (4.0–5.2) | [C vendor] | — |
- **Roll-your-own GN approach** (Claude can build it): a wall from a curve (Curve to Mesh with a rectangle profile, or Extrude Mesh on edges) with thickness and height inputs; openings as instanced "cutter" objects via **Mesh Boolean** (Difference) driven by points sampled on the curve; frames instanced at the same points; "Realize Instances" only before export. Booleans in GN are expensive, so for many openings use Exact solver only on final output, or the newer **Manifold** solver if it's available in your build (4.5+) [K/?].
- Plan → walls quickly: an image reference on the floor → draw a polyline of vertices at wall centrelines → Extrude Edges up → **Solidify** (offset 0, thickness 0.2) with **Even Thickness** [K].

### A4. Materials at real-world scale
**Box / triplanar mapping in shader (no UVs).** This is a render-only trick and does *not* export to UE.
```python
# Real-world box mapping: 1 texture tile = `tile_m` meters. Apply object scale first.
def box_mapped_image(mat, img, tile_m=1.0, blend=0.2):
    nt = mat.node_tree; N = nt.nodes; L = nt.links
    tc = N.new("ShaderNodeTexCoord")
    mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1/tile_m,)*3
    tex = N.new("ShaderNodeTexImage"); tex.image = img
    tex.projection = 'BOX'; tex.projection_blend = blend   # 0 = hard seams, 0.1–0.3 typical
    L.new(tc.outputs["Object"], mp.inputs["Vector"])        # Object coords are meters in object space
    L.new(mp.outputs["Vector"], tex.inputs["Vector"])
    return tex
```
- Use **Object** coordinates, not Generated (normalized to the bounding box, so the scale changes per object) or UV. Object coords stay stuck to the object when it moves or is instanced. **World/Position** coords give continuous texture across modular walls, but the texture "swims" when objects move [K + C maya triplanar doc].
- Box projection seams show on curved or 45° surfaces. Raise the blend, or rotate the Mapping node per object (break repetition with a random offset from Object Info > Random) [K].
- For a **shared texture origin** across many objects: Texture Coordinate node > **Object** field = an Empty. All objects then map in that empty's space, which works for continuous floor and wall tiling [K].
- Non-uniform scale distorts box mapping, so apply scale [C] https://community.osarch.org/discussion/comment/27287/
- **For UE / Twinmotion you need real UVs**:
  - UV > **Cube Projection** with *Scale to Bounds* off. Then scale the UVs so 1 UV unit = tile size. Check by measuring: put a 1 m checker and verify [K; exact cube_size→UV relation [?]].
  - **Magic UV > World Scale UV** (extension since 4.2) to measure and apply texel density [V manual 4.1].
  - Or a GN "world UV": Store Named Attribute (Face Corner, 2D Vector, name `UVMap`) computed from position projected along the dominant normal axis; then the modifier output becomes a real UV map on export [K].
  - In UE, the alternative is the `WorldAlignedTexture` material function (no UVs needed, costs more instructions) [K].
- Texel density norms for archviz real-time [K]: walls and floors 512–1024 px/m, hero furniture 1024–2048 px/m. Cycles stills don't care, but VRAM does (see A7).
- Real-world material scale references [K]: brick 215 × 65 mm + 10 mm joint; floor planks 1.2–2.2 m × 0.12–0.24 m; ceramic tile 0.3–0.6 m; concrete formwork panels 1.2 × 2.4 m.
- Bevel everything visible (0.5–3 mm). Use **Bevel modifier** (Limit Method Angle, 2–3 segments, harden normals) or the Cycles **Bevel shader node** for render-only rounding. The node costs render time and doesn't export [K].

### A5. Interior lighting
**Daylight interior, recommended stack** [K + V manual]:
1. World: **Sky Texture** (5.0+: "Multiple Scattering" is more accurate. Old files keep Single Scattering, which is legacy) [V 5.0 notes], or an HDRI for real sky detail. Sun via the Sky texture's sun disc, or a separate **Sun lamp** for crisp, controllable shadows. If you use both, disable the sky's sun disc so you don't double-count.
2. Physically ratioed intensities, then control brightness only with **Exposure** (Render > Color Management > Exposure, or Film). Manual guidance: clear-sky sun ≈ **1000 W/m²**, overcast ≈ 200, "compensate with Exposure" [V] https://docs.blender.org/manual/en/latest/render/lights/light_object.html. In practice many artists use sun 3–10 with exposure 0 (the non-physical approach). Pick one convention per project and stay consistent [K]. With a physically scaled sky, interior shots typically need large positive exposure (like a camera), while exterior shots need negative [K/?].
3. **Light portals**: an Area light with **Portal** enabled in each window opening, slightly larger than the opening and on the interior side. Slower per sample but converges faster. Useless outdoors. **Contributes little if most interior light comes from a Sun lamp** (the portal only guides environment/sky light) [V manual + C bug #44528]. Interplay with Light Tree: not documented, so A/B test per scene [?].
4. Practical lights: real values from the manual. **800 lm LED ≈ 2.1 W point; 1000 lm bulb ≈ 2.9 W; 2500 lm tube ≈ 4.5 W area rect** (radiant W, not electrical) [V manual]. Use temperature ~2700–3000 K (Light > Temperature in 4.x/5.x, or a Blackbody node). Lights have an **Exposure** slider (2^x multiplier) and **Normalize** (on = power independent of size) [V manual].
5. **IES**: a point or spot light with Use Nodes → **IES Texture** node (file or internal text) → Emission **Strength**. The IES gives a relative distribution, so set the power on the light. Cycles only; EEVEE ignores light node trees [V manual light limitations; IES workflow K].
6. **Light linking** (Cycles 4.0+, EEVEE lamps 4.3+): exclude glass and curtains from fill lights, give a hero object its own rim, and use **shadow linking** to stop window frames shadowing a key lamp. 5.0 lets light linking be edited in library overrides, and 5.2 adds copy-to-selected [V]. Emissive-mesh linking is Cycles-only (03 §7).
7. **AgX** (default 4.0+) handles bright windows far better than Standard. Use the "Punchy"/"Base Contrast" looks rather than cranking saturation. For client-matching to sRGB/Standard JPEG previews, remember AgX desaturates hot highlights (03 §1.2).
- Night interiors: world strength ~0.01–0.05 deep blue, practicals carry the scene, exposure +1..+3 [K].
- "Dark interior" diagnosis order: glass blocking sun (A9) → backface/normals on walls → too few diffuse bounces (use 4–8) → clamp too low → sun outside the window frustum → exposure [K].

### A6. Cutting Cycles interior noise and render time (RTX 3060 6 GB)
Generic settings are in 03 §2.3–2.5. Archviz-specific order of impact [K + V notes]:
1. **Device = GPU Compute + OptiX** (Preferences > System). Persistent Data on for walkthrough animations.
2. **Adaptive sampling**: noise threshold 0.01–0.02 for stills (0.03–0.05 for animation previews), max samples 512–2048, min samples 0 (auto). Let the threshold do the work.
3. **Denoise**: OptiX for speed, OIDN (GPU on RTX) for quality, Prefilter Accurate, albedo+normal passes. For animation, OIDN with the temporal-stable approach, or render at lower samples plus a high threshold [K]. **5.3 viewport DLSS denoiser** (driver ≥ 620) makes interactive lookdev much faster [V].
4. **Light paths for interiors**: total 8–12, diffuse 4–6 (more bounces = brighter, more realistic interiors), glossy 2–4, transmission 8–12 (stacked glass), transparent 8+ (curtains, foliage alpha), **caustics off**, **Filter Glossy 0.5–1**, **Clamp Indirect 5–10** (lower = fewer fireflies but darker).
5. **Fast GI Approximation** (Light Paths > Fast GI, AO-based after N bounces) can halve render time for previews. It changes the look, so use it consistently or not at all [K].
6. **Light Tree** on (default) for scenes with many practicals. Portals for sky light. Avoid many tiny bright emissive meshes; use lights instead.
7. **Fireflies** in interiors come mostly from sun → glossy floor → diffuse wall paths and small bright reflections. Fixes: clamp indirect, filter glossy, roughness ≥ 0.05 on floors, Sun angle 0.5–1° (not 0) [K].
8. **VRAM (6 GB)**: 5.2+ **Texture Cache** (Render > Performance > Texture Cache + Auto Generate → writes `blender_tx/` next to images; CLI `blender scene.blend --command maketx`) [V 5.2 notes]. Simplify > Texture Limit 2K (4K hero only) + Texture Resolution % (5.2+). Instance furniture (collection instances or GN instances), don't realize. Decimate background trees. If still OOM: render the exterior/backplate separately, or CPU render the final frame. A 3060 6 GB holds a typical furnished apartment with 2K textures; scenes with ~200+ unique 4K PBR sets will not fit [K].
9. **Resolution/time**: render 0.5× with OIDN for previews; for animation walkthroughs, prefer EEVEE (5.x EEVEE with raytracing) or UE/Twinmotion [K].
10. Use the Render Time pass (5.0+) to find the expensive pixels (often glass, curtains, plants) [V 5.0 cycles].

### A7. Camera
- **Two-point perspective (verticals stay vertical)**: rotate the camera to exactly **X = 90°, Y = 0** (level), then frame vertically with **Lens > Shift Y** instead of tilting. Shift is a fraction of the larger sensor dimension (Shift Y 0.1 ≈ moving the frame up 10% of the width in landscape) [K]. Tilting even 3–5° produces converging verticals, a classic amateur tell.
- Focal lengths (full-frame 36 mm sensor) [K]: interiors **18–24 mm** (16 mm max before edges stretch visibly; correct verticals with shift), interior details and vignettes 35–50 mm, exteriors 24–35 mm (35–50 for street-level hero), aerial 50–100 mm. Camera height **1.2–1.6 m** for interiors (1.6–1.7 eye level; 1.0–1.2 is "seated" and makes furniture look grander).
- One-point perspective: camera square to the back wall, centered, symmetric compositions [K].
- DOF is mostly off or subtle for archviz (f/8–f/11 equivalent). If on, focus on a mid-ground object [K].
- Clipping: interior camera **Clip Start 0.01–0.1 m**, Clip End to fit. A camera outside the room shooting through a wall: use clip start to cut the wall (cheap "section" camera) [K].
- Batch cameras: one camera per shot, markers bound to cameras (Ctrl+B in the timeline) to render all views in one job, or a script that loops `scene.camera` and renders [K].

### A8. Asset libraries
- **Asset Browser** (3.0+): mark collections, objects, materials, and node groups as assets. Catalogs live in `blender_assets.cats.txt`. Import method per library: **Link / Append / Append (Reuse Data)**. Use *Append (Reuse Data)* for materials so textures and node groups aren't duplicated. 5.2 renamed "Follow Preferences" → "Follow Asset or Preferences", and individual assets can have a preferred import method [V 5.2 notes].
- **5.2 online asset libraries**: register a URL in Preferences > Asset Libraries, which requires "Allow Online Access". Essentials now includes online-hosted assets [V].
- **5.3**: remote libraries with **access tokens**, per-version asset replacement files (`name@b5_3.blend`), asset-library **extensions** (CC0 allowed on extensions.blender.org), and rename/move of assets in external `.asset.blend` files from the browser [V]. Build your own studio archviz library as a remote library (see B13).
- **Poly Haven**: assets are CC0. The official "Poly Haven Asset Browser" add-on is **paid** ($69 Superhive, or Patreon $5 tier), with a stated goal of making it free [C polyhaven.com/plugins/blender]. Free alternatives: download manually, or **BlenderKit** (free open-source add-on, 48k+ free assets including Poly Haven HDRIs/textures, plus paid tiers) [C cgchannel 2025].
- **Project system (5.3)**: project asset libraries, `{project_root}` path variables, and project OCIO, so ACES projects can be pinned per project [V 5.3 core]. This is the right place to anchor archviz job folders.
- House rules [K]: each asset .blend is self-contained (pack or relative textures), real-world scale, origin at floor contact, applied transforms, named materials, a catalog per category (Furniture/Seating, Lighting/Pendant…), and preview renders with consistent lighting.

### A9. Glass, curtains, and other translucency
- **Window glass**:
  - Model as a **thin solidified pane (4–6 mm) or a single plane**, never a solid block. IOR 1.5–1.52, roughness 0.
  - Problem: in Cycles, a refractive glass pane **blocks direct sunlight** when caustics are off, so the interior goes dark [K].
  - Fixes, in order of preference:
    - (a) **5.2+ Principled "Thin Wall"** on the glass. It treats the surface as a thin sheet, and reports say interiors look less dark and render faster [V 5.2 rendering + C cgchannel]. Whether thin-wall glass fully passes shadow rays is [?], so A/B test it.
    - (b) Object Properties > Visibility > **Ray Visibility: disable Shadow** for the glass objects (simplest, exact for flat panes) [K].
    - (c) The classic shader trick: Mix Shader factor = Light Path **Is Shadow Ray** (or "Is Shadow Ray + Is Diffuse Ray"), shader 2 = Transparent BSDF [K].
  - Don't double-pane with actual air gaps unless needed. Each pane adds transmission bounces.
- **Glass in EEVEE (4.2+)**: Render Method Dithered + raytracing, or Blended + "Thickness" for planar glass [K].
- **Glass to UE**: make glass a **separate mesh and material**; in UE use the Translucent blend mode with the *Thin Translucent* shading model for windows. glTF transmission/IOR/volume extensions import into UE via Interchange only partly [K/?]. Twinmotion converts complex glTF materials (frosted glass, sheen) to generic ones [V TM docs].
- **Curtains**:
  - Sheer: Principled with Transmission ~0.3–0.7 plus alpha/opacity texture, or Mix(Translucent, Transparent) with a weave mask. Enable *Thin Wall* in 5.2+ [K].
  - Heavy drapes: diffuse + sheen + slight translucency.
  - Geometry: cloth-sim a plane with pinned top verts and Solidify 2–3 mm, or BagaPie/asset curtains.
  - Raise **Transparent bounces** (≥ 16) when layering sheer curtains, or you get black patches [K].
- **Mirrors**: metallic 1, roughness 0–0.02, base color 0.9. A flat mirror plus sun makes a caustic hot spot, so clamp it [K].
- **Plants** behind glass: alpha-mapped leaves need transparent bounces; Thin Wall is meant for leaves too [V 80.lv].
- **5.3 dispersion** (Principled Transmission panel) is for jewelry and crystal. Leave it at 0 for windows, since it costs samples [V 5.3 cycles].

### A10. Organizing huge scenes
- Collection structure [K]: `00_Cameras / 01_Architecture (Walls, Floors, Ceilings, Glazing) / 02_Furniture / 03_Lighting (Sun+Sky, Portals, Practicals) / 04_Exterior (Context, Vegetation, Backplate) / 99_WIP`. Hide/disable by collection; use **view layers** for exterior/interior passes or masks.
- **Link vs Append** [K + V]:
  - **Link** (File > Link, Ctrl+Alt+O) furniture/plant libraries and context buildings. You get one source of truth and smaller files, but the data isn't editable without overrides.
  - **Append** (Reuse Data) when you will modify, or deliver to a client as one file.
  - **Collection instances** (Add > Collection Instance) are light: Cycles instances them, and the viewport draws them fast.
- **Library overrides**: make them on a linked **collection instance** (Object > Library Override > Make). Blender overrides the whole hierarchy under the root collection, but only selected items become *editable* (the rest are "system overrides"). No Edit Mode on overrides. Resync happens on load and is **slow if libraries changed**, so keep libraries saved/updated. "Resync Enforce" for broken old overrides can lose edits [V] https://docs.blender.org/manual/en/latest/files/linked_libraries/library_overrides.html. Use overrides for transform, visibility, and material swaps on linked assets. For deep edits, append instead.
- **Paths**: keep everything relative (`//textures/...`). Use File > External Data > Make Paths Relative / Find Missing Files, and Outliner "Blender File" view > Relocate library. 5.3 project `{project_root}` variables make paths portable across machines [V 5.3].
- **Packed linked data** (5.x): 5.3 saves only *directly* linked packed IDs, which shrinks multi-level linking pipelines [V 5.3 core].
- Performance hygiene: Purge unused data (File > Clean Up > Purge, recursive), avoid millions of realized GN instances, disable modifiers in viewport (subsurf viewport 0), viewport **Simplify** for heavy scenes, and use Display As Bounds for vegetation [K].

### A11. Exporting archviz to UE5 and Twinmotion
(Base FBX settings, naming, collision, LOD → 02.) Archviz specifics:
- **Format choice** [K + C + V]:
  - **FBX** for UE static meshes (most predictable).
  - **USD** for whole-scene layouts (instancing preserved; UE USD Stage/Interchange) [?: quality varies by UE version].
  - **glTF/GLB** for Twinmotion (reported to work best from Blender; TM also takes FBX, skp, obj, udatasmith; **no USD** and **no DAE** as of TM 2026.2) [V TM docs; C Epic forum].
  - **No official Datasmith exporter for Blender** [C Epic forum].
- **Lumen**: walls, floors, and ceilings need **real thickness (≥ ~10 cm)**. Single-sided planes and thin walls leak light because mesh distance fields have holes. Keep the room closed (no gaps at wall–ceiling joints). Check in UE with Show > Visualize > Mesh Distance Fields [C Epic forums, citing Lumen docs].
- **Baked lighting (Lightmass)** if still used: non-overlapping **UV1 lightmap channel** with padding. Disable UE "Generate Lightmap UVs" if you author your own [C].
- **Split meshes sensibly**: per wall run or per room, not one giant mesh (culling, Nanite clusters, lightmap resolution) and not thousands of tiny pieces (draw calls). **Glass is always separate**. Furniture goes as individual assets with pivots at the floor contact point [K].
- **Nanite** for architecture and dense furniture. Masked/foliage Nanite is supported in newer UE 5.x [K/?]. Bevel geometry is fine under Nanite, so prefer real bevels over normal-map bevels.
- **Materials do not transfer meaningfully** via FBX (base colour, normal, maybe roughness). Plan to rebuild in UE with master materials + instances. Real UVs are required (A4). Pack ORM textures (02).
- **Instancing**: linked duplicates (Alt+D) / collection instances → FBX exports repeated geometry. Export **one asset per mesh** (Collection Exporters 4.2+ with a "center" option in 5.3 [V via 02]) and place in UE, or use USD/glTF instancing (glTF exporter "GPU Instances" option, EXT_mesh_gpu_instancing) [K/?].
- Twinmotion: complex glTF materials (frosted glass, sheen) get converted to generic materials [V]. Nanite/auto-LOD are available on import [V]. Since SketchUp is in the user's stack, **SU → Twinmotion directly (skp/Datasmith) may beat SU → Blender → TM** unless Blender adds value (modeling, UVs, assets).

### A12. Archviz gotchas & known issues
| # | Symptom | Cause / fix | Ver | Src |
|---|---|---|---|---|
| 1 | DAE import missing | COLLADA removed | 5.0+ | [V] devtalk legacy thread https://devtalk.blender.org/t/moving-collada-i-o-to-legacy-status/34621 |
| 2 | .skp importer fails to load in 5.1 | Compiled for Py 3.11 / Blender 4.x; Bonsai has the same class of issue | 5.1+ | [V] github README |
| 3 | SKP from newer SU won't open | Importer SDK older than file | any | [C] SU forum |
| 4 | Box-mapped texture stretched | Unapplied/non-uniform scale | any | [C] osarch |
| 5 | Interior too dark behind windows | Glass blocks shadow rays (caustics off) | any | A9 fixes; 5.2 Thin Wall |
| 6 | Comp nodes broken after upgrade | Pass names renamed (DiffCol→Diffuse Color, Z→Depth…); compositor moved to node groups | 5.0 | [V] 5.0 rendering notes; 01 §7.22 |
| 7 | Sky looks different | New Multiple Scattering mode; Nishita = "Single Scattering" (legacy) | 5.0 | [V] |
| 8 | Old SSS furniture fabrics look different | Random Walk rescaled; old files auto-set "Random Walk (Legacy)" | 5.2 | [V] |
| 9 | EEVEE scenes render darker | SSR overhaul / backface option | 5.2 | 03 §0 |
| 10 | OptiX unavailable | Driver < 575 | 5.2+ | [V] |
| 11 | Viewport DLSS missing | Needs NVIDIA driver ≥ 620 | 5.3 | [V] |
| 12 | Override edits lost after library update | Resync overwrote; "Resync Enforce" loses more | 3.2+ | [V] manual |
| 13 | Voronoi-based procedural looks changed | Voronoi rewritten (faster, different pattern) | 5.0 | [V] |
| 14 | Point Density scattering gone | Node removed → GN volume | 5.0 | [V] |
| 15 | Lumen light leaks in UE | Walls < ~10 cm / single-sided | UE5 | [C] |
| 16 | Portals do nothing | Light is mostly from the Sun lamp, or the portal is too small/misplaced/outdoors | any | [V] manual, [C] #44528 |
| 17 | GPU drawing/viewport glitches after 5.3 upgrade | Vulkan now default (Win/Linux); test with `--gpu-backend opengl` | 5.3 | [C] |
| 18 | Online assets don't show | "Allow Online Access" off | 5.2+ | [V] |

---


## Primary sources
- Release notes: 5.0 [rendering](https://developer.blender.org/docs/release_notes/5.0/rendering/), [cycles](https://developer.blender.org/docs/release_notes/5.0/cycles/), [python](https://developer.blender.org/docs/release_notes/5.0/python_api/) · 5.1 [cycles](https://developer.blender.org/docs/release_notes/5.1/cycles/) · 5.2 [cycles](https://developer.blender.org/docs/release_notes/5.2/cycles/), [rendering](https://developer.blender.org/docs/release_notes/5.2/rendering/), [assets](https://developer.blender.org/docs/release_notes/5.2/assets/) · 5.3 [index](https://developer.blender.org/docs/release_notes/5.3/), [assets](https://developer.blender.org/docs/release_notes/5.3/assets/), [python](https://developer.blender.org/docs/release_notes/5.3/python_api/), [cycles](https://developer.blender.org/docs/release_notes/5.3/cycles/), [core](https://developer.blender.org/docs/release_notes/5.3/core/) · [4.1 python](https://developer.blender.org/docs/release_notes/4.1/python_api/) · [4.4 python](https://developer.blender.org/docs/release_notes/4.4/python_api/)
- Extensions: [manifest schema 1.0.0](https://developer.blender.org/docs/features/extensions/schema/1.0.0/) · [add-on rules](https://docs.blender.org/manual/en/latest/advanced/extensions/addons.html) · [wheels](https://docs.blender.org/manual/en/latest/advanced/extensions/python_wheels.html) · [remote asset libraries (dev)](https://developer.blender.org/docs/features/asset_system/remote_asset_libraries/) · [remote asset libraries (manual)](https://docs.blender.org/manual/en/5.3/files/asset_libraries/remote_asset_libraries.html) · [wheel conflicts #119681](https://projects.blender.org/blender/blender/issues/119681)
- API: [gotchas/crashes](https://docs.blender.org/api/current/info_gotchas_crashes.html) · [gpu](https://docs.blender.org/api/current/gpu.html) · [msgbus](https://docs.blender.org/api/current/bpy.msgbus.html) · [handlers](https://docs.blender.org/api/current/bpy.app.handlers.html) · [Operator](https://docs.blender.org/api/current/bpy.types.Operator.html) · [operator flags](https://docs.blender.org/api/current/bpy_types_enum_items/operator_type_flag_items.html) · [FileHandler](https://docs.blender.org/api/current/bpy.types.FileHandler.html)
- Manual: [light objects/power table](https://docs.blender.org/manual/en/latest/render/lights/light_object.html) · [light settings/portals](https://docs.blender.org/manual/en/latest/render/cycles/light_settings.html) · [library overrides](https://docs.blender.org/manual/en/latest/files/linked_libraries/library_overrides.html)
- Dev loop: [blender_vscode](https://github.com/JacquesLucke/blender_vscode) · [fake-bpy-module](https://github.com/nutti/fake-bpy-module) · [VS Code handbook](https://developer.blender.org/docs/handbook/extensions/addon_dev_vscode/) · [pytest-blender](https://pypi.org/project/pytest-blender) · [Blender Studio tools](https://studio.blender.org/tools/addons/overview)
- Archviz tools: [Bonsai versions](https://extensions.blender.org/add-ons/bonsai/versions/) · [Archimesh](https://extensions.blender.org/add-ons/archimesh/) · [Archipack setup](https://blender-archipack.gitlab.io/setup.html) · [BagaPie](https://extensions.blender.org/add-ons/bagapie/) · [sketchup_importer](https://github.com/martijnberger/sketchup_importer) · [skppy thread](https://blenderartists.org/t/skppy-and-sketchup-skp-import-export/1649961) · [COLLADA I/O extension thread](https://forum.blender.org/t/collada-i-o-extension/42779) · [Poly Haven plugin](https://polyhaven.com/plugins/blender) · [SketchUp glTF help](https://help.sketchup.com/en/sketchup/working-gltf-files)
- Engines: [Twinmotion geometry formats](https://dev.epicgames.com/documentation/en-us/twinmotion/overview-of-geometry-in-twinmotion) · [Epic: no Blender Datasmith](https://forums.unrealengine.com/t/datasmith-for-blender/258888) · [UE archviz prep tutorial](https://dev.epicgames.com/community/learning/tutorials/YaYm/things-to-consider-when-preparing-archviz-models-for-unreal-engine-5) · Lumen thin-wall leaks: [forum](https://forums.unrealengine.com/t/how-to-get-rid-of-light-leaking-through-the-walls/794248)
