# How do fast arena FPS games structure combat rules, resource loops, parry, grapple, blast-jumping, and Rage modes?

Task: #106 · Council: D-002 · Date: 2026-12-07

Facts and options only (council research, so no recommendation). The full write-up lives with the decision:
[design/decisions/D-002-combat-rules/research.md](../../design/decisions/D-002-combat-rules/research.md).

## Key takeaways for future combat / systems tasks
- **Parry anti-spam & feel:** Sekiro uses a 12-frame (0.20 s at 60 fps) clean deflect window that shrinks `12 → 7 → 4 → 0` frames on rapid spam and resets immediately on a clean deflect or after 30 frames (0.50 s) idle. Ultrakill's Feedbacker adds 3 mercy frames on incoming projectiles and uses shared arm exhaustion rather than hard animation locks.
- **Grapple & blast-jumping trade-offs:** Sekiro keeps the player vulnerable mid-grapple and gates usage by anchor placement rather than a long cooldown; Ultrakill's Whiplash taxes live-enemy grapples with up to 50 Hard Damage while leaving lifeless hookpoints free; Valorant's Raze removes satchel self-damage so ammo/charges alone gate explosive mobility.
- **Rage / super-mode hoarding:** Monolithic 100%-only bars encourage "Too Awesome to Use" hoarding; games counter this via segmented meters (Forgive Me Father 2's 4 × 25% Madness segments, Devil Trigger), fast combat recharge (DOOM Eternal's 2-action Sentinel Hammer / Blood Punch), or decay with a safety floor.
- **Weapon switching:** Titanfall 2's staged reloads preserve reload progress across swaps/movement; Ultrakill uses a 4-tier Weapon Freshness multiplier (`1.5× / 1.0× / 0.5× / 0.0×`) instead of ammo scarcity; DOOM Eternal's tight ammo caps + animation-cancel quick-switching highlight the trade-off between forced rotation and exploit-driven DPS.

## Source access notes (for the next research task)
- **Readable / reliable canonical pages:** `gamedeveloper.com` design articles, `ultrakill.wiki.gg`, `wiki.teamfortress.com`, `sekiroshadowsdietwice.wiki.fextralife.com`, `doom.fandom.com`, `titanfall.fandom.com`, `en.wikipedia.org`, and `tvtropes.org`.
- **Sparse numerical coverage:** `ghostrunner.fandom.com` has no standalone mechanic pages for parry/grapple/Sensory Boost (covered on overview pages and Wikipedia); Forgive Me Father 2 has no complete numerical wiki for Madness decay or weapon DPS (rely on Steam guides, store page, and reviews).
- **Same blockers as #32:** `doomwiki.org` (403) and `steamcommunity.com` rate-limiting (429) still restrict automated scraping; use `doom.fandom.com` + `gamedeveloper.com` as readable stand-ins.
