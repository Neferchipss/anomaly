# Tool pickups (grapple, volley gun, satchel)
Used by: #860

## References
| Source | Where | What we took |
|---|---|---|
| Valve, Team Fortress 2 (stylised) | Illustrative Rendering in TF2, https://www.advances.realtimerendering.com/s2007/Mitchell-IllustrativeRenderingInTF2(Siggraph07%20Course%20Notes).pdf | Every class and weapon is designed to a unique outline first, checked without interior detail |
| Valve, Stylization With A Purpose (GDC 2008) | https://cdn.steamstatic.com/apps/valve/2008/GDC2008_StylizationWithAPurpose_TF2.pdf | Solve identity in silhouette before adding detail; big shapes over small ones |
| TF2 vs Overwatch readability | https://medium.com/@xavierck/character-readability-in-team-fortress-2-and-overwatch-68c41d454465 | Silhouette reads first, value contrast second |

## In our style
- One silhouette idea per tool, readable as flat black: grapple = open case with an upright three-prong **hook** over a **winch drum**; volley = **A-frame rack** holding a **triple barrel** gun at a slant; satchel = squat **crate** with **round-topped charges** and a looped **fuse/strap** above the rim.
- Value contrast second: dark metal on light crate wood, rust accents. No amber, cyan, red or acid green (reserved).
- Flat palette swatches, comic shader, ink hull; parts at least 2 cm thick so ink does not swallow them.

## Checklist
- [ ] The three silhouettes differ from the front and from the side (they spin)
- [ ] Reads at 15 m in game
- [ ] One surface, at most 3,000 tris each
