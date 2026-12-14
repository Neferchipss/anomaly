"""DEADPUMP icon (#2078): the boss heart (art-src/enemies/boss/core.blend) traced flat on a riveted maroon plate.

One shape list per design, so the SVG and the PNG/ICO are the same drawing:
  full (1024 units) -> 32, 48, 64, 128, 256, 1024
  tiny_16, tiny_24  -> drawn by hand on their own pixel grid: fewer shapes, not a shrink
Run from the repo root: python art-src/icon/build_icon.py   (needs Pillow)
"""
import io
import math
import os
import struct

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "..", "..", "game")

INK = "#140f12"
MAROON = "#86303c"
RIM = "#c0636a"
STEEL = "#d8b4ae"
AMBER = "#ffb21f"


def poly(colour, *points):
    return ("poly", colour, list(points))


def dot(colour, cx, cy, r):
    return ("dot", colour, (cx, cy, r))


def rect(colour, x0, y0, x1, y1):
    return poly(colour, (x0, y0), (x1, y0), (x1, y1), (x0, y1))


def shrunk(points, by):
    """Pulls every corner `by` units towards the plate's middle."""
    out = []
    for x, y in points:
        d = math.hypot(x - 512, y - 512)
        out.append((x - (x - 512) * by / d, y - (y - 512) * by / d))
    return out


def seam(side, colour):
    """A petal edge: the thin crescent between a petal and the lens. side is -1 (left) or 1."""
    outer = [(512 + side * 212 * math.cos(a), 562 + 232 * math.sin(a))
             for a in [math.radians(d) for d in range(-68, 69, 8)]]
    inner = [(512 + side * (212 * math.cos(a) - 34 * math.cos(a * 1.25)), 562 + 232 * math.sin(a))
             for a in [math.radians(d) for d in range(-68, 69, 8)]]
    return poly(colour, *outer, *reversed(inner))


def full():
    # A torn scrap plate: cut corners, edges not quite straight.
    plate = [(150, 36), (540, 52), (880, 32), (988, 150), (972, 520), (992, 868), (876, 990),
             (500, 974), (142, 992), (34, 872), (52, 500), (32, 156)]
    shapes = [poly(INK, *plate), poly(RIM, *shrunk(plate, 36)), poly(MAROON, *shrunk(plate, 66))]
    for x, y in [(160, 160), (864, 160), (160, 864), (864, 864)]:
        shapes += [dot(INK, x, y, 46), dot(STEEL, x, y, 28)]
    # Three vent funnels (the outer two lean out), then the round petal body and its foot.
    for cx, top, lean in [(342, 186, -34), (512, 140, 0), (682, 186, 34)]:
        shapes.append(poly(INK, (cx + lean - 76, top), (cx + lean + 76, top), (cx + lean + 46, top + 68),
                           (cx + 50, 390), (cx - 50, 390), (cx + lean - 46, top + 68)))
    shapes += [dot(INK, 512, 562, 280),
               poly(INK, (372, 790), (652, 790), (750, 908), (274, 908)),
               seam(-1, RIM), seam(1, RIM),
               dot(AMBER, 512, 562, 130)]
    return shapes


def tiny_16():
    return [
        poly(RIM, (2, 0), (14, 0), (16, 2), (16, 14), (14, 16), (2, 16), (0, 14), (0, 2)),
        rect(MAROON, 1, 1, 15, 15),
        rect(INK, 3, 2, 5, 6), rect(INK, 7, 1, 9, 6), rect(INK, 11, 2, 13, 6),
        poly(INK, (5, 5), (11, 5), (13, 7), (13, 11), (11, 13), (5, 13), (3, 11), (3, 7)),
        rect(INK, 4, 13, 12, 15),
        rect(AMBER, 7, 7, 9, 11), rect(AMBER, 6, 8, 10, 10),
    ]


def tiny_24():
    return [
        poly(INK, (2, 0), (22, 0), (24, 2), (24, 22), (22, 24), (2, 24), (0, 22), (0, 2)),
        poly(RIM, (2, 1), (22, 1), (23, 2), (23, 22), (22, 23), (2, 23), (1, 22), (1, 2)),
        rect(MAROON, 2, 2, 22, 22),
        rect(INK, 4, 4, 8, 6), rect(INK, 5, 6, 7, 10),
        rect(INK, 10, 3, 14, 5), rect(INK, 11, 5, 13, 9),
        rect(INK, 16, 4, 20, 6), rect(INK, 17, 6, 19, 10),
        dot(INK, 12, 13.5, 7),
        poly(INK, (8, 18), (16, 18), (18, 22), (6, 22)),
        dot(AMBER, 12, 13.5, 3.2),
    ]


