# Image generation (Nano Banana via Antigravity)

Workers running in Antigravity (`agy`, the Gemini workers) have a `generate_image` tool (Nano Banana). Claude Code workers don't. Tasks that need it carry the label **`tool:imagegen`**; only workers whose agent lists `imagegen` under `capabilities` in `swarm/runner.json` can claim them.
Verified: tool present in `agy` 2026-12-07. Quality and style control: _not yet tested; the first imagegen task records what works here._

## What it's for
| Use | Output goes to | Tier |
|---|---|---|
| **Concept art** for a design the council already chose (e.g. the two AI-made enemies after D-001) | `art-src/generated/concept/<name>/` | judgment (Neon): picking the best of many is a taste call |
| **Reference sheets for modelling**: front/side/back turnarounds, close-ups of parts, so an art task can match them with `reference-inspector` | `art-src/generated/refs/<asset>/` | execution if the task gives the exact views and design |
| **Hand-painted textures and decals** in the art-bible style: graffiti, signage, posters, grime, comic-style trims | `art-src/generated/textures/` → processed into `game/art/` | execution with an exact spec |
| **UI art**: icons, the Rage-bar frame, menu backgrounds, button art | `art-src/generated/ui/` → `game/ui/` | execution with an exact spec |
| **Style frames** for the art bible (how a zone should look), proposed to Nefer | `art-src/generated/style/` | judgment |

## Rules
1. **Never as proof.** A generated image is not a capture of the game. Proof images are always real captures (`proof-capture.md`). Using a generated image as proof is a faked proof (`swarm/GROWTH.md` S1).
2. **Not in council proposals.** Only some seated agents can generate images, and pictures sway votes. Proposals are text; concept art comes **after** the vote, as `tool:imagegen` tasks visualising the winner.
3. **Every image keeps its recipe.** Next to `name.png`, a `name.prompt.md` with: the full prompt, the model, the date, which reference images were attached, and what was picked and why if several were generated. Reproducible, and the art bible can learn from what worked.
4. **Art bible first.** The prompt quotes the art bible's look (FMF2-style comic rendering: ink outlines, flat lighting bands, halftone) and its palette for the zone. Attach the matching `design/refs/concept/` image as a reference whenever the asset has one, so our own designs stay ours.
5. **Generate several, keep one.** Make 3–4 variants per request, pick against the reference with reason, delete the rest (don't commit unused images; they're Git LFS weight).
6. **Ours, not someone else's.** Never prompt with another game's, artist's or studio's name or characters ("in the style of Forgive Me Father" is out: describe the qualities instead). The repo is public.
7. **Credits.** Add one line per generated asset family to `CREDITS.md`: "AI-generated (Nano Banana via Antigravity), prompts in art-src/generated/…".
8. Images are large: commit through Git LFS (`*.png` is tracked).

## For the orchestrator
- Splitting: a concept task (judgment, `tool:imagegen`) → a reference-sheet task (execution, `tool:imagegen`) → a modelling task that matches the sheet (`reference-inspector`, any worker with Blender).
- Count imagegen usage like any other: it draws on the Antigravity account's limits (`agy usage`).
