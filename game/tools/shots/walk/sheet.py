"""Contact sheets of the walk frames (#2157): python -I game/tools/shots/walk/sheet.py before|after"""
import glob
import os
import sys

from PIL import Image, ImageDraw

tag = sys.argv[1]
base = os.path.join("game", "proof_out", "walk")
files = sorted(glob.glob(os.path.join(base, tag + "_*.png")))
walk = [f for f in files if os.path.basename(f)[len(tag) + 1:-4].isdigit()]
looks = [f for f in files if f not in walk]
COLS, W, H, PER = 4, 640, 360, 24
for group, items in (("walk", walk), ("looks", looks)):
    for page in range((len(items) + PER - 1) // PER):
        chunk = items[page * PER:(page + 1) * PER]
        sheet = Image.new("RGB", (COLS * W, ((len(chunk) + COLS - 1) // COLS) * H), "black")
        for i, path in enumerate(chunk):
            thumb = Image.open(path).convert("RGB").resize((W, H), Image.LANCZOS)
            draw = ImageDraw.Draw(thumb)
            name = os.path.basename(path)[len(tag) + 1:-4]
            draw.rectangle([0, 0, 10 + 8 * len(name), 18], fill="black")
            draw.text((4, 3), name, fill="white")
            sheet.paste(thumb, ((i % COLS) * W, (i // COLS) * H))
        out = os.path.join("game", "proof_out", "task-2157-%s-%s-%d.jpg" % (tag, group, page + 1))
        sheet.save(out, quality=88)
        print(out)
