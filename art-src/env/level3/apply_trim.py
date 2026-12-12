"""Sets the hand-painted detail uniforms on the Level 3 greybox materials (#1057). Visual only: it adds
shader parameters to ShaderMaterial sub-resources, never geometry or collision. Safe to re-run.

Run:  python art-src/env/level3/apply_trim.py
Bands come from game/art/env/level3/l3_detail.gd. Walls get a band by the material's id / surface_kind; the
street and asphalt get the ground texture on up-facing faces only (5 m per tile, strength 0.5).
"""
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
LEVELS = os.path.join(ROOT, "game", "levels", "level3")
SCENES = ["l3_a1_slanted_bazaar", "l3_a2_overpass_plaza", "l3_c3a_shanty_overpass", "l3_c3b_blast_breach"]
TEX = "res://art/env/level3/textures/"
HUE = 0.45
GROUND = ("l3_ground", "Vector3(%s)", 0.5)

# by material id first, then by surface_kind; None = leave as it is (bus metal, tar-paper roof)
BY_ID = {
    "m_wall": "brick", "m_alcove": "teal", "m_perch": "patch", "m_girder": "corrug", "m_baffle": "planks",
    "m_wall_lower": "foot", "m_curb": "foot", "m_concrete_pier": "foot", "m_concrete_deck": "foot",
    "m_concrete": "foot", "m_bus": None, "m_bus_trim": None,
}
BY_KIND = {1: "plaster", 2: "corrug", 3: "planks", 6: "planks"}
# how much of the old procedural pattern stays under the painted band (the painted detail replaces it)
PATTERN = {"ground": 0.3, "foot": 0.5}


def read_bands():
    src = open(os.path.join(ROOT, "game", "art", "env", "level3", "l3_detail.gd"), encoding="utf-8").read()
    rx = r'"(\w+)": \["(\w+)", ([\d.]+), ([\d.]+), ([\d.]+), (\w+), Vector3\(([^)]*)\), ([\d.]+)\]'
    return {m[0]: m[1:] for m in re.findall(rx, src)}


def ground_mean():
    import numpy as np
    from PIL import Image
    path = os.path.join(ROOT, "game", "art", "env", "level3", "textures", "l3_ground.png")
    a = np.asarray(Image.open(path).convert("RGB"), dtype=np.float64) / 255
    a = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
    return ", ".join("%.4f" % v for v in a.mean((0, 1)))


def main():
    bands = read_bands()
    g_mean = ground_mean()
    for scene in SCENES:
        path = os.path.join(LEVELS, scene + ".tscn")
        text = open(path, encoding="utf-8", newline="").read()
        nl = "\r\n" if "\r\n" in text else "\n"
        used = {}

        def tex_id(sheet):
            used[sheet] = "l3tex_" + sheet[3:]
            return 'ExtResource("%s")' % used[sheet]

        blocks = text.split(nl + nl)
        for i, block in enumerate(blocks):
            head = re.match(r'\[sub_resource type="ShaderMaterial" id="(\w+)"\]', block)
            kind = re.search(r"shader_parameter/surface_kind = (\d+)", block)
            if not head or not kind:
                continue
            mat, kind = head[1], int(kind[1])
            lines = [x for x in block.split(nl)
                     if not re.match(r"shader_parameter/(detail_|pattern_strength)", x)]
            extra = []
            if kind == 0:
                extra = ["detail_floor_tex = " + tex_id(GROUND[0]), "detail_floor_mean = Vector3(%s)" % g_mean,
                         "detail_floor_tile_m = 5.0", "detail_floor_strength = %s" % GROUND[2],
                         "pattern_strength = %s" % PATTERN["ground"]]
            else:
                band = BY_ID[mat] if mat in BY_ID else BY_KIND.get(kind)
                if band:
                    sheet, top, bottom, ppm, mirror, mean, strength = bands[band]
                    extra = ["detail_tex = " + tex_id(sheet), "detail_band_px = Vector2(%s, %s)" % (top, bottom),
                             "detail_ppm = " + ppm, "detail_mirror = " + mirror, "detail_mean = Vector3(%s)" % mean,
                             "detail_strength = " + strength, "pattern_strength = %s" % PATTERN.get(band, 0.15)]
            if extra:
                extra.append("detail_hue = %s" % HUE)
                tail = []
                while lines and not lines[-1]:
                    tail.append(lines.pop())
                blocks[i] = nl.join(lines + ["shader_parameter/" + e for e in extra] + tail)
        text = (nl + nl).join(blocks)

        # ext_resources for the sheets this scene uses
        text = re.sub(r'\[ext_resource type="Texture2D" path="res://art/env/level3/textures/[^\]]*\]\r?\n', "", text)
        refs = "".join('[ext_resource type="Texture2D" path="%s%s.png" id="%s"]%s' % (TEX, s, used[s], nl)
                       for s in sorted(used))
        at = text.index("[sub_resource")
        head, rest = text[:at].rstrip("\r\n"), text[at:]
        text = head + nl + refs + nl + rest
        open(path, "w", encoding="utf-8", newline="").write(text)
        print(scene, sorted(used))


if __name__ == "__main__":
    main()
