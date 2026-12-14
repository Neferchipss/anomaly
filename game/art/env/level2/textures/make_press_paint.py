"""Paints the Crusher Pit press heads (#2117) and writes their shader. Original work, no third-party art.

Run:  python game/art/env/level2/textures/make_press_paint.py
Writes l2_press_paint.png (next to this file) and ../press_head.gdshader (crusher_surface.gdshader with the
albedo replaced by the paint sheet, so banding, halftone and specular stay the shared comic ones).

Sheet layout (1024 x 1024, four 256 px rows; v = object-space height 0..ROW_H_M, bottom of the row = floor):
  row 0: long face, number 07     row 1: long face, number 12
  row 2: end face, number 07      row 3: end face, number 12
u = metres along the face, left to right as seen from outside, -HALF..+HALF (LONG_HALF_M / END_HALF_M).
"""
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROW_H_M = 2.25
LONG_HALF_M = 3.2
END_HALF_M = 2.4
FACE_HALF = {"long": 3.02, "end": 2.22}
PPM = 160  # painting resolution; each row is squeezed to 1024 x 256 afterwards

STEEL = (82, 98, 117)  # worn blue-grey steel, two value steps over the old iron (#35302f)
STEEL_DARK = (60, 69, 81)
SEAM = (38, 40, 48)
SCRAPE = (146, 158, 168)
BONE = (188, 178, 152)
OCHRE = (148, 118, 58)  # muted: never the amber weakpoint colour
CHEV_DARK = (46, 45, 50)
RUST = (126, 74, 46)
RUST_DARK = (84, 50, 38)

DIGITS = {  # stencil strokes in a 1 x 2 box (x right, y down); the gaps between strokes are the bridges
    "0": [[(0.38, 0.0), (0.14, 0.0), (0.0, 0.14), (0.0, 0.86), (0.14, 1.0), (0.38, 1.0)],
          [(0.62, 0.0), (0.86, 0.0), (1.0, 0.14), (1.0, 0.86), (0.86, 1.0), (0.62, 1.0)]],
    "1": [[(0.6, 0.0), (0.6, 0.84)], [(0.15, 0.2), (0.45, 0.04)], [(0.15, 1.0), (1.0, 1.0)]],
    "2": [[(0.0, 0.16), (0.25, 0.0)], [(0.4, 0.0), (0.82, 0.0), (1.0, 0.14), (1.0, 0.38)],
          [(0.95, 0.5), (0.1, 0.94)], [(0.15, 1.0), (1.0, 1.0)]],
    "7": [[(0.0, 0.0), (0.82, 0.0)], [(1.0, 0.04), (0.62, 0.5)], [(0.54, 0.61), (0.3, 1.0)]],
}


