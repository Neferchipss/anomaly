# Speedrun timer (run clock and per-arena splits)
Used by: #482

## References
From search results about published pages; the pages were not read in full and no footage was watched or measured.

| Game / tool | Where | What we take |
|---|---|---|
| Celeste | [leaderboard overlay rules](https://www.speedrun.com/sv-SE/celeste/news/26mywg67) | The in-game timer sits in a corner (top-left). Runners may cover it with an external timer that shows hundredths. |
| LiveSplit | [Splits component](https://livesplit.org/components/) | Splits show the run time at each segment and how far ahead or behind the personal best you are. |
| Neon White | [developer interview](https://www.vice.com/en/article/neon-whites-developers-being-too-good-at-their-own-game-caused-real-problems) | Show only information that helps the player at that moment. |

## In our style
- Corner clock → off by default, `mm:ss.cc`, top-right, 70% opacity so it stays behind combat reads.
- Split list → one line (`A1 01:12.40`) under the clock for 2 s, so the corner stays small during a fight.
- Timer text → the HUD's cream label with ink outline; pink for the split line.

## Checklist (a PR passes when all are true)
- [ ] Hidden when the option is off.
- [ ] Hundredths shown; pauses with the game; final time equals the LEVEL CLEAR card.
- [ ] A split appears on each arena clear and goes away after 2 s.

## Not done
- No ahead/behind comparison with a best run.