def svg(shapes, units, pixels):
    lines = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
             % (pixels, pixels, units, units)]
    for kind, colour, data in shapes:
        if kind == "dot":
            lines.append('  <circle cx="%g" cy="%g" r="%g" fill="%s"/>' % (data + (colour,)))
        else:
            points = " ".join("%g,%g" % (round(x, 1), round(y, 1)) for x, y in data)
            lines.append('  <polygon points="%s" fill="%s"/>' % (points, colour))
    return "\n".join(lines + ["</svg>", ""])


def raster(shapes, units, pixels):
    over = 8
    k = pixels * over / units
    image = Image.new("RGBA", (pixels * over, pixels * over))
    draw = ImageDraw.Draw(image)
    for kind, colour, data in shapes:
        if kind == "dot":
            cx, cy, r = data
            draw.ellipse([(cx - r) * k, (cy - r) * k, (cx + r) * k - 1, (cy + r) * k - 1], fill=colour)
        else:
            draw.polygon([(x * k, y * k) for x, y in data], fill=colour)
    # Premultiplied box filter: no dark fringe at the transparent corners.
    return image.convert("RGBa").resize((pixels, pixels), Image.BOX).convert("RGBA")


def bmp_entry(image):
    """A 32 bit DIB as .ico files hold it: doubled height, BGRA bottom-up, then an empty AND mask."""
    n = image.width
    header = struct.pack("<IiiHHIIiiII", 40, n, n * 2, 1, 32, 0, 0, 0, 0, 0, 0)
    pixels = image.transpose(Image.FLIP_TOP_BOTTOM).tobytes("raw", "BGRA")
    return header + pixels + bytes((n + 31) // 32 * 4 * n)


def write_ico(path, images):
    blobs = []
    for image in images:
        if image.width == 256:
            buffer = io.BytesIO()
            image.save(buffer, "PNG")
            blobs.append(buffer.getvalue())
        else:
            blobs.append(bmp_entry(image))
    offset = 6 + 16 * len(blobs)
    out = struct.pack("<HHH", 0, 1, len(blobs))
    for image, blob in zip(images, blobs):
        out += struct.pack("<BBBBHHII", image.width % 256, image.height % 256, 0, 0, 1, 32, len(blob), offset)
        offset += len(blob)
    with open(path, "wb") as fh:
        fh.write(out + b"".join(blobs))


def main():
    drawings = {16: (tiny_16(), 16), 24: (tiny_24(), 24)}
    for size in (32, 48, 64, 128, 256, 1024):
        drawings[size] = (full(), 1024)
    images = {size: raster(shapes, units, size) for size, (shapes, units) in drawings.items()}
    for path, text in [(os.path.join(GAME, "icon.svg"), svg(full(), 1024, 1024)),
                       (os.path.join(HERE, "icon_16.svg"), svg(tiny_16(), 16, 16)),
                       (os.path.join(HERE, "icon_24.svg"), svg(tiny_24(), 24, 24))]:
        with open(path, "w", newline="\n") as fh:
            fh.write(text)
    images[1024].save(os.path.join(HERE, "deadpump_1024.png"))
    write_ico(os.path.join(GAME, "icon.ico"), [images[s] for s in (16, 24, 32, 48, 64, 128, 256)])
    # Proof sheet: each size on a light and a dark ground, with a x8 blow-up of the two smallest.
    sheet = Image.new("RGBA", (900, 640), "#ffffff")
    ImageDraw.Draw(sheet).rectangle([0, 320, 900, 640], fill="#1b1b1f")
    for row in (0, 320):
        x = 20
        for size in (256, 48, 32, 24, 16):
            sheet.alpha_composite(images[size], (x, row + 30))
            x += size + 30
        for i, size in enumerate((24, 16)):
            big = images[size].resize((size * 6, size * 6), Image.NEAREST)
            sheet.alpha_composite(big, (540 + i * 180, row + 150))
    os.makedirs(os.path.join(GAME, "proof_out"), exist_ok=True)
    sheet.convert("RGB").save(os.path.join(GAME, "proof_out", "task-2078-sizes.png"))


main()
