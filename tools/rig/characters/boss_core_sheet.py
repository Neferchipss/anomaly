"""Contact sheets for the Core's review renders (plain Python + Pillow): a row per view, a column per key frame.
  python tools/rig/characters/boss_core_sheet.py <action> [views comma list] [out dir]
Reads .swarm/rig/boss_core/frames/<action>_<view>/f_NNNN.png (boss_core_rig.py `render` step), writes
<out>/<action>_sheet.png (default .swarm/rig/boss_core/previews)."""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
CFG = json.load(open(os.path.join(HERE, 'boss_core.json'), encoding='utf-8'))
action = sys.argv[1]
views = sys.argv[2].split(',') if len(sys.argv) > 2 and sys.argv[2] else CFG['render']['player_views']
out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(REPO, CFG['work_dir'], 'previews')
fr = os.path.join(REPO, CFG['work_dir'], 'frames'); os.makedirs(out, exist_ok=True)
frames = CFG['render']['sheet_frames'][action]
views = [v for v in views if os.path.isdir(os.path.join(fr, f'{action}_{v}'))]
TW, TH = 384, 216
try: font = ImageFont.truetype('arialbd.ttf', 18)
except OSError: font = ImageFont.load_default()
sheet = Image.new('RGB', (TW * len(frames), TH * len(views)), 'white'); dr = ImageDraw.Draw(sheet)
for r, v in enumerate(views):
    for c, f in enumerate(frames):
        p = os.path.join(fr, f'{action}_{v}', f'f_{f:04d}.png')
        if not os.path.exists(p): continue
        sheet.paste(Image.open(p).convert('RGB').resize((TW, TH), Image.LANCZOS), (c * TW, r * TH))
        dr.text((c * TW + 8, r * TH + 6), f'{v}  f{f}', fill=(20, 16, 18), font=font)
        dr.rectangle([c * TW, r * TH, (c + 1) * TW - 1, (r + 1) * TH - 1], outline=(255, 255, 255))
dest = os.path.join(out, f'{action}_sheet.png'); sheet.save(dest); print('SHEET', dest)
