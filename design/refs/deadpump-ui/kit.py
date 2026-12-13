"""The arc-lit scrap UI kit: plates cut from the game's own metal textures, weld seams, sparks. Sizes are 1920x1080 screen pixels."""
import hashlib, math, os, random
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter
TEX = '../../orch-proof/game/art/env/'
SRC = {k: Image.open(TEX + p).convert('RGB') for k, p in {
    'scrap': 'level2/textures/l2_trim_scrap_metal.png', 'steel': 'level1/textures/trim_metal.png', 'tin': 'level3/textures/l3_trim_tin_wood.png'}.items()}
# kind: sheet, band top, band bottom, how far to calm the texture, multiply colour
KIND = {'cream': ('scrap', 8, 250, .42, (255, 250, 240)), 'rust': ('scrap', 572, 762, .38, (255, 235, 230)), 'steel': ('steel', 560, 735, .30, (255, 245, 248)),
        'rivet': ('steel', 4, 250, .30, (250, 230, 235)), 'dark': ('steel', 560, 735, .62, (99, 57, 68)), 'diamond': ('steel', 748, 838, .2, (175, 140, 149)),
        'shutter': ('steel', 262, 470, .25, (190, 160, 168)), 'tin': ('tin', 4, 248, .3, (255, 250, 250)), 'rustcor': ('scrap', 262, 455, .25, (215, 190, 195))}
INK = (20, 16, 18)
ARC = (213, 88, 121)
HOT = (255, 228, 235)
PAD = 46
SS = 2
os.makedirs('img', exist_ok=True)


def fill(kind, w, h, rnd):
    sheet, y0, y1, calm, mul = KIND[kind]
    band = SRC[sheet].crop((0, y0, 1024, y1))
    s = max(1.0, h / band.height * 1.02)
    band = band.resize((int(1024 * s), int(band.height * s)), Image.LANCZOS)
    out = Image.new('RGB', (w, h))
    x = -rnd.randrange(band.width)
    oy = -rnd.randrange(max(1, band.height - h + 1))
    while x < w:
        out.paste(band, (x, oy))
        x += band.width
    mean = Image.new('RGB', (w, h), tuple(int(v) for v in np.asarray(out).reshape(-1, 3).mean(0)))
    out = Image.blend(out, mean, calm)
    return ImageChops.multiply(out, Image.new('RGB', (w, h), mul))


def outline(w, h, slant, rnd, rough=3.2):
    """Corners cut off with an angle grinder, edges not quite straight."""
    c = [rnd.uniform(.10, .30) * min(h, 130) for _ in range(4)]
    pts = [(slant + c[0], 0), (w - c[1], 0), (w, c[1]), (w - slant, h - c[2]), (w - slant - c[2] * 1.2, h), (c[3], h), (0, h - c[3] * .8), (slant * .9, c[0])]
    out = []
    for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[:1]):
        n = max(1, int(math.hypot(bx - ax, by - ay) / 46))
        for i in range(n):
            t = i / n
            j = 0 if i == 0 else rough
            out.append((ax + (bx - ax) * t + rnd.uniform(-j, j), ay + (by - ay) * t + rnd.uniform(-j, j)))
    return out


def plate(w, h, kind='cream', lit=False, slant=0, seed=0, rivets=True, window=None):
    """Returns the file name. The picture is the plate plus PAD on every side (room for the light)."""
    w, h = int(w), int(h)
    key = hashlib.md5(repr((w, h, kind, lit, slant, seed, rivets, window, 6)).encode()).hexdigest()[:10]
    name = f'img/pl_{key}.webp'
    if os.path.exists(name):
        return name
    rnd = random.Random(seed * 977 + w * 3 + h)
    W, H = (w + 2 * PAD) * SS, (h + 2 * PAD) * SS
    pts = [((x + PAD) * SS, (y + PAD) * SS) for x, y in outline(w, h, slant, rnd)]
    mask = Image.new('L', (W, H), 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    tex = Image.new('RGB', (W, H))
    tex.paste(fill(kind, w, h, rnd).resize((w * SS, h * SS), Image.LANCZOS), (PAD * SS, PAD * SS))
    if lit:  # light spills from behind the plate
        for grow, blur, a in (() if lit == 'soft' else ((13, 34, 150), (9, 14, 190), (5, 5, 235))):
            g = mask.filter(ImageFilter.MaxFilter(grow if grow % 2 else grow + 1)).filter(ImageFilter.GaussianBlur(blur))
            layer = Image.new('RGBA', (W, H), ARC + (0,))
            layer.putalpha(g.point(lambda v, a=a: int(v * a / 255)))
            img = Image.alpha_composite(img, layer)
        rim = mask.filter(ImageFilter.MaxFilter(13))
        img.paste(Image.new('RGBA', (W, H), HOT + (255,)), (0, 0), rim)
    else:  # hard comic drop shadow
        sh = ImageChops.offset(mask, 7 * SS, 8 * SS)
        layer = Image.new('RGBA', (W, H), INK + (0,))
        layer.putalpha(sh.point(lambda v: int(v * .62)))
        img = Image.alpha_composite(img, layer)
    img.paste(Image.new('RGBA', (W, H), INK + (255,)), (0, 0), mask)
    inner = mask.filter(ImageFilter.MinFilter(7))
    inner2 = mask.filter(ImageFilter.MinFilter(13))
    edge = ImageChops.subtract(inner, inner2)  # ground-bright bevel, lighter on top, darker below
    grad = Image.linear_gradient('L').resize((W, H))
    hi = Image.composite(Image.new('RGB', (W, H), (35, 21, 25)), Image.new('RGB', (W, H), (240, 222, 227)), grad.point(lambda v: 255 if v > 128 else 0))
    tex = Image.composite(Image.blend(tex, hi, .55), tex, edge)
    d = ImageDraw.Draw(tex)
    if window:
        x, y, ww, hh = [v * SS for v in window]
        x += PAD * SS
        y += PAD * SS
        d.rounded_rectangle((x - 8, y - 8, x + ww + 8, y + hh + 8), 10, fill=(67, 47, 52), outline=INK, width=5)
        d.rounded_rectangle((x, y, x + ww, y + hh), 6, fill=(23, 8, 12))
        for yy in range(int(y) + 4, int(y + hh), 8):
            d.line((x + 2, yy, x + ww - 2, yy), fill=(35, 13, 18), width=2)
    if rivets and h > 34:
        r = max(4, min(8, h * .075)) * SS
        ins = 17 * SS if h > 60 else 13 * SS
        x0, x1 = PAD * SS + ins + slant * SS, (PAD + w) * SS - ins
        for cx, cy in ((x0, PAD * SS + ins), (x1 - slant * SS * .1, PAD * SS + ins), (x0 - slant * SS * .9, (PAD + h) * SS - ins), (x1 - slant * SS, (PAD + h) * SS - ins)):
            d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(96, 84, 92), outline=INK, width=4)
            d.arc((cx - r * .55, cy - r * .55, cx + r * .55, cy + r * .55), 180, 300, fill=(206, 196, 199), width=4)
    img.paste(tex, (0, 0), inner)
    img = img.resize((w + 2 * PAD, h + 2 * PAD) if w > 900 else (int(W * .75), int(H * .75)), Image.LANCZOS)
    img.save(name, quality=88, method=5)
    return name


