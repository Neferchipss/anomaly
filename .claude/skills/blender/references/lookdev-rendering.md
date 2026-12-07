# 03 — Creative Craft & Look-Dev: Shading, Lighting, Rendering, Composition, GN, Sculpt, Animation

> File map for cross-references in this doc: **01** = `python-api-versions.md`, **02** = `game-pipeline-ue5.md`, **03** = `lookdev-rendering.md`, **04** = `archviz.md` (Part A) + `addon-tooldev.md` (Part B), **05** = `modeling.md`; helper scripts (`mlib.py`, `compat.py`) live in `~/.claude/skills/blender/scripts/`. Research-time scratch paths (`scratch_py/...`) are historical; the tested scripts there are kept in `~/blender-skill-research/scratch_py/`.

**Contents:** 0. Version timeline: craft-relevant features only · 1. Shading · 2. Lighting & Rendering · 3. Camera & Composition · 4. Geometry Nodes · 5. Sculpting, Retopo, Animation, Grease Pencil · 6. Creative heuristics: pro vs amateur · 7. Gotchas & known issues (with links) · 8. Quick "default good" starting setups (for Claude to apply)

Research date: 2026-11-24. Covers Blender 4.2 LTS / 4.5 LTS / 5.0 / 5.1 / **5.2 LTS (released 2026-07-14)** / **5.3 (released 2026-11-10)**.
Target user: UE5 game tech artist, RTX 3060 Laptop 6 GB VRAM. Markers: **[V]** = checked against official release notes or the manual in this session; **[K]** = established practice / my own knowledge, not re-checked; **[?]** = uncertain, verify before you rely on it.

