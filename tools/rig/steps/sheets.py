# Step 9b, sheets (plain Python: Pillow + ffmpeg). Turns render.py's PNG sequences into review material:
#   - one MP4 per action and view (loops play 3x; one-shots hold the last frame 0.5 s);
#   - one contact sheet per action: a ROW per view (player views first), a COLUMN per key frame (render.sheet_frames),
#     each tile labelled with view and frame. The player-view rows are the ones the review checklist is run on.
# Run: python tools/rig/steps/sheets.py <character.json> <action> [frames_dir] [out_dir] [views comma list]
import os, subprocess, sys
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg

cfg = rigcfg.load(); a = rigcfg.script_args()[1:]
ACTION = a[0]
FR = a[1] if len(a) > 1 and a[1] else cfg.work('frames')
OUT = a[2] if len(a) > 2 and a[2] else cfg.work('previews')
VIEWS = a[3].split(',') if len(a) > 3 else ['melee', 'mid', 'far', 'flank', 'above']
os.makedirs(OUT, exist_ok=True)
loop = next((x.get('loop', False) for x in cfg.sub('actions.list', []) if x['name'] == ACTION), False)
FF = cfg.machine('ffmpeg')
views = [v for v in VIEWS if os.path.isdir(os.path.join(FR, f'{ACTION}_{v}'))]
for v in views:
    d = os.path.join(FR, f'{ACTION}_{v}')
    first = min(int(f[2:6]) for f in os.listdir(d) if f.startswith('f_'))
    vf = 'tpad=stop_mode=clone:stop_duration=0.5,' if not loop else ''
    cmd = [FF, '-y', '-loglevel', 'error']
    if loop: cmd += ['-stream_loop', '2']
    cmd += ['-framerate', '30', '-start_number', str(first), '-i', os.path.join(d, 'f_%04d.png'),
            '-vf', vf + 'format=yuv420p', '-c:v', 'libx264', '-crf', '20', os.path.join(OUT, f'{ACTION}_{v}.mp4')]
    subprocess.run(cmd, check=True)
frames = cfg.sub(f'render.sheet_frames.{ACTION}') or sorted(int(f[2:6]) for f in os.listdir(os.path.join(FR, f'{ACTION}_{views[0]}')))[::6]
TW, TH = 384, 216
try: font = ImageFont.truetype('arialbd.ttf', 18)
except OSError: font = ImageFont.load_default()
sheet = Image.new('RGB', (TW * len(frames), TH * len(views)), 'white')
dr = ImageDraw.Draw(sheet)
for r, v in enumerate(views):
    for c, f in enumerate(frames):
        p = os.path.join(FR, f'{ACTION}_{v}', f'f_{f:04d}.png')
        if not os.path.exists(p): continue
        im = Image.open(p).convert('RGB').resize((TW, TH), Image.LANCZOS)
        sheet.paste(im, (c * TW, r * TH))
        dr.text((c * TW + 8, r * TH + 6), f'{v}  f{f}', fill=(20, 16, 18), font=font)
        dr.rectangle([c * TW, r * TH, (c + 1) * TW - 1, (r + 1) * TH - 1], outline=(255, 255, 255))
tag = 'player_views' if views[0] in ('melee', 'mid', 'far', 'flank', 'above') else 'secondary'
out = os.path.join(OUT, f'{ACTION}_{tag}_sheet.png'); sheet.save(out)
print("SHEET", out, "clips", len(views))
