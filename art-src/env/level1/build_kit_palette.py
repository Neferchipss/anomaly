"""#795: merge each Level 1 kit glb (shaft_panel, culvert_segment_a/b, dead_field_tile, wall_panel_a) into ONE surface that samples a shared palette texture.

Pure Python (no numpy / Blender needed): reads the old per-material primitives, welds them into one
primitive, keeps TEXCOORD_0 (metres: the trim-sheet detail rides on it), adds TEXCOORD_1 pointing at
the centre of the swatch for each old material, embeds the
shared 256x16 palette (kit_palette.png) and writes the glb back.

Run from the repo root:  python -I art-src/env/level1/build_kit_palette.py
Always reads the OLD multi-surface glbs from origin/main (before #795), so it can be re-run.
Swatch order is dry_cistern_prop.gd KIT_SWATCHES (same colours as its LOOK).
"""
import json
import struct
import subprocess
import sys
import zlib

DIR = "game/art/env/level1/"
STACKS = ["shaft_panel", "culvert_segment_a", "culvert_segment_b", "dead_field_tile", "wall_panel_a"]
SW = 16  # swatch width px (16 swatches in 256 px)
PAL_W, PAL_H = 256, 16

# Same sRGB colours as bazaar_prop.gd LOOK, in the swatch order of the palette.
PALETTE = [
    ("concrete_bleached", "cdbba2"),
    ("concrete_stained", "76726a"),
    ("waterline_crust", "e8dcc4"),
    ("rust_dull", "85583c"),
    ("iron_dark", "3a3638"),
    ("rubble_tan", "b2956d"),
    ("wood_dead", "8f7e68"),
    ("sand_drift", "cdb88f"),
]


def write_png(path, w, h, rows):
    raw = b"".join(b"\x00" + bytes(r) for r in rows)

    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    open(path, "wb").write(png)
    return png


def palette_png():
    row = []
    for i in range(PAL_W // SW):
        col = bytes.fromhex(PALETTE[i][1]) if i < len(PALETTE) else bytes.fromhex("a07f58")
        row += list(col) * SW
    return write_png(DIR + "kit_palette.png", PAL_W, PAL_H, [row] * PAL_H)


def read_glb(data):
    jl = struct.unpack("<I", data[12:16])[0]
    j = json.loads(data[20:20 + jl])
    off = 20 + jl
    bl = struct.unpack("<I", data[off:off + 4])[0]
    return j, data[off + 8:off + 8 + bl]


def accessor(j, bin_, idx):
    a = j["accessors"][idx]
    bv = j["bufferViews"][a["bufferView"]]
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    n = a["count"]
    ncomp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
    fmt = {5126: "f", 5125: "I", 5123: "H", 5121: "B"}[a["componentType"]]
    size = struct.calcsize(fmt) * ncomp
    stride = bv.get("byteStride", size)
    out = []
    for i in range(n):
        out.append(struct.unpack_from("<" + fmt * ncomp, bin_, start + i * stride))
    return out


def pad4(b, p=b"\x00"):
    return b + p * ((4 - len(b) % 4) % 4)


def convert(name, png):
    path = DIR + name + ".glb"
    data = subprocess.check_output(["git", "show", "origin/main:game/art/env/level1/" + name + ".glb"])
    if data[:4] != b"glTF":  # Git LFS pointer: smudge it to the real file
        data = subprocess.run(["git", "lfs", "smudge"], input=data, capture_output=True, check=True).stdout
    j, bin_ = read_glb(data)
    pos, nrm, idx, metric, uvs = [], [], [], [], []
    for prim in j["meshes"][0]["primitives"]:
        mname = j["materials"][prim["material"]]["name"]
        sw = [p[0] for p in PALETTE].index(mname)
        u = (sw + 0.5) * SW / PAL_W
        p = accessor(j, bin_, prim["attributes"]["POSITION"])
        n = accessor(j, bin_, prim["attributes"]["NORMAL"])
        ii = accessor(j, bin_, prim["indices"])
        base = len(pos)
        pos += p
        nrm += n
        metric += accessor(j, bin_, prim["attributes"]["TEXCOORD_0"])
        uvs += [(u, 0.5)] * len(p)
        idx += [base + i[0] for i in ii]
    mn = [min(v[k] for v in pos) for k in range(3)]
    mx = [max(v[k] for v in pos) for k in range(3)]
    b = b"".join(struct.pack("<3f", *v) for v in pos)
    b_n = b"".join(struct.pack("<3f", *v) for v in nrm)
    b_u = b"".join(struct.pack("<2f", *v) for v in uvs)
    b_m = b"".join(struct.pack("<2f", *v) for v in metric)
    b_i = b"".join(struct.pack("<I", i) for i in idx)
    parts = [b, b_n, b_m, b_i, png, b_u]
    views, off, blob = [], 0, b""
    targets = [34962, 34962, 34962, 34963, None, 34962]
    for part, tg in zip(parts, targets):
        v = {"buffer": 0, "byteOffset": off, "byteLength": len(part)}
        if tg:
            v["target"] = tg
        views.append(v)
        padded = pad4(part)
        blob += padded
        off += len(padded)
    new = {
        "asset": j["asset"],
        "scene": j.get("scene", 0),
        "scenes": j["scenes"],
        "nodes": j["nodes"],
        "meshes": [{"name": j["meshes"][0].get("name", name), "primitives": [{
            "attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2, "TEXCOORD_1": 4}, "indices": 3, "material": 0}]}],
        "materials": [{"name": "kit_palette", "doubleSided": j["materials"][0].get("doubleSided", False),
                       "pbrMetallicRoughness": {"baseColorTexture": {"index": 0, "texCoord": 1}, "metallicFactor": 0.0, "roughnessFactor": 0.92}}],
        "textures": [{"sampler": 0, "source": 0}],
        "samplers": [{"magFilter": 9728, "minFilter": 9728, "wrapS": 33071, "wrapT": 33071}],
        "images": [{"name": "kit_palette", "mimeType": "image/png", "bufferView": 4}],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": len(pos), "type": "VEC3", "min": mn, "max": mx},
            {"bufferView": 1, "componentType": 5126, "count": len(pos), "type": "VEC3"},
            {"bufferView": 2, "componentType": 5126, "count": len(pos), "type": "VEC2"},
            {"bufferView": 3, "componentType": 5125, "count": len(idx), "type": "SCALAR"},
            {"bufferView": 5, "componentType": 5126, "count": len(pos), "type": "VEC2"},
        ],
        "bufferViews": views,
        "buffers": [{"byteLength": len(blob)}],
    }
    js = pad4(json.dumps(new, separators=(",", ":")).encode(), b" ")
    total = 12 + 8 + len(js) + 8 + len(blob)
    out = struct.pack("<4sII", b"glTF", 2, total) + struct.pack("<I4s", len(js), b"JSON") + js
    out += struct.pack("<I4s", len(blob), b"BIN\x00") + blob
    open(path, "wb").write(out)
    print(name, "surfaces", len(j["meshes"][0]["primitives"]), "->", 1, "verts", len(pos), "tris", len(idx) // 3, "bytes", len(out))


if __name__ == "__main__":
    png = palette_png()
    for s in STACKS:
        convert(s, png)
