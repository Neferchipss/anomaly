# How do short action shooters let the player upgrade their tools without breaking difficulty or pillars?

Task: #286 · Council: D-005 · Date: 2026-12-08

Facts and options only (council Stage 2 research, so no recommendation). The full write-up with verified starting sources, compact-shooter benchmarks, economy/spend/topology options, what to steal vs. avoid, and `DESIGN.md`/`BALANCE.md` tension checks lives with the decision:
[design/decisions/D-005-skill-tree/research.md](../../design/decisions/D-005-skill-tree/research.md).

## Key takeaways indexed for future systems / UI / balance tasks
- **Starting-source correction (*Forgive Me Father 2*):** *FMF1* used traditional class-based branching skill trees; *FMF2* **replaced** the skill tree with an Asylum hub, 2 currencies (Madness + Weapon Tokens), and a 3-slot **Dark Tome** loadout whose pages are gated behind collectibles/achievements (praised for slot-capped build discipline, criticised for scavenger-hunt pacing breaks and feeling handcuffed).
- **Compact ~20-minute upgrade cadence:** *Hades* (~20–35 min run, 2 guaranteed weapon-rewriting Daedalus Hammers + Mirror mutually exclusive red/green toggles) is the closest runtime match to Anomaly's ~20-minute 6–10 node first run; *DOOM Eternal* demonstrates verb-expanding upgrades and swappable Runes while warning against 5-currency bloat and mandatory QoL tax nodes (*Air Control*); *Ultrakill* shows horizontal mechanical expansion without vertical stat scaling; *Ghostrunner 1* shows self-balancing counterweights (empty grid slots speed up Focus regen).
- **FPS Shots-to-Kill (STK) breakpoints & `BALANCE.md` ceiling:** Flat `+5–10%` damage nodes create invisible dead zones or sudden STK cliffs — especially in Anomaly where Pistol WP (`75`) already 1-shots Claws (`60 HP`) and Pouncers (`40 HP`), and `BALANCE.md` caps every single node at **≤ 25% TTK change**. Verb-triggered payoffs, handling/tempo shifts, and cross-mechanic synergies preserve crisp shooter math.
- **Economy, spend cadence & controller UX:** Purely performance-gated points create a rich-get-richer snowball; separating guaranteed arena-clear baselines from bounded mastery/D-006 bonuses keeps the difficulty curve predictable. Deterministic column/grid focus navigation outperforms thumbstick virtual cursors on gamepads (`swarm/lanes/ui.md`).
- **Existing hooks to watch:** D-003 Proposal C placed 3 `UpgradeTerminal` stubs (`C2B`, `C4B`, `C5B`); staggered story unlocks (L1 Gun/Rage → L2 Grapple → L3 Volley/Satchel) mean early tiers must avoid dead picks on unowned tools; D-006 (Fun Layer) must feed D-005's single currency.

## Source access notes (for the next research task)
- Grounded `search_web` reliably verified all four starting sources plus *Ghostrunner 1/2*, *Turbo Overkill*, *Shadow Warrior 3*, *Sekiro*, and *Roboquest*, returning `vertexaisearch.cloud.google.com/grounding-api-redirect/...` URLs resolving to the cited domains.
- Always fact-check sequel assumptions in starting sources: *FMF1* vs. *FMF2* progression systems are frequently conflated in informal discussions, so verifying sequel changes explicitly prevents proposals from citing the wrong game's tree.
