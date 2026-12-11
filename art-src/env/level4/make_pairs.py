"""Stacks each BEFORE shot over its AFTER shot (1920x2160) into game/proof_out/task-1031-pair-<spot>.png (#1031)."""
import os
import sys

from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "game", "proof_out")
PREFIX = sys.argv[1] if len(sys.argv) > 1 else "pair"
for spot in ["a1-entry", "a1-bunker", "a2-entry", "a2-side"]:
    b = Image.open(os.path.join(OUT, "task-1031-BEFORE-%s.png" % spot)).convert("RGB")
    a = Image.open(os.path.join(OUT, "task-1031-AFTER-%s.png" % spot)).convert("RGB")
    im = Image.new("RGB", (b.width, b.height + a.height))
    im.paste(b, (0, 0))
    im.paste(a, (0, b.height))
    im.save(os.path.join(OUT, "task-1031-%s-%s.png" % (PREFIX, spot)))
    print("wrote", spot)
