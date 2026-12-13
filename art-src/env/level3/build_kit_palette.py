"""#794: merge each l3_stack_{a,b,c}.glb into ONE surface that samples a shared palette texture.

Pure Python (no numpy / Blender needed): reads the old per-material primitives, welds them into one
primitive, adds TEXCOORD_0 pointing at the centre of the swatch for each old material,
keeps the old metric UVs as TEXCOORD_1 (the painted trim bands, #1057, read them), embeds the
shared 256x16 palette (kit_palette.png) and writes the glb back.

Run from the repo root:  python -I art-src/env/level3/build_kit_palette.py
One-shot: it expects the OLD 13-surface stacks (git history before #794) in game/art/env/level3/.
To rebuild, check those old glbs out first. Swatch order is bazaar_prop.gd KIT_SWATCHES.
"""
import json
import struct
import subprocess
import sys
import zlib

DIR = "game/art/env/level3/"
STACKS = ["l3_stack_a", "l3_stack_b", "l3_stack_c"]
SW = 16  # swatch width px (16 swatches in 256 px)
PAL_W, PAL_H = 256, 16

# Same sRGB colours as bazaar_prop.gd LOOK, in the swatch order of the palette.
PALETTE = [
    ("bz_rust", "8f4f33"),
    ("bz_rust_dark", "5c3427"),
    ("bz_glass_nl", "2b2629"),
    ("bz_iron", "3a3638"),
    ("bz_corr", "a98260"),
    ("bz_corr_teal", "5d8480"),
    ("bz_corr_rust", "8a5a40"),
    ("bz_plank", "a07f58"),
    ("bz_plank_dark", "6e5338"),
    ("bz_tarp", "dccaa0"),
    ("bz_cloth_a", "e4dac3"),
    ("bz_cloth_b", "9a735c"),
    ("bz_cloth_c", "6f8f88"),
    ("bz_rope", "2a2321"),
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


def convert(name, png, git_old):
    path = DIR + name + ".glb"
    data = subprocess.check_output(["git", "cat-file", "--filters", "origin/main:game/art/env/level3/" + name + ".glb"]) if git_old else open(path, "rb").read()
    j, bin_ = read_glb(data)
    pos, nrm, idx, uvs, uv_m = [], [], [], [], []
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
        uvs += [(u, 0.5)] * len(p)
        uv_m += accessor(j, bin_, prim["attributes"]["TEXCOORD_0"])
        idx += [base + i[0] for i in ii]
    mn = [min(v[k] for v in pos) for k in range(3)]
    mx = [max(v[k] for v in pos) for k in range(3)]
    b = b"".join(struct.pack("<3f", *v) for v in pos)
    b_n = b"".join(struct.pack("<3f", *v) for v in nrm)
    b_u = b"".join(struct.pack("<2f", *v) for v in uvs)
    b_i = b"".join(struct.pack("<I", i) for i in idx)
    b_m = b"".join(struct.pack("<2f", *v) for v in uv_m)
    parts = [b, b_n, b_u, b_i, png, b_m]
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
                       "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.92}}],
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
    print(name, "surfaces 13 ->", 1, "verts", len(pos), "tris", len(idx) // 3, "bytes", len(out))


if __name__ == "__main__":
    png = palette_png()
    for s in STACKS:
        convert(s, png, "--from-git" in sys.argv)