> **Version reality check:** the brief said "5.1", but 5.2 LTS and 5.3 are both out. 5.2 LTS is the supported line until July 2028. 4.2 LTS has reached end of life (https://blender.org/download/lts/4-2/). 4.5 LTS is still supported. Write skill instructions that work on 4.5 LTS, 5.x and 5.2 LTS, and flag version-specific features.

---

## 0. Version timeline: craft-relevant features only

| Ver | Craft-relevant changes | Source |
|---|---|---|
| 4.0 | **AgX** replaces Filmic as the default view (new files only). **Principled BSDF v2**: Coat/Sheen layers, IOR-driven specular, "IOR Level", subsurface uses Base Color. Light & shadow linking (Cycles). Multiscatter GGX becomes the cheap default. **Repeat zone** (GN). Point/spot lights become double-sided sphere lights. Normal Map node Strength interpolation changed. | [V] https://developer.blender.org/docs/release_notes/4.0/shading/ , /4.0/cycles/ , /4.0/color_management/ |
| 4.1 | GN **Bake node** and **Menu Switch**. OIDN 2 GPU denoising on RTX. | [K] |
| 4.2 LTS | **EEVEE Next** (now just "EEVEE"): virtual shadow maps, screen-space ray tracing for every BSDF, displacement, unlimited lights (4096 visible), per-object volume probes. Legacy **Bloom removed** (use the compositor Glare node set to Bloom). Blend Mode becomes **Render Method** (Dithered/Blended). GPU compositor for final renders. Khronos PBR Neutral view. Add-ons move to the extensions platform; **Node Wrangler stays bundled** but you must enable it. GN gizmos and matrix sockets. | [V] https://developer.blender.org/docs/release_notes/4.2/eevee/ , /4.2/eevee_migration/ |
| 4.3 | **Grease Pencil v3** rewrite: layer groups, GN support. Files saved in 4.3 **won't open their GP objects in 4.2** (no backward compatibility). **For Each Element zone**. Brush assets and the asset shelf in sculpt/paint. Sculpt about 5× faster to enter and about 8× faster brush evaluation. **EEVEE light + shadow linking**. | [V] cgchannel / code.blender.org/2024/11/this-summers-sculpt-mode-refactor/ |
| 4.4 | **Slotted Actions**: one Action holds several data-blocks. GN Normal input now outputs corner normals (a legacy toggle exists). Faster Triangulate node. | [V] /4.4/geometry_nodes/ |
| 4.5 LTS | GN import nodes (OBJ/PLY/STL/CSV/VDB/Text), Set Mesh Normal, Camera Info (culling), Field Average/Min-Max/Variance, **Visual Geometry to Objects** operator. | [V] /4.5/geometry_nodes/ |
| 5.0 | **Working color space** (Linear Rec.709 default, plus Rec.2020 and ACEScg). **ACES 1.3/2.0 and AgX HDR views**, HDR display output. **Bundles & Closures** in GN *and* shaders. **Shader Repeat zone**. Shader Menu Switch. Volume **grids** in GN (SDF booleans, advect…). Cycles **unbiased null-scattering volumes** become the default. **Adaptive subdivision no longer experimental**. Thin film iridescence. **Render Time pass**. Pass names changed ("DiffCol"→"Diffuse Color", "Z"→"Depth"). Compositor tree becomes a data-block; **Composite node removed** (use Group Output). "Use Nodes" removed. Engine id `BLENDER_EEVEE_NEXT`→`BLENDER_EEVEE`. Point Density texture removed. Voronoi faster but its **pattern changed**. | [V] /5.0/cycles/, /5.0/eevee/, /5.0/rendering/, /5.0/geometry_nodes/, /5.0/color_management/, /5.0/compositor/ |
| 5.1 | **Raycast shader node** (Cycles + EEVEE; EEVEE is screen-space only). EEVEE **Light Path Intensity** (global indirect multiplier). Shader to RGB now evaluates transparency. Max AOVs 128. Faster material compile (cold Vulkan 24.9 s → 11.7 s). EEVEE texture memory −30–40%. Cycles GPU +5–10%. Normal Map option for undisplaced vs displaced normals. GN Bone Info node, Get/Store Bundle Item, String to Curves with sockets. | [V] /5.1/cycles/, /5.1/eevee/, /5.1/geometry_nodes/ |
| 5.2 LTS | **Cycles Texture Cache** (.tx tiles, big VRAM saver). **Principled Thin Wall** toggle. Shader **Time** node. GN **Lists**, Geometry Bundles, **experimental XPBD physics (hair/cloth)**, Mesh Bevel node, Merge Points / Cluster nodes, GN on Empties. EEVEE SSR overhaul: new Backface option, **some scenes render darker**, Fast GI far-thickness removed. Shadow pool up to 2 GB. Random Walk SSS rescaled; old files auto-switch to "Random Walk (Legacy)". OptiX needs driver ≥575. | [V] /5.2/cycles/, /5.2/eevee/, /5.2/geometry_nodes/, /5.2/rendering/ |
| 5.3 | EEVEE **Material Lighting nodes** (Light Accumulation, Light Info, Light Evaluation, Shadow Raycast…): first-class **NPR/toon** building blocks. EEVEE **panoramic cameras**. **Vulkan default on Windows/Linux**. Cycles **DLSS viewport denoiser** (NVIDIA driver ≥620). Principled Dispersion in the Transmission panel. Anisotropic rough transmission. Sky Texture sun disc in EEVEE (**lights differently**). GN Rasterize Points, Poisson Solver, Construct Curves, Combine List. GP "Frame Duration" disabled (breaking). | [V] /5.3/cycles/, /5.3/eevee/, /5.3/geometry_nodes/, /5.3/ |

---

## 1. Shading

### 1.1 Principled BSDF (v2, 4.0+): inputs and realistic values
Manual: https://docs.blender.org/manual/en/latest/render/shader_nodes/shader/principled.html [V]

- **Base Color** is diffuse albedo for dielectrics and F0 reflectance for metals. Realistic albedo stays roughly **0.02–0.9 linear** (about sRGB 30–240). Avoid pure black and pure white. The Cycles noise page also says to keep color components **≤0.8** for less noise and to brighten lights instead [V manual reducing_noise].
- **Metallic** should be **0 or 1** with very few exceptions. Use in-between values only for masks such as dirt over metal.
- **Roughness** guides [K]: polished chrome 0.05–0.15, glossy plastic 0.2–0.35, satin paint 0.35–0.5, wood and leather 0.5–0.7, concrete and fabric 0.8–1.0. **Never use one constant value on a hero asset**; vary it with a texture.
- **IOR** defaults to 1.5 (glass) [V]. Water 1.33, plastic/acrylic 1.46–1.5, skin about 1.4, sapphire 1.77, diamond 2.42 [K]. Specular now comes from IOR. **IOR Level** 0.5 = no change, 0 = no reflection, 1 = double [V]. It replaces the old "Specular 0.5" slider and is the input to texture a specular/cavity map into.
- **Specular Tint**: for metals it tints the *edge* color (F82 model) [V]. Gold-like F0 values (linear, approximate) [K]: gold (1.0, 0.77, 0.34), copper (0.95, 0.64, 0.54), aluminium (0.91, 0.92, 0.92), iron (0.56, 0.57, 0.58), silver (0.97, 0.96, 0.92).
- **Coat**: Weight / Roughness / IOR (1.5) / **Tint** / separate Normal. Car paint = metallic flake base + Coat Weight 1, Coat Roughness 0.02–0.1. The coat sits above emission, so you can do a screen behind glass [V].
- **Sheen** (microfiber model): Weight, Roughness, Tint. Use it for cloth or velvet and for **dust on any material** [V]. Cloth: Sheen Weight 0.3–1, Roughness about 0.3–0.5 [K].
- **Subsurface**: Weight 0 or 1. Color comes from Base Color (there is no separate SSS color since 4.0). Radius is per-RGB, e.g. skin (1.0, 0.2, 0.1). **Scale** is in scene units, so a correctly scaled human head needs a scale around 0.005–0.02 m [K/?]. Methods: Christensen-Burley (faster), **Random Walk** (accurate, closed meshes), Random Walk (Skin). Skin anisotropy about 0.8 [V]. In **5.0** SSS uses a multi-bounce random walk: fewer dark artifacts, slower renders [V]. In **5.2** the radius scaling was rebalanced and old files show "Random Walk (Legacy)" [V].
- **Transmission** Weight 1 for glass/liquids. Dispersion moved into the Transmission panel in 5.3 (Cycles only). Dispersion is noisy: raise samples and Indirect Clamp [V].
- **Emission**: Color + **Strength (default 0)**. 1.0 = "shadeless" match to the color. Screens and LEDs use 2–20 depending on exposure [K].
- **Thin Film** (5.0+, Cycles only): Thickness in nm (strong effect between 100 and 1000), IOR 1.33 default. Good for soap bubbles, oil, lens coatings, and heat-tinted metal (via the Metallic BSDF) [V].
- **Thin Wall** (5.2+): for leaves, paper and window panes. SSS radius has no effect. In EEVEE, also set Thickness 0 / Thickness Mode Slab [V].
- **Diffuse Roughness** (Cycles only) switches to Oren–Nayar above 0. Use it for clay, the moon, rough fabric [V].
- **Distribution**: keep **Multiscatter GGX**. Plain GGX darkens rough metals [V].
- Alpha: in EEVEE set Material > Settings > **Render Method = Dithered** (the default, hashed-like). For a hard alpha clip, add a Math **Greater Than** node (threshold 0.5) before the Alpha input [V 4.2 migration].

### 1.2 Color management: the #1 gotcha
- **Image Texture color space**: Base Color, Emission and SSS color = **sRGB**. Roughness, Metallic, Normal, Height/Displacement, AO, Opacity, packed ORM masks = **Non-Color**. Getting this wrong makes roughness too glossy or too matte and bends normals wrongly. Packed **ORM/MRAO from UE workflows**: one Non-Color image → **Separate Color** → R=AO (usually multiplied into Base Color or ignored in Cycles), G=Roughness, B=Metallic [K].
- **Normal maps**: Image (Non-Color) → **Normal Map node** (Tangent Space, Strength 1) → Normal. **Blender = OpenGL (Y+)**. UE/Substance "DirectX" maps need the **green channel inverted**: Separate Color → Invert/Math 1−G → Combine Color. **Never** plug a normal map straight into Normal or through a Bump node [K]. Strength values other than 1 render differently from pre-4.0 files [V].
- **View Transform** (Render Properties > Color Management):
  - **AgX** (default since 4.0): handles overexposure gracefully, so bright colors go toward white "like real cameras" [V]. Complaint: it looks **desaturated/flat** and shifts hue (e.g. saturated reds go orange). Fix: Look = **"Punchy"** or "Medium High/High Contrast", or grade later. Discussion threads: https://blenderartists.org/t/agx-changes-hue/1527123 [V]
  - **Filmic**: still available. A legacy look; Filmic Log is useful for grading.
  - **Standard**: a 1:1 sRGB transfer with no tonemapping. Use it for **NPR/toon, UI icons, sprite/impostor/flipbook renders for UE, color-picked brand colors, and matching texture colors to the engine**. It clips highlights harshly, so it is not for photoreal scenes with bright lights [V forum consensus].
  - **Khronos PBR Neutral** (4.2+): built for e-commerce/product shots. It keeps base color hue and saturation under neutral light while still compressing highlights. Can give odd results with saturated lights [V] https://devtalk.blender.org/t/adding-pbr-neutral-tone-mapper/33602
  - **ACES 1.3 / ACES 2.0** (5.0+): for a **UE5-like look**. UE's default tonemapper is ACES-based (Filmic ACES approximation), so ACES 1.3 in Blender is the closest preview of how lighting will read in UE [?: approximate, not identical].
- **Working space** (5.0+): Linear Rec.709 is the default. ACEScg/Rec.2020 are for wide-gamut pipelines. Pick it at project start; converting later is approximate [V]. **Keep Rec.709 for game work.**
- **Exposure / Gamma** in Color Management are non-destructive. Use Exposure rather than cranking every light.
- Baking (normal/AO/diffuse bakes) writes **linear** data and is not affected by the view transform. Save color bakes as sRGB PNG and data bakes as Non-Color [K].
- 5.0 color picker has Linear and Perceptual sliders. Brush colors are now scene-linear [V].

### 1.3 PBR texture import
- **Node Wrangler** is bundled but **disabled by default**. Enable it in Preferences > Add-ons [V: listed in manual add-ons]. Select the Principled node and press **Ctrl+Shift+T** ("Add Principled Setup"), then multi-select the maps. It auto-detects them by filename suffix (`_albedo/_basecolor/_diff`, `_rough`, `_metal`, `_nor/_normal`, `_disp/_height`, `_ao`), sets Non-Color, and adds Normal Map and Displacement nodes. **Check**: it assumes OpenGL normals, and it may wire AO via a Mix node and displacement via a Displacement node that only acts when the material's displacement setting allows it [K].
- Other NW keys: **Ctrl+T** adds Texture Coordinate + Mapping to a texture. **Ctrl+Shift+Click** previews any node through an Emission viewer (indispensable for debugging masks). **Alt+S** swaps links. **Ctrl+Alt+Click-drag** lazy-connects.
- Free sources: Poly Haven (HDRIs/textures/models), ambientCG, Blender's Essentials assets.
- Large scenes: use **Box projection** (Image Texture > Box, Blend 0.1–0.3) with Object coordinates to skip UVs on environment pieces. In 5.0+, closures enable "blended box mapping / texture bombing" node groups [V 5.0 rendering].

### 1.4 Procedural texturing patterns [K]
- **Chain**: Texture Coordinate (Object, or Generated for single objects; UV for baking) → Mapping → Noise/Voronoi/Wave/Gabor (4.3+) → **Color Ramp/Map Range** (set contrast) → mix into Roughness/Base Color/Bump.
- **Domain warping**: add Noise (Color output, factor 0.1–0.5) into the vector before the main texture. This breaks up the CG regularity.
- **Edge wear**: Cycles uses **Bevel node** (radius 0.005–0.02) dot Geometry Normal (Vector Math Dot) → ramp. A cheaper option that works in both engines is **Geometry > Pointiness** (Cycles only, vertex-density dependent) or a baked curvature/AO. For game assets, bake curvature/AO in a baker; in-shader Bevel/AO nodes are slow.
- **Grunge/dirt**: AO node (Cycles, "Only Local") or Geometry > Pointiness → ramp → mix darker, rougher color into crevices.
- **Scale**: real-world unit scale matters for Noise Scale, displacement and SSS. Apply object scale (**Ctrl+A > Scale**) before procedural work, bevels and modifiers.
- **Bump**: Bump node Strength 0.05–0.3 and Distance ≈ the real feature size. Chain normal map → Bump's Normal input to combine. Bump node outputs **must go to Normal**, never to Displacement.
- **5.x**: the Raycast shader node (5.1) and Repeat zones in shaders (5.0) enable SDF-ish tricks, but both are expensive. Bake if possible [V].
- Voronoi pattern changed in 5.0, so **procedural materials from 4.x can look different in 5.0** [V].

### 1.5 Displacement
- Material > Settings > Surface > **Displacement = "Displacement and Bump"** (Cycles; the default "Bump Only" ignores true displacement). EEVEE 4.2+ supports displacement but treats "Displacement Only" as "Displacement and Bump" [V].
- Height image (Non-Color) → **Displacement node** (Midlevel 0.5 for 8-bit centered maps, **0 for many 16/32-bit EXR scans**; Scale in meters, start at 0.02–0.1) → Material Output **Displacement**. Use the **Vector Displacement** node for VDM.
- Geometry density: (a) **Adaptive subdivision**. Before 5.0 it needs Cycles Feature Set = Experimental plus the modifier's Adaptive toggle; from **5.0 it's always available** in the Subdivision Surface modifier, with a new "Object space" mode so instances share tessellation [V]. Dicing rate 1 px render / 2–8 px viewport. Watch VRAM. (b) Plain Subdivision Surface levels, or a Displace modifier for EEVEE/viewport.
- 5.0 changed **Normal Map + displacement** behavior (normal maps now use the undisplaced normal). 5.1 adds an option to apply the map to undisplaced or displaced normals [V]. Old files may shade differently.

---

## 2. Lighting & Rendering

### 2.1 Cycles vs EEVEE: when to use which
| | Cycles | EEVEE (Next, 4.2+) |
|---|---|---|
| GI/reflections | Path traced, ground truth | Screen-space rays + light probes (sphere/plane/volume). Off-screen info is missing. |
| Shadows | Exact. Soft via light size. | Virtual shadow maps. Soft shadows need **per-light Jitter** (off by default; viewport needs Sampling > Viewport > Jittered Shadows) [V] |
| SSS/volumes/caustics | Full (random walk, null-scattering volumes, MNEE caustics) | Approximate; volumes are froxel-based |
| NPR | No Shader to RGB | **Shader to RGB**, 5.3 Material Lighting nodes |
| Speed on 3060 | Seconds to minutes per frame | Real-time to seconds |
| Use for | Hero stills, product, archviz, glass/liquid, SSS | Animation previs, stylized, motion graphics, quick turntables, game-like look-dev matching UE Lumen-ish behavior |

The UE5 analogy: EEVEE ≈ UE deferred + Lumen screen traces + probes, and Cycles ≈ UE Path Tracer. To match UE look-dev, EEVEE + ACES view is the closest cheap preview [K/?].

### 2.2 GPU setup (frequently missed)
1. **Edit > Preferences > System > Cycles Render Devices → OptiX** (RTX). Tick the RTX 3060. Usually **untick the CPU**: on a laptop, hybrid CPU+GPU is often slower and runs hotter [K].
2. **Render Properties > Device = GPU Compute**, per scene. New scenes and factory settings default to **CPU** [V manual gpu_rendering].
3. Install NVIDIA Studio/Game drivers from nvidia.com (OEM laptop drivers can be stale). OptiX in 5.2 needs **≥575**, the 5.3 DLSS denoiser needs **≥620** [V]. Set Blender to "High performance" in Windows Graphics settings so Optimus doesn't run the viewport on the iGPU [K].
4. Run Blender on AC power (laptop GPU power limits) [K].
5. 5.3 makes **Vulkan** the default backend on Windows. If the viewport glitches or crashes, switch Preferences > System > Display Graphics > **Backend → OpenGL** [V 5.3 / K].

### 2.3 Cycles sampling, denoising, light paths: concrete presets
Manual: https://docs.blender.org/manual/en/latest/render/cycles/render_settings/sampling.html , https://docs.blender.org/manual/en/latest/render/cycles/optimizations/reducing_noise.html [V]

**Final still (3060 6 GB):**
- Render: Noise Threshold **0.01** (product/hero: 0.005; previews 0.03–0.05), Max Samples 1024–2048, Min Samples 0 (auto). Time Limit if needed.
- Denoise: **OpenImageDenoise**, Passes **Albedo + Normal**, Prefilter **Accurate**, Quality High, **Use GPU** (OIDN 2 runs on RTX). OIDN is generally the highest quality and the default; OptiX is faster [V]. 5.1 improved denoising of textured transparency and roughness [V].
- Viewport: max 32–128, Denoise **OptiX** (fast, interactive) or **DLSS** in 5.3+ (upscales and accumulates temporally). Start denoising after 1–4 samples.
- **Light tree** ON (default): big win with many lights or emissive meshes.
- **Light Paths** (default total 12, diffuse 4, glossy 4, transmission 12, volume 0, transparent 8):
  - Exterior/product: Total 8, Diffuse 3, Glossy 4, Transmission 8, Volume 1, Transparent 8–16 (raise for foliage/hair alpha cards).
  - Interior: Diffuse 4–6. Use **Light Portals** in windows (area light > Portal) [V].
  - **Clamping**: Direct 0 (off), **Indirect 3–10**. This kills fireflies; too low dims glossy bounce [V].
  - **Caustics**: turn off Reflective/Refractive unless needed. **Filter Glossy 0.5–1.0** [V].
  - **Fast GI Approximation** (Light Paths > Fast GI, AO-based bounce cutoff) is good for big exteriors and animation [K].
- Film: Pixel filter Blackman-Harris 1.5 px. **Transparent** for compositing over backgrounds or game UI assets.
- Performance: Tiling is always on in 5.0 (the option is gone; Tile Size 2048 default). Smaller tiles (512–1024) **reduce VRAM** [V]. **Persistent Data** (Performance > Final Render) keeps the BVH and textures between animation frames for a large speedup, **but it holds memory**. On 6 GB, turn it off if you hit OOM [K].
- 5.0 **Render Time pass** (View Layer > Passes > Data) shows where the frame time goes. Use it to find expensive materials [V].

**Animation (Cycles):** threshold 0.03–0.05, max 256–512, OIDN with Albedo+Normal. Flicker comes from per-frame denoising. Mitigate with more samples, or render the noisy passes and use the compositor **Denoise node** consistently. Or switch to EEVEE [K].

### 2.4 Noise and firefly troubleshooting (ordered checklist)
1. Fireflies on glossy/caustics: Clamp Indirect 5, Filter Glossy 1, disable caustics.
2. Small, bright light sources: increase light **size** (soft shadows converge faster), or swap tiny emissive meshes for real lights. For emissive meshes, keep **Emission Sampling = Auto**. On dim glowing meshes set Emission Sampling **None** (the old "MIS off") [V manual / ? exact UI name per version].
3. HDRIs with a sharp sun: keep World > Settings > Sampling Auto (MIS), or use a separate **Sun lamp** plus an HDRI with the sun painted out [K].
4. Interiors: portals, more diffuse bounces, raise exposure rather than light power.
5. Glass shadows too dark: Light Path trick, Mix Shader(Glass, Transparent, fac = **Is Shadow Ray**) [V manual]. Or enable caustics in Cycles 3.2+ MNEE (shadow-caustic flags on the light, caster and receiver).
6. Volumes: in 5.0 the default is **unbiased null scattering** with no step-size tuning. If it's slower in simple volumes, switch Render > Volume > **Biased** to get Step Rate back [V].
7. SSS noise: use Christensen-Burley for distant objects.
8. Denoiser blotches/smearing: raise samples (denoisers need about 64+ samples of data), add Albedo/Normal passes, avoid denoising hair at low spp. **Textured transparency** got better in 5.1 [V].

### 2.5 6 GB VRAM survival guide (OOM: "System is out of GPU memory")
Blender's UI, the OS, and Cycles' own overhead (>1 GB) take a large chunk [V tracker comment]. Ordered fixes:
1. **Render from the command line** so the viewport doesn't hold VRAM: `blender -b scene.blend -o //out/frame_#### -f 1` (or `-a` for animation). Single biggest win [K].
2. Set viewport shading to Solid before F12. Close Chrome/Discord/UE, which use VRAM.
3. **Simplify** (Render Properties > Simplify): **Texture Limit 2048 or 1024** for Render. In 5.2+, use the **Texture Resolution %** too. Max Subdivision, Child Particles %, Volume Resolution [V 5.2].
4. **5.2+ Texture Cache**: Performance > **Texture Cache + Auto Generate** writes `.tx` mip-tiled files to `blender_tx/` next to the images, so Cycles only loads needed tiles and mips. "Reduces memory use and startup time", with a small render cost and extra disk. Combine with a smaller Tile Size [V]. CLI: `blender scene.blend --command maketx`. **Best fix for 4K-texture-heavy scenes on 6 GB.**
5. Geometry: use **instances** (GN Instance on Points, Alt+D linked duplicates, collection instances) instead of realized copies. Watch Adaptive Subdivision dicing and the hair `resolution` attribute (in 5.0 EEVEE, hair from 4.5 renders about 15× more geometry) [V]. Decimate background assets.
6. Turn off Persistent Data. Use smaller tile size. Turn off OIDN GPU for the final denoise if borderline (it needs extra GPU memory) [V].
7. Windows/NVIDIA: CUDA/OptiX can spill textures into shared host memory ("out of GPU **and shared host memory**"), which is much slower but works [?: behavior depends on driver/version; don't rely on it].
8. Last resort: render on CPU (32 GB+ RAM laptops do fine). Or use EEVEE, which needs much less memory (5.1 −30–40% texture pool) [V].

### 2.6 EEVEE (4.2+) settings that matter
- **Sampling**: Render 64–256, Viewport 16–64. Jittered shadows need samples.
- **Raytracing** (Render > Raytracing) ON for reflections/GI. Method: **Screen-Trace**; Resolution 1:2 (1:1 for hero). Max roughness about 0.5. **Fast GI Approximation** for diffuse bounce. 5.2 changed Fast GI and SSR energy, so **5.2 can look darker than 5.1**. New **Backface** option (Single Sided reduces leaking) [V].
- **Light probes**: add a **Volume** probe (irradiance) covering interiors and bake it (Object Data > Bake). Add a **Sphere** probe for reflective objects and a **Plane** probe for mirrors/water. Volume probes bake per object and can be rebaked [V].
- **Shadows**: per-light Resolution Limit and **Jitter** for soft shadows. Overblur. Shadow pool size (Render > Performance) 512 MB default; raise to 1 GB if you see "Shadow buffer full" (1.5/2 GB options in 5.2) [V].
- **Bloom**: removed in 4.2. Use Compositor > Glare (type **Bloom** or Fog Glow) and enable the **viewport compositor** (Shading popover > Compositor: Always) [V]. Gaps vs legacy: no Knee, different size mapping (forum) [V devtalk].
- **Volumetrics**: Render > Volumes: Tile Size 4–8 px, Samples 64, Distribution 0.8. World volume now blocks the sun completely; 4.2 migration offers a conversion operator [V].
- **Light Path Intensity** (5.1): a global multiplier for indirect light. Cheap stylization or an exposure-match tool [V].
- Shader compile stalls ("Compiling shaders…", slow Material Preview): Preferences > System > **Max Shader Compilation Subprocesses** (4.2+, Win/Linux) set to about 4–8. 5.1 compiles much faster cold [V].
- 5.3 adds EEVEE panoramic cameras (equirect for skyboxes/360 renders; no DOF/raytracing yet) [V].

### 2.7 HDRI and world
- World > Color: **Environment Texture** (Poly Haven EXR/HDR, 2K–4K is enough for lighting; use 8K+ only if visible as backplate). Texture Coordinate(Generated) → Mapping (rotate **Z** to move the sun) → Environment. Strength 1 = as captured. Adjust Exposure instead [K].
- **Light without showing**: Film > **Transparent**, or Mix Shader with the Light Path **Is Camera Ray** factor so the camera sees a flat color or blurred version while lighting comes from the HDRI [K].
- Blur the background for product shots: plug a Mix with a low-res copy, or use the Is Camera Ray trick with a gradient [K].
- EEVEE automatically extracts a **sun** from the HDRI (World > Settings > Sun threshold) for sharp shadows [V].
- Procedural sky: **Sky Texture (Nishita / "Multiple Scattering" in 5.0)** with a matching Sun lamp. 5.3 EEVEE sun-disc support changes lighting in existing scenes [V]. Physically correct values are very bright, so lower Exposure (about −3 to −5) or Sky strength [?].

### 2.8 Lighting recipes [K unless noted]
Lights: **Area** (Disk/Rect) for almost everything soft. **Spot** for theatrical/god rays. **Sun** for exteriors (Strength ~3–5 W/m² under AgX for a bright day; Angle 0.5° hard, 2–5° soft). Point 4.0+ is a sphere light with radius = softness. Use **Temperature** (4.x lights have a Blackbody/Temperature option; or use a Blackbody node): **5500–6500 K** daylight, **2700–3200 K** tungsten. A warm key against a cool fill/rim is the classic contrast. Light power falls off with distance², so scale scenes correctly.

- **Three-point (character/prop)**: Key = Area 1–2 m, 45° side, 30–45° above, ~1.5–3 m away, 200–1000 W. Fill = opposite side, 2–4× bigger, **¼–½ of key**, or a bounce card. Rim/back = behind and above, aimed at silhouette edges, 1–3× key power, narrow (Spread 30–60° on area lights acts like a grid/honeycomb). Use **light linking** so the rim only hits the hero [V: lights → Object > Shading > Light Linking collection; Cycles 4.0+, EEVEE 4.3+].
- **Product/studio**: **Infinity cove/sweep** (plane with a bent, beveled back edge, Shade Smooth, roughness 0.5–0.8, mid-gray 0.5–0.7). Large top softbox (rect area 2×1 m, Spread 60–90°) plus two strip lights (0.3×2 m) for edge highlights on glossy products. **Reflection cards**: emissive planes or area lights with Object > Visibility > **Ray Visibility Camera OFF** so they appear only in reflections. **Shadow Catcher** (Object > Visibility) for compositing on backgrounds. Khronos PBR Neutral or AgX Base for accurate product colors.
- **Exterior daylight**: Sun + Nishita sky, or an HDRI with the sun removed plus a Sun lamp. Haze with a large volume cube (Principled Volume density **0.001–0.01**, anisotropy 0.3–0.6) for aerial perspective.
- **Interior**: portals in windows, sun through window, practical lights (lamps, 2700 K), EV adjust.
- **Moody/cinematic**: one strong motivated key, negative fill (black cards / low world), volume + spot for **god rays** (volume density 0.01–0.05, anisotropy 0.5–0.8), rim from behind, low-key exposure.
- **Gobos/cookies**: Cycles light nodes (Light > Use Nodes, Image Texture via Texture Coordinate > Normal/Parametric) or a plane with an alpha texture in front of a spot [K].
- **IES** profiles: Cycles IES Texture node in the light's Strength [K].

### 2.9 Volumetrics quick recipes
- Fog in a room: cube enclosing the scene, **Volume Scatter** or Principled Volume density 0.01–0.05, no surface shader. Cycles Light Paths Volume bounces 0–1. EEVEE: enable volumetric shadows/lights per settings [K].
- Clouds/smoke: VDB import (5.x GN grids can generate and edit volumes: Mesh to Density Grid, Advect Grid, SDF Booleans) [V 5.0 GN]. Point Density texture was removed in 5.0; use GN instead [V].
- Cycles 5.0 smoke/fire uses NanoVDB (less memory) [V].

---

## 3. Camera & Composition

### 3.1 Lens and DOF [K]
- Sensor default 36 mm (full frame). Focal-length intent: **14–24 mm** dramatic/architectural interiors (keep verticals straight: camera level + **Shift Y** instead of tilting); **35 mm** environment/storytelling; **50 mm** natural; **85–135 mm** portraits, products and hero props (flattens perspective, removes distortion); **200 mm+** compressed telephoto, faces "flatten".
- Game asset beauty shots/turntables: 50–85 mm, slightly above eye level, 3/4 view.
- **DOF**: Camera > Depth of Field, Focus Object (an empty on the subject) and real **F-stop** (product f/2.8–8, macro needs a high f-number). DOF only looks right when scene scale is real. Aperture Blades 6–8 + Rotation give polygonal bokeh. EEVEE DOF was rewritten in 4.2 [V].
- Camera > Viewport Display > **Composition Guides**: Thirds, Golden, Diagonal, Center. **Ctrl+Alt+Numpad0** snaps the camera to the view. Lock Camera to View (N panel) to navigate through the camera.
- Motion blur: Cycles/EEVEE Shutter 0.5 (180°). EEVEE 4.2 supports shutter curves [V].

### 3.2 Composition heuristics [K]
- Silhouette first: test with a solid/black material and Workbench flat. A strong read at thumbnail size is what matters.
- Frame with negative space and leading lines. Put the subject on thirds and keep the horizon off-center. Use **foreground elements** for depth (out-of-focus leaves, frame edges).
- Value structure: the subject should be the highest contrast spot. Darken edges with a vignette (5.0 compositor has a Vignette asset) [V 5.0 compositor asset shelf].
- Three depth planes: fore / mid / background, with atmospheric falloff (mist pass or volume).
- **Aspect ratios**: 16:9 video, 4:5 social, 2.39:1 cinematic (1920×804), 1:1 ArtStation thumbnail.

### 3.3 Turntables [K]
- Option A: Empty at the origin, camera parented. Keyframe Empty Rotation Z 0 → 360° over 120–240 frames. Graph Editor: select keys → **T → Linear** (or Key > Interpolation Mode > Linear). Make the end frame N−1 to avoid a duplicate frame in loops. Or add Channel > Extrapolation > **Make Cyclic**.
- Option B: rotate the object, with lights fixed (reveals material response). Option C: rotate the HDRI (World Mapping Z) for "lighting turntable" lookdev.
- Use the ArtStation standard: a turntable **plus** a wireframe pass (Workbench/Overlay "Wireframe", or Cycles with the Wireframe node shader on a second view layer).

### 3.4 Render passes, AOVs, compositor
- View Layer > Passes: **Denoising Data**, **Mist** (set World > Mist Pass start/depth), **AO**, **Cryptomatte** (Object/Material/Asset), **Shadow Catcher**, Diffuse/Glossy/Transmission Direct/Indirect/Color, Emission, Environment, **Light Groups** (Cycles 3.2+; assign lights/emissives to groups and relight in comp without re-rendering), **Shader AOVs** (AOV Output node, up to 128 in EEVEE 5.1) [K/V].
- 5.0 renamed passes ("DiffCol"→"Diffuse Color", "IndexMA"→"Material Index", "Z"→"Depth"), so scripts and node setups keyed on old names break [V].
- **Compositor (5.0+)**: the node tree is its own data-block. **Composite node removed**: final output = **Group Output** (first input must be Color). "Use Nodes" removed. Color Balance Lift/Gamma/Gain now operates in linear (looks differ). Bokeh Blur size is in pixels. File Output splits Directory/File Name and appends frame numbers only for animation renders (`####` forces it) [V].
- Useful nodes: **Glare** (Bloom/Fog Glow/Streaks; 5.0 adds a Sun Beams mode and Kernel), **Lens Distortion** (dispersion 0.01 = subtle chromatic aberration), **Denoise**, **Defocus** (Z-based DOF), **Color Balance**, **Curves**, **Hue Correct**, **Convolve** (5.0). 5.0 asset shelf adds Chromatic Aberration, Sensor Noise, Vignette, Split Toning, Unsharp Mask [V].
- Viewport compositor: Shading popover > Compositor = Always / Camera to preview glare and grading live (GPU) [V].
- Output: **OpenEXR Multilayer** (32-bit, DWAA/ZIP) for comp. PNG 16-bit for stills. **Never** encode video directly for important renders: render an image sequence, then encode with ffmpeg or the VSE [K].

---

## 4. Geometry Nodes

### 4.1 Core concepts [K, consistent with manual]
- **Geometry** = components (Mesh, Curves, Point Cloud, Instances, Volume, Grease Pencil 4.3+). Nodes act per component.
- **Fields** (diamond sockets): lazily evaluated functions, evaluated **in the context (domain) of the node they plug into**, such as point, edge, face, face corner, spline, instance or layer. A circle socket is a single value; a diamond with a dot "can be a field". This is the #1 conceptual trap: `Position` read inside Set Position is per vertex, but inside Instance on Points it's per point of the *target*.
- **Attributes**: named per-element data. **Capture Attribute** freezes a field at a point in the tree (before topology changes). **Store Named Attribute** persists it (e.g. for shaders via the Attribute node, or as **Color attributes** exported to UE as vertex color). In shaders, read with the **Attribute node** (Geometry type for named attributes, Instancer type for per-instance values such as random color).
- **Instances**: lightweight references (transform + reference). Keep geometry as instances as long as possible; operations on instances are cheap. **Realize Instances** only when you need per-vertex edits or export. Nested instances have a known render-memory cost (issue #111459) [V].
- **Evaluation**: the modifier stack is evaluated every depsgraph update. Use the **Bake** node (4.1+) or the modifier Bake to freeze heavy results.
- **Self Object**, **Object/Collection Info** (Relative vs Original transform; **Separate Children + Reset Children** for picking random instances from a collection).

### 4.2 Zones
| Zone | Ver | Use |
|---|---|---|
| **Simulation** | 3.6 | State carried frame to frame (growth, particles, erosion). Bake via the Physics/modifier panel. Needs frame playback from the start frame. |
| **Repeat** | 4.0 (shaders 5.0) | Fixed or variable iteration loops: iterative subdivision, L-systems, relaxation. Cycles shader repeat duplicates nodes per iteration (expensive); EEVEE supports dynamic counts [V]. |
| **For Each Element** | 4.3 | Per-element processing (each face/instance/spline separately), such as per-building procedural logic, faster than a repeat-with-index [V]. |
| **Closure** | 5.0 | Pass "a function" (node subgraph) into a group, evaluated by **Evaluate Closure**. Makes node groups generic, e.g. a scatter group that takes a custom per-point closure. Shaders too (texture bombing, blended box mapping) [V]. |
| Bundles | 5.0 (+5.1 get/store item, 5.2 geometry bundles) | Struct-like sockets that pack many values into one noodle; nested via key paths [V]. |
| Lists | 5.2 | Field to List, Get List Item, Filter/Sort List, Combine List (5.3) [V]. |

### 4.3 Recipes (sketches Claude can build)
- **Scatter on surface**: Distribute Points on Faces (**Poisson Disk**, Distance Min for spacing, Density Max, Density Factor from a weight-painted vertex group/attribute or a Noise mask) → Instance on Points (Instance = Collection Info [Separate Children, Reset Children], **Pick Instance** ON, Instance Index = Random Integer) → Rotation: **Align Rotation to Vector** (Normal, Z axis) then **Rotate Rotation** with random Z → Scale: Random Value (Float 0.7–1.3). Mask by slope: dot(Normal, (0,0,1)) > 0.8. Mask by camera: Camera Info (4.5+) or Raycast for frustum/occlusion culling [V 4.5].
- **Array along curve**: Curve → **Resample Curve** (Length = module length) → Instance on Points with Rotation = Align Rotation to Vector (Curve Tangent, X axis) + **Curve Tilt**. Fences, rails, chains (alternate rotation 90° by index%2). For deforming continuous meshes use the Curve modifier, or GN Curve to Mesh with a profile.
- **Procedural building**: Grid/extruded floorplan → Extrude Mesh (floors) → select faces by normal (walls vs roof via dot product) → Scale Elements/Inset for windows → instance modular window/door assets per face with **For Each Element** or Instance on Points at face centers (Mesh to Points on Face domain, rotation from face normal). Randomize via Random Value seeded by `ID` or face index.
- **Curves/cables**: two points → Curve Line → Resample → Set Position with offset × sin(param·π) for sag → Curve to Mesh with Curve Circle profile (radius via Set Curve Radius). Use Fillet Curve for pipes.
- **Rocks/procedural asset**: Ico Sphere → Subdivide → Set Position with Noise·Normal → Voronoi-based flat cuts → Smooth (Blur Attribute). Store a curvature attribute for shader edge wear.
- **Vertex-color masks for UE**: Store Named Attribute (Color, **Face Corner**, Byte Color) e.g. AO/edge/height masks → export FBX with vertex colors → sample in UE materials [K].
- **To UE**: GN output must be realized (or use Object > Apply > **Visual Geometry to Mesh**; 4.5+ **Visual Geometry to Objects** keeps instances as separate objects/collection instances [V]). For foliage scatter, export instance transforms (points with attributes) instead of a realized mesh, or rebuild with UE PCG [K].

### 4.4 Performance [V manual https://docs.blender.org/manual/en/latest/modeling/geometry_nodes/performance.html + K]
- Work on instances, realize late. Use the **Selection** input to limit work. Capture or store once instead of recomputing the same field.
- Profile with the node editor **Timings overlay**. Mute nodes to bisect.
- Expensive: Mesh Boolean (prefer **Manifold** solver, 4.5+ [?]), Proximity, Raycast, high-res Distribute, Realize Instances of millions, Subdivision Surface at high levels.
- Use the Viewer node (Ctrl+Shift+Click) and the Spreadsheet to inspect domains. 5.0 viewer shows single values inline and inspects bundles [V].
- Watch the 5.0 "Random Value produces different large ints" and 4.4 "Normal outputs corner normals" behavior changes when opening old files [V].

---

## 5. Sculpting, Retopo, Animation, Grease Pencil

### 5.1 Sculpting [K + V 4.3]
- Workflow: **block-out** with primitives → join → **Voxel Remesh** (R to set size, Ctrl+R to apply; 4.3 relative voxel size) → primary/secondary forms → **Dyntopo** (detail-driven, triangle soup) *or* **Multires** (on a clean base mesh, for details plus baking) → tertiary details (alphas, cloth folds, pores).
- Key brushes: Draw Sharp, Clay Strips (primary building), Crease, Inflate, Grab/Snake Hook, Smooth (Shift), Mask (M) + **Face Sets** (Ctrl+W for isolating panels), Trim/Box tools for hard surface. 4.3 moved brushes to the **asset shelf** [V].
- Turn on symmetry (X), Dyntopo detail "Constant" for consistent density. Use a MatCap (5.0 reworked with a specular layer [V]) or a cavity overlay to read forms.
- Sculpting is about 8× faster in 4.3, and 16M-poly meshes are workable on a laptop [V].
- **Retopo**: Snapping = Face Project + Shrinkwrap modifier on the retopo mesh, Poly Build tool, or add-ons (RetopoFlow, Quad Remesher [paid], Instant Meshes [free external]). **Quadriflow** (Object Data > Remesh) is built in but basic. **Defer to the `game-retopo` skill** for the game-ready chain (UV, bake, LOD, UE5 FBX).
- Baking from sculpt: Multires bake (Cycles Bake > Multires) supports n-gons and vector displacement in 5.0 [V], or the standard selected-to-active bake with cage/extrusion.

### 5.2 Animation craft [K + V 4.4/5.0]
- **Graph Editor**: Bezier default. T = interpolation (Constant for blocking, Bezier for splining, Linear for mechanical/turntables), V = handle type (Auto Clamped default; Vector for sharp; Free/Aligned for hand-tuning), Ctrl+E easing. **Shift+E / Channel > Extrapolation > Make Cyclic** for loops (in place of the Cycles modifier). Normalize view (to compare curves). Use the Graph Editor **Key > Blend / Smooth** operators (Ease, Blend to Neighbor, Breakdown, Blend to Default, Butterworth smooth; added 3.5–4.x) for curve cleanup [K; exact menu location varies by version [?]].
- Workflow: **block in Constant (stepped)** → key poses (contact, extremes, breakdowns) → spline → polish spacing in the Graph Editor → offset overlap (shift child bone curves 1–3 frames) → add **motion paths** (Object/Pose > Motion Paths) to check arcs.
- 12 principles as checks: arcs, slow-in/slow-out (spacing), anticipation, follow-through/overlap, squash/stretch (preserve volume), timing, exaggeration, staging (silhouette from the camera), appeal.
- **Slotted Actions** (4.4+): one Action can hold object, shape-key and material animation in slots. Old files get a "Legacy Slot" [V]. **NLA**: push down actions as strips for clip libraries. For **UE FBX export**: one action per clip, NLA strips or "All Actions" export, and turn off "Force Start/End Keying" carefully [K].
- 5.0: Copy Global Transform is built in (properties moved to `scene.tool_settings`). Shape keys UI overhaul. New **Geometry Attribute constraint** [V].
- Drivers and GN Bone Info (5.1) enable procedural secondary motion [V].

### 5.3 Grease Pencil v3 (4.3+) [V + K]
- Complete rewrite: **layer groups**, GN support (GP = layers → curves), better eraser, gradients. **No backward compatibility**: GP saved in 4.3+ can't be used in 4.2 [V].
- 4.5 GN adds Set Grease Pencil Depth/Color/Softness [V]. 5.3 disables "Frame Duration" (end frames become regular frames + empty drawing) [V]. 5.3 adds new GP input nodes [V].
- Uses: 2D animation, storyboards and **paintover notes on 3D** (annotate the camera view), and **Line Art** modifier for outlines from 3D (Collection/Object source, crease angle, intersection lines; needs Line Art on a GP object, CPU-heavy on big scenes).

---

## 6. Creative heuristics: pro vs amateur

### 6.1 Realism checklist (in priority order) [K + https://www.willgibbons.com/realistic-rendering/ , Packt "3D Environment Design with Blender" ch.1]
1. **Real-world scale** (Unit Scale 1, meters). Apply scale. It affects DOF, SSS, volumes, light falloff and procedural scale.
2. **No perfectly sharp edges**: Bevel modifier (Width 1–3 mm on props, Segments 2–3, **Harden Normals** + Weighted Normal modifier for hard surface). Or the Cycles Bevel shader node for renders only. Highlights catching edges is what sells scale.
3. **Roughness variation**: the biggest material win. Grunge/smudge/fingerprint maps, mixed at low contrast (±0.1–0.2) into roughness.
4. **Imperfections**: color variation (Noise ±5–10% value/hue), edge wear, dust on top-facing surfaces (Normal Z mask + Sheen or a lighter rough layer), dirt in crevices (AO), subtle bump.
5. **Lighting with contrast and direction**: avoid flat world-only lighting. One dominant key, shadows with a soft gradient, and bounce. Keep the value range wide (true darks and bright speculars).
6. **Albedo sanity**: no pure white (≤0.9) and no pure black (≥0.02). Over-saturated base colors look CG under AgX/Filmic (AgX desaturates highlights only, not mid-tones).
7. **Composition and camera**: realistic focal length, slight DOF, camera at plausible human height (1.5–1.7 m), slight tilt avoided for archviz.
8. **Density of detail/clutter**: real places are messy. Use scattered small props and decals.
9. **Post**: subtle vignette, a tiny chromatic aberration (Lens Distortion dispersion ~0.005–0.01), film grain/sensor noise (5.0 asset), and Glare for bright emitters. Keep it subtle.
10. **Reference**: always gather photo reference (PureRef). Match the value and color of the reference, not memory.

### 6.2 Common "amateur tells" [K]
Default gray world lighting; uniform roughness; 100% saturated colors; missing bevels; floating objects (no contact shadow; check with AO or a low area light); objects at the wrong scale; tiny HDRI as background at low resolution (blurry backplate); fireflies or denoise smear; Standard view transform blowing out lights in photoreal scenes; perfectly symmetrical, untouched procedural noise; 18 mm lens on a product.

### 6.3 Stylized / NPR
- **Toon (EEVEE)**: Diffuse BSDF (or Principled) → **Shader to RGB** → Color Ramp (**Constant** interpolation, 2–3 bands) → Mix with base color (Multiply) → Material Output (a color plugs directly into Surface as emission-like). Add rim: Layer Weight (Facing, blend 0.2–0.4) → Constant ramp → Add. Specular blob: Glossy BSDF → Shader to RGB → ramp.
  - Shader to RGB is **EEVEE-only** (not Cycles) [V manual]. It breaks EEVEE's deferred path for that material and has limitations with light probe planes (fixed in 5.2) and transparency (5.1 evaluates transparency) [V].
  - **5.3: Material Lighting nodes** (Light Accumulation / Light Info / Light Evaluation / Shadow Raycast / Light-space transforms) give per-light custom shading. This is the modern way to do proper multi-light toon, per-light ramps, and custom shadows. Prefer it over Shader to RGB on 5.3+ [V]. Design background: https://projects.blender.org/blender/blender/issues/120403
  - Use the **Standard** view transform (or AgX with care) so ramp colors stay exactly as authored.
- **Outlines**: (a) **inverted hull**: Solidify modifier (Thickness −0.01 to −0.03, Flip Normals, Material Offset to a black emission material with **Backface Culling** ON). Cheap, works in both engines and in game engines (matches the UE technique). (b) **Line Art** GP modifier for clean vector lines. (c) **Freestyle** (Cycles/EEVEE, CPU, slow but high quality). (d) Compositor edge detection on Normal/Depth passes (Filter Sobel/Kirsch). (e) 5.1 **Raycast** shader node for screen-space line effects [V].
- Painterly: Voronoi-distorted normals, brush-stroke textures, Ian Hubert / Polyfjord-style "flat projection + emission" tricks. Grease Pencil over 3D for hand-drawn accents.
- Hand-painted game look: Emission-only or Standard-view Diffuse, baked lighting (bake Combined/Diffuse to texture). Matches UE Unlit materials.

### 6.4 Creator/learning references (for further study) [K]
- Blender Guru (Andrew Price): photorealism fundamentals, donut series, "Render Faster" videos. https://www.youtube.com/@blenderguru
- Default Cube / CGMatter (same creator family [?]): node tricks, GN deep-dives (CGMatter is famous for short, punchy node hacks). https://www.youtube.com/@CGMatter
- Erindale: GN fundamentals and advanced (fields, zones, procedural modelling). https://www.youtube.com/@Erindale
- Entagma: GN and procedural/math-driven setups (Houdini-minded). https://entagma.com
- Ducky 3D: motion graphics, EEVEE/Cycles abstract looks, quick shaders. https://www.youtube.com/@TheDucky3D
- Polyfjord: creative VFX, camera tracking, photoreal shortcuts. https://www.youtube.com/@Polyfjord
- Ian Hubert: "Lazy Tutorials", photo-textured kitbash worldbuilding. https://www.youtube.com/@IanHubert2
- Blender Studio (films + training: Wing It, Charge, Gold, Singularity production logs): https://studio.blender.org . Shading/rendering of Wing It: https://studio.blender.org/blog/shading-and-rendering-of-wing-it
- Official dev blog (design rationale): https://code.blender.org . Bundles & closures: https://code.blender.org/2025/08/bundles-and-closures/

---

## 7. Gotchas & known issues (with links)

| # | Gotcha | Fix / note | Source |
|---|---|---|---|
| 1 | Data maps left as sRGB | Roughness/Metal/Normal/Height/AO/ORM = **Non-Color** | [K] |
| 2 | DirectX normal maps from UE/Substance | Invert green (1−G) | [K] |
| 3 | Cycles renders on CPU | Prefs > System > OptiX + tick GPU **and** Render > Device = GPU Compute | https://docs.blender.org/manual/en/latest/render/cycles/gpu_rendering.html [V] |
| 4 | AgX looks washed out | Look "Punchy"/contrast looks; Khronos PBR Neutral for products; Standard for NPR | https://blenderartists.org/t/agx-changes-hue/1527123 [V] |
| 5 | Old file opens with Filmic, new file has AgX → mismatch | AgX is default only in new files [V] | /4.0/color_management/ |
| 6 | EEVEE Next: bloom gone, soft shadows hard, contact shadows gone | Glare node (Bloom) + viewport compositor; per-light Jitter; lower Resolution Limit | /4.2/eevee_migration/ [V] |
| 7 | EEVEE light leaking / missing GI off-screen | Bake Volume probe, add Sphere/Plane probes, enable Raytracing; 5.2 Backface option | /4.2/eevee/, /5.2/eevee/ [V] |
| 8 | Scenes **darker in 5.2 EEVEE** than 5.1; Fast GI looks different | SSR energy-conservation fix; retune exposure/thickness | /5.2/eevee/ [V] |
| 9 | 5.3 Sky Texture sun disc → changed EEVEE lighting | Disable Sun Disc to restore the old look | /5.3/eevee/ [V] |
| 10 | Material Preview slow / "Compiling shaders" | Max Shader Compilation Subprocesses (4.2+); upgrade to 5.1+ (faster cold compile); warm-cache times got slightly worse in 5.1 | /5.1/eevee/ [V] |
| 11 | Shadow terminator (faceted shading on low-poly smooth meshes in Cycles) | Object > Shading > **Shadow Terminator Geometry Offset** (default 0.1; raise to 0.2–0.5) or Shading Offset; add geometry/subdivide; softer light. Geometry offset can artifact with translucency | https://developer.blender.org/T68920 , https://developer.blender.org/T93418 [V] |
| 12 | Viewport ≠ render | Different sample counts, Simplify viewport vs render values, modifier "show in viewport/render" toggles, Material Preview uses EEVEE with an HDRI not your world, viewport denoiser differs | [K] |
| 13 | Denoiser smears texture detail / blotches in animation | Albedo+Normal passes, more samples, Prefilter Accurate; 5.1 transparency improvement | /5.1/cycles/ [V] |
| 14 | OOM on 6 GB | §2.5 (CLI render, Simplify texture limit, 5.2 texture cache, instances) | /5.2/cycles/ [V] |
| 15 | Hair from 4.5 explodes in 5.0 EEVEE (15× geometry) | Lower the `resolution` curve attribute | /5.0/eevee/ [V] |
| 16 | 5.0 volumes look/perform differently | Render > Volume > Biased restores the old method | /5.0/cycles/ [V] |
| 17 | 5.0 Voronoi noise pattern changed → procedural materials shift | Re-tune or keep 4.5 for legacy projects | /5.0/rendering/ [V] |
| 18 | 5.0 compositor: Composite node gone, Color Balance linear, pass names renamed | Group Output; re-grade; update node/script references | /5.0/compositor/ [V] |
| 19 | 5.0 Normal Map + displacement changed | 5.1 adds an undisplaced/displaced option | /5.0/cycles/, /5.1/cycles/ [V] |
| 20 | Scripts using `BLENDER_EEVEE_NEXT` | Use `BLENDER_EEVEE` in 5.0+ (4.2–4.5 still need `_NEXT`) | /5.0/eevee/ [V] |
| 21 | Grease Pencil 4.3+ files unusable in 4.2 | No backward compatibility | cgchannel 4.3 [V] |
| 22 | Node Wrangler shortcuts missing | Enable the add-on (bundled but off) | manual add-ons [V] |
| 23 | Emissive-mesh light linking in EEVEE | Manual says emissive-mesh linking is Cycles-only; light/shadow linking for lamps works in EEVEE 4.3+ | https://docs.blender.org/manual/en/latest/render/lights/light_linking.html [V] |
| 24 | Vulkan default (5.3) causing viewport bugs on some drivers | Switch backend to OpenGL in Preferences | /5.3/eevee/ [V/K] |
| 25 | 5.2 SSS files look different | Auto "Random Walk (Legacy)"; switching to new Random Walk changes the look | /5.2/cycles/ [V] |
| 26 | Unapplied scale breaks bevel, SSS, procedural textures and displacement | Ctrl+A > Scale | [K] |
| 27 | Alpha in EEVEE: no "Alpha Clip" | Math Greater Than → Alpha; Render Method Dithered | /4.2/eevee_migration/ [V] |
| 28 | Shader to RGB in Cycles renders nothing useful | EEVEE-only | manual [V] |
| 29 | 5.2 OptiX needs NVIDIA driver ≥575; DLSS viewport denoiser (5.3) needs ≥620 | Update drivers from nvidia.com | /5.2/cycles/, /5.3/cycles/ [V] |
| 30 | GN 4.4 Normal node change; 5.0 Random Value int change; 5.1 node tools must be re-saved | Check legacy toggles / re-save | /4.4/, /5.0/, /5.1/ GN notes [V] |

---

## 8. Quick "default good" starting setups (for Claude to apply)

**Photoreal still, Cycles, RTX 3060 6 GB**
```
Render Engine: Cycles | Device: GPU Compute (OptiX enabled in Prefs)
Noise Threshold 0.01 | Max Samples 1024 | Denoise OIDN (Albedo+Normal, Accurate, GPU)
Light Paths: Total 8, Diffuse 3, Glossy 4, Transmission 8, Volume 1, Transparent 12
Clamp Direct 0 / Indirect 5 | Filter Glossy 0.5 | Caustics off
Color Mgmt: AgX, Look "Medium High Contrast" (or Punchy), Exposure as needed
Simplify (render): Texture Limit 2048 if VRAM tight | 5.2+: Texture Cache + Auto Generate
Render via: blender -b file.blend -o //renders/img_#### -f 1
```
**EEVEE look-dev / animation**
```
Samples 64 (viewport 16) | Raytracing ON, Screen-Trace, 1:2 res, Fast GI ON
Lights: Jitter ON for key light, Resolution Limit ~0.001–0.005 [?]
Bake Volume probe after layout | Compositor Glare (Bloom) + viewport compositor Always
Color Mgmt: AgX (realistic) / ACES 1.3 (UE-like preview, 5.0+) / Standard (toon)
```
**Python identifiers that changed** (for script-writing Claude): engine `BLENDER_EEVEE` (5.0+) vs `BLENDER_EEVEE_NEXT` (4.2–4.5); `scene.view_settings.view_transform = 'AgX'` and `.look = 'AgX - Punchy'` (exact look string format **[?]: verify with `bpy.types.ColorManagedViewSettings` enum at runtime**); compositor in 5.0 uses `scene.compositing_node_group` (the node tree data-block) rather than `scene.node_tree` **[?: verify against the 5.0 Python API notes]**; Principled sockets in 4.0+ are named "Specular IOR Level", "Coat Weight", "Sheen Weight", "Emission Color", "Subsurface Weight", "Transmission Weight" [K]. Always look sockets up by name defensively, e.g. `node.inputs.get("Specular IOR Level") or node.inputs.get("Specular")`.

---

### Primary sources index
- Release notes root: https://developer.blender.org/docs/release_notes/ (4.0 … 5.3 subpages: /cycles/, /eevee/, /rendering/, /geometry_nodes/, /compositor/, /color_management/, /animation_rigging/)
- EEVEE migration: https://developer.blender.org/docs/release_notes/4.2/eevee_migration/
- Manual: Principled BSDF https://docs.blender.org/manual/en/latest/render/shader_nodes/shader/principled.html ; Reducing noise https://docs.blender.org/manual/en/latest/render/cycles/optimizations/reducing_noise.html ; GPU https://docs.blender.org/manual/en/latest/render/cycles/gpu_rendering.html ; Light linking https://docs.blender.org/manual/en/latest/render/lights/light_linking.html ; GN performance https://docs.blender.org/manual/en/latest/modeling/geometry_nodes/performance.html
- Bundles & closures blog: https://code.blender.org/2025/08/bundles-and-closures/ ; Sculpt refactor: https://code.blender.org/2024/11/this-summers-sculpt-mode-refactor/
- PBR Neutral discussion: https://devtalk.blender.org/t/adding-pbr-neutral-tone-mapper/33602 ; EEVEE-Next feedback thread: https://devtalk.blender.org/t/blender-4-2-eevee-next-feedback/31813
- Shadow terminator: https://developer.blender.org/T68920 ; Nested instance memory: https://projects.blender.org/blender/blender/issues/111459
- 5.1 overview: https://www.cgchannel.com/2026/03/discover-5-key-features-in-blender-5-1 ; 5.2 LTS: https://www.blender.org/releases/5-2/
