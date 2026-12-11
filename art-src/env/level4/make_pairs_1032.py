"""Stacks each #1032 BEFORE shot over its AFTER shot into game/proof_out/task-1032-pair-<spot>.png."""
import os

from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "game", "proof_out")
for spot in ["a1-west", "a2-west", "a2-floor"]:
    b = Image.open(os.path.join(OUT, "task-1032-BEFORE-%s.png" % spot)).convert("RGB")
    a = Image.open(os.path.join(OUT, "task-1032-AFTER-%s.png" % spot)).convert("RGB")
    im = Image.new("RGB", (b.width, b.height + a.height))
    im.paste(b, (0, 0))
    im.paste(a, (0, b.height))
    im.save(os.path.join(OUT, "task-1032-pair-%s.png" % spot))
    print("wrote", spot)
