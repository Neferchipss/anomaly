"""Before | after pairs of the fixed things (#2157): python game/tools/shots/walk/pairs.py"""
import os

from PIL import Image, ImageDraw

BASE = os.path.join("game", "proof_out")
PAIRS = {"walls": "05", "trench-gate": "22", "gallery-floor": "34", "labels": "47", "end-wall": "50",
         "exit": "62", "overlook": "deck_yard"}

for name, shot in PAIRS.items():
    sheet = Image.new("RGB", (1920, 540), "black")
    for i, tag in enumerate(("before", "after")):
        image = Image.open(os.path.join(BASE, "walk", "%s_%s.png" % (tag, shot))).convert("RGB")
        sheet.paste(image.resize((960, 540), Image.LANCZOS), (i * 960, 0))
        ImageDraw.Draw(sheet).text((i * 960 + 8, 8), tag, fill="white")
    out = os.path.join(BASE, "task-2157-pair-%s.jpg" % name)
    sheet.save(out, quality=88)
    print(out)