def weld(w=1920, h=30, name='weld', seed=3):
    """A weld bead: overlapping half-moons of cooled metal."""
    rnd = random.Random(seed)
    im = Image.new('RGBA', (w, h * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    x = -20
    while x < w + 20:
        r = h * rnd.uniform(.42, .54)
        cy = h + rnd.uniform(-2, 2)
        b = rnd.randrange(-12, 12)
        d.ellipse((x - r * 1.2, cy - r, x + r * .8, cy + r), fill=(120 + b, 104 + b, 128 + b, 255), outline=INK + (255,), width=3)
        d.arc((x - r * .9, cy - r * .7, x + r * .45, cy + r * .6), 230, 350, fill=(226, 204, 210, 255), width=3)
        x += h * .34
    im.save(f'img/{name}.webp', quality=90)
    g = np.asarray(im.convert('LA')).astype(float)
    for tag, lo, hi in (('hot', (110, 4, 16), (255, 96, 84)), ('arc', (207, 64, 101), (255, 246, 248))):
        t = np.clip((g[..., 0:1] - 30) / 170, 0, 1)
        rgb = np.array(lo) * (1 - t) + np.array(hi) * t
        Image.fromarray(np.concatenate([rgb, g[..., 1:]], 2).astype(np.uint8)).save(f'img/{name}_{tag}.webp', quality=90)


def spark(size=520):
    """The arc itself: white core, violet star, flying sparks."""
    rnd = random.Random(5)
    im = Image.new('RGBA', (size, size), ARC + (0,))
    c = size / 2
    y, x = np.mgrid[0:size, 0:size]
    r = np.hypot(x - c, y - c) / c
    glow = np.clip(1 - r, 0, 1) ** 2.6
    a = np.zeros((size, size, 4), np.uint8)
    a[..., :3] = ARC
    a[..., 3] = (glow * 235).astype(np.uint8)
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    for _ in range(30):
        an, l0, l1 = rnd.uniform(0, 6.283), rnd.uniform(.12, .4), rnd.uniform(.45, .95)
        d.line((c + math.cos(an) * l0 * c, c + math.sin(an) * l0 * c, c + math.cos(an) * l1 * c, c + math.sin(an) * l1 * c + l1 * l1 * 20), fill=HOT + (255,), width=rnd.choice((2, 3, 4)))
    pts = []
    for i in range(16):
        rr = c * (.34 if i % 2 == 0 else .12) * rnd.uniform(.8, 1.15)
        pts.append((c + math.cos(i * math.pi / 8) * rr, c + math.sin(i * math.pi / 8) * rr))
    d.polygon(pts, fill=(255, 255, 255, 255))
    im.save('img/spark.webp', quality=90)


if __name__ == '__main__':
    weld()
    spark()
    for i, (k, lit) in enumerate((('cream', 0), ('rust', 0), ('steel', 0), ('dark', 1), ('tin', 0), ('shutter', 0))):
        print(k, plate(420, 84, k, bool(lit), 12, i))
    c = Image.new('RGB', (1100, 900), (96, 62, 78))
    for i, (k, lit) in enumerate((('cream', 0), ('rust', 0), ('steel', 0), ('dark', 1), ('tin', 0), ('shutter', 0))):
        p = Image.open(plate(420, 84, k, bool(lit), 12, i))
        c.paste(p, (20 + i % 2 * 530, i // 2 * 190), p)
    p = Image.open(plate(430, 150, 'rivet', False, 18, 9, True, (170, 28, 220, 92)))
    c.paste(p, (20, 590), p)
    w = Image.open('img/weld.webp')
    c.paste(w, (0, 830), w)
    s = Image.open('img/spark.webp').resize((260, 260))
    c.paste(s, (820, 715), s)
    c.save('kit.png')
