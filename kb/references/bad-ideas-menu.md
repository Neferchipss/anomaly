# Bad Ideas: a cheat-or-modifier menu done well (#658)

Found by web search on 2026-12-10 (search result summaries only; pages not read in full, no timestamps). Re-open before leaning on a detail. Third-party images are not kept.

| Game | Source | What we take |
|---|---|---|
| Celeste, Assist Mode | https://gameaccessibilityguidelines.com/celeste-assist-mode , https://www.vice.com/en/article/celeste-difficulty-assist-mode | Each option is its own toggle, so one change leaves every other rule alone. The text is non-judgmental ("modify the game's rules to fit your specific needs"; the designer dropped the name "Cheat Mode" as judgmental). Ours: Bad Ideas are single toggles, described plainly, and disable nothing (no lost points, Marks or badges). |
| Hades, Pact of Punishment | https://www.rpgsite.net/feature/10287-hades-pact-of-punishment-heat-modifiers-and-how-to-maximize-your-rewards | A modifier menu that unlocks after you have finished the game once and is framed inside the fiction. Ours: Bad Ideas unlock from hidden Contraband and only apply on levels already beaten (`BadIdeas.can_use`). Hades attaches rewards to the modifiers (Heat); ours deliberately attach none for the Looks class. |

Not found: a UI-layout breakdown of either menu. The selection screen is a later task; this one only exposes `set_active`.

## Badge marks on a level card (#1071)

Searched 2026-12-11 (search summaries only). Neon White: the search found that its Ace medals are earned per level and gate Level Rush (https://gameranx.com/features/id/321492/article/neon-white-how-to-unlock-level-rush-mode/), but no source describing the exact mark on the level select card, so its layout is not confirmed here. Hades Pact of Punishment (source above) ties the Heat you chose to the run, shown as a number.
What we take: a badge is a small mark plus the idea's name, shown only when earned, after the point pip, in the card's ink style (`◆ Paper Skin`). It never changes points. Not confirmed: how either game draws its mark.