def noise(size, cell, seed, lo, hi):
    """Soft value noise as an L image with values lo..hi (128 = leave as is when used as a multiplier)."""
    rnd = random.Random(seed)
    w, h = max(2, size[0] // cell[0]), max(2, size[1] // cell[1])
    small = Image.new("L", (w, h))
    small.putdata([rnd.randint(lo, hi) for _ in range(w * h)])
    return small.resize(size, Image.BICUBIC)


def mul(img, gray):
    return ImageChops.multiply(img, Image.merge("RGB", (gray, gray, gray)).point(lambda v: min(255, v * 2)))


def blend(img, colour, mask):
    img.paste(Image.new("RGB", img.size, colour), (0, 0), mask)


def face(kind, number, seed):
    rnd = random.Random(seed)
    half_sheet = LONG_HALF_M if kind == "long" else END_HALF_M
    half = FACE_HALF[kind]
    w, h = int(half_sheet * 2 * PPM), int(ROW_H_M * PPM)

    def px(u, v):
        return ((u + half_sheet) * PPM, (ROW_H_M - v) * PPM)

    img = Image.new("RGB", (w, h), STEEL)
    img = mul(img, noise((w, h), (90, 70), seed + 1, 110, 146))  # broad brush patches
    img = mul(img, noise((w, h), (7, 48), seed + 2, 119, 137))   # downward brush strokes

    d = ImageDraw.Draw(img)
    # plate seams and rivets
    seams = [-half + 0.04, -1.45, 1.45, half - 0.04]
    for u in seams:
        d.line([px(u, 0.0), px(u, 2.2)], fill=SEAM, width=6)
        d.line([px(u + 0.035, 0.0), px(u + 0.035, 2.2)], fill=SCRAPE, width=2)
    rivets = []
    for u in seams:
        for v in (0.95, 1.4, 1.85):
            rivets.append((u + (0.12 if u < 0 else -0.12), v))
    for i in range(int(half * 2 / 0.55)):
        rivets.append((-half + 0.35 + i * 0.55, 2.04))

    # rust runs from the rivets (under the stencil paint)
    rust = Image.new("L", (w, h), 0)
    rd = ImageDraw.Draw(rust)
    for u, v in rivets:
        if rnd.random() < 0.55:
            x, y = px(u, v)
            length = rnd.uniform(0.25, 0.95) * PPM
            width = rnd.uniform(5, 13)
            rd.polygon([(x - width / 2, y), (x + width / 2, y), (x + 1, y + length), (x - 1, y + length)],
                       fill=rnd.randint(150, 225))
    blend(img, RUST, rust.filter(ImageFilter.GaussianBlur(2)))
    d = ImageDraw.Draw(img)
    for u, v in rivets:
        x, y = px(u, v)
        d.ellipse([x - 10, y - 10, x + 10, y + 10], fill=RUST_DARK)
        d.ellipse([x - 7, y - 8, x + 6, y + 5], fill=STEEL_DARK)
        d.ellipse([x - 5, y - 6, x, y - 1], fill=SCRAPE)

    # big stencilled number, centred between the two middle ribs, paint worn through in spots
    paint = Image.new("L", (w, h), 0)
    pd = ImageDraw.Draw(paint)
    digit_w, digit_h, gap, stroke = 0.4, 0.96, 0.26, 0.17
    left = -(digit_w * 2 + gap) / 2
    for i, ch in enumerate(number):
        for line in DIGITS[ch]:
            pts = [px(left + i * (digit_w + gap) + x * digit_w, 1.88 - y * digit_h) for x, y in line]
            pd.line(pts, fill=255, width=int(stroke * PPM), joint="curve")
    wear = noise((w, h), (11, 11), seed + 3, 0, 255).point(lambda v: 90 if v > 188 else 255)
    blend(img, BONE, ImageChops.multiply(paint, wear))

    # hazard chevrons along the lower edge (covers the raised pickets, y 0.29..0.71)
    band = Image.new("RGB", (w, h), CHEV_DARK)
    bd = ImageDraw.Draw(band)
    top, bot, mid = px(0, 0.76)[1], px(0, 0.2)[1], px(0, 0.48)[1]
    step = 0.52 * PPM
    for i in range(-2, int(w / step) + 3):
        x = i * step
        bd.polygon([(x, top), (x + step * 0.5, top), (x + step * 0.95, mid), (x + step * 0.5, bot),
                    (x, bot), (x + step * 0.45, mid)], fill=OCHRE)
    band = mul(band, noise((w, h), (16, 16), seed + 4, 108, 142))
    bmask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(bmask).rectangle([0, top, w, bot], fill=255)
    img.paste(band, (0, 0), bmask)
    d = ImageDraw.Draw(img)
    for y in (top, bot):
        d.line([(0, y), (w, y)], fill=SEAM, width=5)

    # grime at the foot, scraped bright edges at the top and at both corners
    grime = Image.new("L", (w, h), 0)
    ImageDraw.Draw(grime).rectangle([0, px(0, 0.14)[1], w, h], fill=170)
    blend(img, RUST_DARK, grime.filter(ImageFilter.GaussianBlur(9)))
    d = ImageDraw.Draw(img)
    for u_edge, inward in ((-half, 1), (half, -1)):
        x = px(u_edge, 0)[0]
        d.line([(x + inward * 4, px(0, 2.2)[1]), (x + inward * 4, h)], fill=SCRAPE, width=9)
        for _ in range(70):
            y = rnd.uniform(px(0, 2.2)[1], h - 10)
            x1 = x + inward * rnd.uniform(4, 30)
            d.line([(x, y), (x1, y + rnd.uniform(-6, 14))], fill=SCRAPE, width=rnd.randint(2, 5))
    for v in (2.2, 2.13):
        for _ in range(110):
            u = rnd.uniform(-half, half)
            x, y = px(u, v - rnd.uniform(0.0, 0.05))
            d.line([(x, y), (x + rnd.uniform(8, 45), y + rnd.uniform(-2, 3))], fill=SCRAPE, width=rnd.randint(2, 5))
    for _ in range(12):  # short loose scratches
        x, y = px(rnd.uniform(-half, half), rnd.uniform(0.8, 2.0))
        d.line([(x, y), (x + rnd.uniform(-16, 16), y + rnd.uniform(4, 16))], fill=SCRAPE, width=2)
    return img.resize((1024, 256), Image.LANCZOS)


def write_sheet():
    sheet = Image.new("RGB", (1024, 1024))
    for row, (kind, number) in enumerate((("long", "07"), ("long", "12"), ("end", "07"), ("end", "12"))):
        sheet.paste(face(kind, number, 2117 + row * 10), (0, row * 256))
    sheet.save(os.path.join(HERE, "l2_press_paint.png"), optimize=True)


PAINT_GLSL = """group_uniforms press;
uniform sampler2D press_paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 press_top_color : source_color = vec3(%s);
uniform float press_tint : hint_range(0.0, 2.0, 0.01) = 1.0;

varying vec3 v_obj_pos;
varying vec3 v_obj_normal;
varying flat float v_block;

// The paint is projected in object space, so ribs, pickets and the body share one picture.
vec3 press_albedo() {
	vec3 n = normalize(v_obj_normal);
	vec3 p = v_obj_pos;
	if (abs(n.y) > 0.7) {
		float mottle = 0.9 + 0.2 * vnoise(p.xz * 2.3);
		return press_top_color * mottle * press_tint;
	}
	bool long_face = abs(n.x) > abs(n.z);
	float u = long_face ? -p.z * sign(n.x) : p.x * sign(n.z);
	float half_w = long_face ? %s : %s;
	float row = (long_face ? 0.0 : 2.0) + v_block;
	float tu = clamp(u / (half_w * 2.0) + 0.5, 0.0, 1.0);
	float tv = (row + clamp(1.0 - p.y / %s, 0.004, 0.996)) / 4.0;
	vec2 g = vec2(1.0 / (half_w * 2.0), 0.25 / %s);
	vec3 wx = dFdx(v_obj_pos);
	vec3 wy = dFdy(v_obj_pos);
	vec2 gx = vec2((long_face ? wx.z : wx.x) * g.x, wx.y * g.y);
	vec2 gy = vec2((long_face ? wy.z : wy.x) * g.x, wy.y * g.y);
	return textureGrad(press_paint, vec2(tu, tv), gx, gy).rgb * press_tint;
}

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_normal = NORMAL;
	v_block = step(0.0, MODEL_MATRIX[3].x);  // west block 07, east block 12
"""


def swap(code, old, new):
    assert code.count(old) == 1, old
    return code.replace(old, new)


def write_shader():
    env = os.path.dirname(HERE)
    with open(os.path.join(env, "crusher_surface.gdshader"), encoding="utf-8") as f:
        code = f.read().replace("\r\n", "\n")
    top = ", ".join("%.3f" % (c / 255) for c in STEEL)
    head = PAINT_GLSL % (top, LONG_HALF_M, END_HALF_M, ROW_H_M, ROW_H_M)
    code = swap(code, "void vertex() {\n", head)
    code = swap(code, "ALBEDO = l2_detail(surface_col, v_world_pos, normalize(v_world_normal), UV);",
                "ALBEDO = press_albedo();")
    code = swap(code, "// GENERATED by art-src/env/level2/build_crusher_surface_shader.py (#400): edit that, not this.",
                "// GENERATED by art/env/level2/textures/make_press_paint.py (#2117) from crusher_surface.gdshader.")
    with open(os.path.join(env, "press_head.gdshader"), "w", encoding="utf-8", newline="\n") as f:
        f.write(code)


if __name__ == "__main__":
    write_sheet()
    write_shader()
