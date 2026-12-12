"""Level 2 prop textures (#1030). Run from the repo root: python art-src/env/level2/prop_textures.py

1. Writes the 1024 px game copy of the salvage wood sheet and its VRAM import file.
2. Adds metric UVs to the kit_lite glbs (they had none), the same box projection as trim_uv.py, in glTF axes.
   Only a TEXCOORD_0 accessor is appended: positions, indices and triangle counts are unchanged.
3. Prints the linear mean of each prop band (the detail_mean values in l2_detail.gd).
Idempotent.
"""
import glob
import json
import os
import struct

import numpy as np
from PIL import Image

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
SRC = os.path.join(REPO, "art-src", "env", "level2", "textures")
GAME = os.path.join(REPO, "game", "art", "env", "level2", "textures")
LITE = os.path.join(REPO, "game", "levels", "level2", "kit_lite")

BANDS = {
    "l2_trim_salvage_wood": {"canvas": (345, 508), "beam": (522, 594), "planks": (838, 1015)},
    "l2_trim_scrap_metal": {"strip": (570, 640), "tread": (770, 853)},
    "l2_trim_concrete_brick": {"plain": (262, 446)},
}


def wood_copy():
    out = os.path.join(GAME, "l2_trim_salvage_wood.png")
    Image.open(os.path.join(SRC, "l2_trim_salvage_wood.png")).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(out)
    imp = out + ".import"
    if not os.path.exists(imp):
        with open(imp, "w", newline="\n") as fh:
            fh.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\n'
                     'source_file="res://art/env/level2/textures/l2_trim_salvage_wood.png"\n\n[params]\n\n'
                     'compress/mode=2\nmipmaps/generate=true\ndetect_3d/compress_to=0\n')


def add_uvs(path):
    data = open(path, "rb").read()
    jlen = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + jlen])
    blob = bytearray(data[20 + jlen + 8:][:doc["buffers"][0]["byteLength"]])
    done = {}
    added = 0
    for mesh in doc["meshes"]:
        for prim in mesh["primitives"]:
            attrs = prim["attributes"]
            if "TEXCOORD_0" in attrs:
                continue
            key = (attrs["POSITION"], attrs["NORMAL"])
            if key not in done:
                pos, nor = (read_vec3(doc, blob, i) for i in key)
                x, y, z = pos.T
                nx, ny, nz = np.abs(nor.T)
                top = ny > 0.7
                along_z = nx > nz
                u = np.where(top, x, np.where(along_z, -z, x))
                v = np.where(top, -z, y)
                uv = np.stack([u, 1.0 - v], axis=1).astype("<f4")
                while len(blob) % 4:
                    blob.append(0)
                doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": uv.nbytes, "target": 34962})
                blob += uv.tobytes()
                doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": 5126,
                                         "count": len(uv), "type": "VEC2"})
                done[key] = len(doc["accessors"]) - 1
            attrs["TEXCOORD_0"] = done[key]
            added += 1
    if not added:
        return
    while len(blob) % 4:
        blob.append(0)
    doc["buffers"][0]["byteLength"] = len(blob)
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)))
        fh.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        fh.write(struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
    print(os.path.basename(path), "uv primitives:", added)


def read_vec3(doc, blob, index):
    acc = doc["accessors"][index]
    view = doc["bufferViews"][acc["bufferView"]]
    assert acc["componentType"] == 5126 and acc["type"] == "VEC3"
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = view.get("byteStride", 12)
    return np.array([np.frombuffer(blob, "<f4", 3, start + i * stride) for i in range(acc["count"])])


def lin(a):
    a = a / 255.0
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


wood_copy()
for p in sorted(glob.glob(os.path.join(LITE, "*.glb"))):
    add_uvs(p)
for sheet, bands in BANDS.items():
    a = np.asarray(Image.open(os.path.join(GAME, sheet + ".png")).convert("RGB")).astype(float)
    for name, (top, bottom) in bands.items():
        print("%s %s Vector3(%.4f, %.4f, %.4f)" % (sheet, name, *lin(a[top:bottom]).reshape(-1, 3).mean(0)))
