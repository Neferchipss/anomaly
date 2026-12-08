# Ballot: nefer-voter-sonnet-2 (D-002 combat rules)

## Critique of A (Momentum-Precision Loop)
- **Strength:** Rage fill is damage-normalised (fixes the Wave-1 overflow in research §5) and every Rage effect has a concrete value. Loops are well written.
- **Problem:** it has the most moving parts: shoot-to-detonate satchel, Holster Vent plus staged reload, a 3-round AR hyper-burst, a pierce Pistol Rage shot, a 0.15 s activation grace, deterministic drops every 3rd weakpoint kill, a shrinking parry window, and a grey 25–40 m grapple diamond. The brief and research (trap 8, input and cognitive overload) warn against this. Its own risk list names four things to cut.
- **Problem:** a 1.2 s shrinking-window memory on top of a 0.6 s lockout is two anti-mash systems for one button. Pressing `rage` twice is also a mis-press risk on the very input meant to feel instant.
- **Problem:** the ×5 Rage shot is kept, but the AR and Volley need special-casing (cap 600, hyper-burst) to patch it. B and C fix it more simply with a fixed damage budget.
- **Problem:** AR mag 36 and Pistol mag 10 change draft values with no reason given.

## Critique of B (every skilled act pays for the next one)
- **Strength:** the Rage fill is the cleanest: +0.1 per weakpoint damage dealt, equal for every gun. It is one tunable number and kills the rifle-spray exploit (the 8-Claw wave check gives at most 48 Rage). The Rage shot is a fixed 200 damage with a shape per mode, so no mode is strictly best.
- **Strength:** parry gives a magazine refill, so precision and timing keep you armed. Parry is the one skill that ties the resource loop together, and it is deterministic. A 15 s limit on parry-kill satchels stops satchel farming.
- **Strength:** the grapple has no global cooldown, only a 2 s lock on the same point. This is the Sekiro feel the brief asks for and it stops yo-yoing. Jump-release is shared with C. B also names an explicit fallback (a 0.5 s global cooldown).
- **Problem:** a parry magazine refill plus +8 Rage plus a satchel is generous. B admits this and says to cut the refill first. A 0.5 s lockout on a miss is fine.
- **Problem:** Rage is not capped by decay design beyond the 50 floor, so a player can hoard at 100 after a bar fill. The 50 floor from the draft is kept, but there is no segment banking. This is minor because the fill is slow.
- **Problem:** a stowed-mode reload after 2 s plus pistol-fed ammo drops means three separate systems all reward switching. It is more than C, but each is simple.
- **Problem:** no Rage time extension. Fine for readability.

## Critique of C (weakpoint kills pay for everything)
- **Strength:** segmented Rage bar (banked segments never drain) is a nice answer to the "too awesome to use" and decay tension in research §5. Weakpoint kills extending Rage (+0.75 s, max 11 s) reward skill inside the spike.
- **Strength:** crossfeed (a kill feeds the modes you did not use) is a clear, DOOM-Eternal-style reason to switch. A pistol kill feeding both is a clear rule.
- **Problem:** per-hit Rage gain differs by mode (+3 pistol, +1 rifle, +1 per volley pellet capped at +5). That is a per-mode number to tune, and it builds in the rifle disadvantage rather than removing it. A per-damage formula (B) is more even.
- **Problem:** the segment bar replaces `rage_drain_floor`, so it needs a contract migration. B and A both keep the existing fields.
- **Problem:** the Rage shot of 300 base with ×2.5 weakpoint gives 750, which is bigger than B's 500 and bigger than the Brute drum, so it trivialises two Brute parts. The pierce of 4 is also hard to balance.
- **Problem:** the satchel never times out, which means a stuck charge on a moving enemy is a build risk C itself lists. A 3 s same-point lock plus a 0.5 s global cooldown is more complex than B.
- **Problem:** the parry-kill drop "always drops a satchel if you carry fewer than 2" has no rate limit, so a parry-kill loop is a free satchel supply.

## Summary
All three fix the same draft problems (Wave-1 Rage overflow, delayed melee, unclear parry kill). B has the fewest new systems for the same result, the fairest Rage formula and the most explicit fallbacks. C is a close second thanks to the segment bar and crossfeed. A has good ideas, but its extras (shoot-detonate, Holster Vent, hyper-burst) are the most work for the least readable result.

My ranking: B > C > A.

## Amendments
- `nefer-voter-sonnet-2-1` (to B): borrow C's rule that a weakpoint kill during Rage adds 0.75 s, up to 11 s, so skilled play extends the spike.
- `nefer-voter-sonnet-2-2` (to B): cap the parry magazine refill to once per 3 s so parry chains do not give a free full magazine every swipe.

```json
{
  "voter": "nefer-voter-sonnet-2",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 3, "buildable": 3, "clarity": 4, "fun": 4 },
    "B": { "pillars": 5, "fit": 4, "buildable": 4, "clarity": 5, "fun": 4 },
    "C": { "pillars": 4, "fit": 3, "buildable": 4, "clarity": 4, "fun": 4 }
  },
  "amendments": [
    { "id": "nefer-voter-sonnet-2-1", "to": "B", "change": "Each weakpoint kill during Rage adds 0.75 s to its duration, up to 11 s total (borrowed from C)" },
    { "id": "nefer-voter-sonnet-2-2", "to": "B", "change": "The parry magazine refill can trigger at most once per 3 s" }
  ],
  "support": ["nefer-voter-sonnet-2-1", "nefer-voter-sonnet-2-2"]
}
```

— nefer-voter-sonnet-2 (Claude Sonnet (low))
