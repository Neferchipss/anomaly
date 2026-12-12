"""#1234: lowers the triangle count of a .glb in place without a DCC round trip.

Half-edge collapses (quadric error): a vertex is merged onto a neighbour, so no vertex data is ever
invented. Nodes, skeleton, animations, materials and UVs stay byte for byte; only index buffers (and
the now unused vertices) change. Primitives of one mesh that share a material are joined.

Run (any Python 3, or `agent-tools.mjs blender`): edit JOBS, then run from the repo root.
Re-run after any re-export of these models (e.g. tools/rig/characters/scrap_kite_build.py).
"""
import heapq
import json
import math
import struct

# files decimated together, the triangle total they must end at, mesh-node names to touch (None: all)
JOBS = [
    (["game/art/enemies/scrap_kite/scrap_kite_rigged_runtime.glb",
      "game/art/enemies/scrap_kite/scrap_kite_core_broken.glb"], 7950, None),
    (["game/art/enemies/herald/herald.glb"], 7960, ["body"]),
]

FMT = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
SIZE = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
COUNT = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


class Glb:
    def __init__(self, path):
        self.path = path
        data = open(path, "rb").read()
        jlen = struct.unpack_from("<I", data, 12)[0]
        self.json = json.loads(data[20:20 + jlen])
        off = 20 + jlen
        blen = struct.unpack_from("<I", data, off)[0]
        self.bin = data[off + 8:off + 8 + blen]

    def view_bytes(self, i):
        v = self.json["bufferViews"][i]
        o = v.get("byteOffset", 0)
        return self.bin[o:o + v["byteLength"]]

    def read(self, ai):
        a = self.json["accessors"][ai]
        v = self.json["bufferViews"][a["bufferView"]]
        n = COUNT[a["type"]]
        width = n * SIZE[a["componentType"]]
        stride = v.get("byteStride", width)
        start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        fmt = "<%d%s" % (n, FMT[a["componentType"]])
        return [struct.unpack_from(fmt, self.bin, start + k * stride) for k in range(a["count"])]

    def save(self, replaced):
        """`replaced`: {accessor index: list of tuples}. Rebuilds the binary with only used data."""
        j = self.json
        used = []
        for m in j.get("meshes", []):
            for p in m["primitives"]:
                used += list(p["attributes"].values()) + ([p["indices"]] if "indices" in p else [])
        for s in j.get("skins", []):
            if "inverseBindMatrices" in s:
                used.append(s["inverseBindMatrices"])
        for an in j.get("animations", []):
            for s in an["samplers"]:
                used += [s["input"], s["output"]]
        out = bytearray()
        views, accessors, remap = [], [], {}

        def add_view(raw, target=None):
            while len(out) % 4:
                out.append(0)
            view = {"buffer": 0, "byteOffset": len(out), "byteLength": len(raw)}
            if target:
                view["target"] = target
            out.extend(raw)
            views.append(view)
            return len(views) - 1

        for ai in sorted(set(used)):
            a = dict(j["accessors"][ai])
            values = replaced.get(ai)
            if values is None:
                values = self.read(ai)
            fmt = "<%d%s" % (COUNT[a["type"]], FMT[a["componentType"]])
            raw = b"".join(struct.pack(fmt, *t) for t in values)
            target = j["bufferViews"][a["bufferView"]].get("target")
            a["count"] = len(values)
            a.pop("byteOffset", None)
            if "min" in a:
                a["min"] = [min(t[k] for t in values) for k in range(len(values[0]))]
                a["max"] = [max(t[k] for t in values) for k in range(len(values[0]))]
            a["bufferView"] = add_view(raw, target)
            remap[ai] = len(accessors)
            accessors.append(a)
        for im in j.get("images", []):
            if "bufferView" in im:
                im["bufferView"] = add_view(self.view_bytes(im["bufferView"]))
        for m in j.get("meshes", []):
            for p in m["primitives"]:
                p["attributes"] = {k: remap[v] for k, v in p["attributes"].items()}
                if "indices" in p:
                    p["indices"] = remap[p["indices"]]
        for s in j.get("skins", []):
            if "inverseBindMatrices" in s:
                s["inverseBindMatrices"] = remap[s["inverseBindMatrices"]]
        for an in j.get("animations", []):
            for s in an["samplers"]:
                s["input"], s["output"] = remap[s["input"]], remap[s["output"]]
        j["accessors"], j["bufferViews"] = accessors, views
        while len(out) % 4:
            out.append(0)
        j["buffers"] = [{"byteLength": len(out)}]
        text = json.dumps(j, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        head = struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out))
        with open(self.path, "wb") as f:
            f.write(head + struct.pack("<I4s", len(text), b"JSON") + text
                    + struct.pack("<I4s", len(out), b"BIN\0") + bytes(out))


class Surface:
    """One primitive: wedges are the glTF vertices, points are wedges welded by position."""

    def __init__(self, glb, prim):
        self.prim = prim
        self.attrs = {k: glb.read(v) for k, v in prim["attributes"].items()}
        count = len(self.attrs["POSITION"])
        idx = [t[0] for t in glb.read(prim["indices"])] if "indices" in prim else list(range(count))
        ids = {}
        self.points = []
        self.point_of = []
        for p in self.attrs["POSITION"]:
            key = tuple(round(c, 5) for c in p)
            if key not in ids:
                ids[key] = len(self.points)
                self.points.append(p)
            self.point_of.append(ids[key])
        self.tris = {}
        self.of_point = [set() for _ in self.points]
        for t in range(len(idx) // 3):
            tri = idx[3 * t:3 * t + 3]
            self.tris[t] = tri
            for w in tri:
                self.of_point[self.point_of[w]].add(t)
        self.quad = [[0.0] * 10 for _ in self.points]
        edges = {}
        for t, tri in self.tris.items():
            pts = [self.point_of[w] for w in tri]
            n, area = self.normal(pts)
            for p in pts:
                self.add_plane(p, n, self.points[pts[0]], area)
            for k in range(3):
                e = tuple(sorted((pts[k], pts[(k + 1) % 3])))
                edges.setdefault(e, []).append(n)
        # open edges (torn sails, horn mouths) get a wall plane so the silhouette holds
        for (a, b), normals in edges.items():
            if len(normals) == 1:
                edge = sub(self.points[b], self.points[a])
                side = cross(edge, normals[0])
                length = math.sqrt(dot(side, side))
                if length > 1e-12:
                    side = tuple(c / length for c in side)
                    for p in (a, b):
                        self.add_plane(p, side, self.points[a], dot(edge, edge) * 4.0)

    def normal(self, pts):
        a, b, c = (self.points[p] for p in pts)
        n = cross(sub(b, a), sub(c, a))
        length = math.sqrt(dot(n, n))
        if length < 1e-14:
            return (0.0, 0.0, 0.0), 0.0
        return tuple(x / length for x in n), length * 0.5

    def add_plane(self, p, n, origin, weight):
        v = (n[0], n[1], n[2], -dot(n, origin))
        q = self.quad[p]
        k = 0
        for i in range(4):
            for j in range(i, 4):
                q[k] += v[i] * v[j] * weight
                k += 1

    def cost(self, u, v):
        x = (*self.points[v], 1.0)
        total = 0.0
        k = 0
        for i in range(4):
            for j in range(i, 4):
                total += (self.quad[u][k] + self.quad[v][k]) * x[i] * x[j] * (1.0 if i == j else 2.0)
                k += 1
        d = sub(self.points[u], self.points[v])
        return max(total, 0.0) + dot(d, d) ** 2 * 1e-3

    def neighbours(self, p):
        out = set()
        for t in self.of_point[p]:
            out.update(self.point_of[w] for w in self.tris[t])
        out.discard(p)
        return out

    def plan(self, u, v):
        """Wedge map for merging point u onto point v, or None if it would flip a face or tear UVs."""
        shared = [t for t in self.of_point[u] if t in self.of_point[v]]
        if not shared:
            return None
        wmap = {}
        wedges_v = set()
        for t in shared:
            tri = self.tris[t]
            wu = [w for w in tri if self.point_of[w] == u]
            wv = [w for w in tri if self.point_of[w] == v]
            wmap[wu[0]] = wv[0]
        for t in self.of_point[v]:
            wedges_v.update(w for w in self.tris[t] if self.point_of[w] == v)
        uv = self.attrs.get("TEXCOORD_0")
        nrm = self.attrs.get("NORMAL")
        for t in self.of_point[u]:
            if t in shared:
                continue
            pts = [self.point_of[w] for w in self.tris[t]]
            before, _ = self.normal(pts)
            after, area = self.normal([v if p == u else p for p in pts])
            if area <= 0.0 or dot(before, after) < 0.35:
                return None
            for w in self.tris[t]:
                if self.point_of[w] != u or w in wmap:
                    continue

                def gap(c):
                    duv = math.dist(uv[w], uv[c]) if uv else 0.0
                    dn = 1.0 - dot(nrm[w], nrm[c]) if nrm else 0.0
                    return duv * 8.0 + dn

                best = min(wedges_v, key=gap)
                if uv and math.dist(uv[w], uv[best]) > 0.12:
                    return None
                wmap[w] = best
        return wmap

    def collapse(self, u, v, wmap):
        removed = 0
        for t in list(self.of_point[u]):
            tri = self.tris[t]
            if any(self.point_of[w] == v for w in tri):
                for w in tri:
                    self.of_point[self.point_of[w]].discard(t)
                del self.tris[t]
                removed += 1
            else:
                self.tris[t] = [wmap[w] if self.point_of[w] == u else w for w in tri]
                self.of_point[v].add(t)
        self.of_point[u] = set()
        self.quad[v] = [a + b for a, b in zip(self.quad[v], self.quad[u])]
        return removed


def join_same_material(glb, mesh):
    by_mat = {}
    for p in mesh["primitives"]:
        by_mat.setdefault((p.get("material"), tuple(sorted(p["attributes"]))), []).append(p)
    replaced = {}
    prims = []
    for group in by_mat.values():
        first = group[0]
        prims.append(first)
        if len(group) == 1:
            continue
        attrs = {k: [] for k in first["attributes"]}
        indices = []
        for p in group:
            base = len(attrs["POSITION"])
            for k in attrs:
                attrs[k] += glb.read(p["attributes"][k])
            own = [t[0] for t in glb.read(p["indices"])] if "indices" in p else range(len(attrs["POSITION"]) - base)
            indices += [(base + i,) for i in own]
        for k in attrs:
            replaced[first["attributes"][k]] = attrs[k]
        replaced[first["indices"]] = indices
        glb.json["accessors"][first["indices"]]["componentType"] = 5125
    mesh["primitives"] = prims
    return replaced


def run(paths, target, names):
    glbs = [Glb(p) for p in paths]
    joined = []
    for glb in glbs:
        replaced = {}
        for mesh in glb.json["meshes"]:
            replaced.update(join_same_material(glb, mesh))
        if replaced:
            glb.save(replaced)
        joined.append(Glb(glb.path))
    glbs = joined
    surfaces = []
    fixed = 0
    for glb in glbs:
        touch = {n["mesh"] for n in glb.json["nodes"] if "mesh" in n and (names is None or n["name"] in names)}
        for mi, mesh in enumerate(glb.json["meshes"]):
            for prim in mesh["primitives"]:
                s = Surface(glb, prim)
                if mi in touch:
                    s.glb = glb
                    surfaces.append(s)
                else:
                    fixed += len(s.tris)
    total = fixed + sum(len(s.tris) for s in surfaces)
    print("before %d tris: %s" % (total, ", ".join(paths)))
    heap = []

    def push(si, u):
        s = surfaces[si]
        for v in s.neighbours(u):
            heapq.heappush(heap, (s.cost(u, v), si, u, v))
            heapq.heappush(heap, (s.cost(v, u), si, v, u))

    for si, s in enumerate(surfaces):
        for u in range(len(s.points)):
            for v in s.neighbours(u):
                heapq.heappush(heap, (s.cost(u, v), si, u, v))
    while total > target and heap:
        cost, si, u, v = heapq.heappop(heap)
        s = surfaces[si]
        if not s.of_point[u] or not s.of_point[v]:
            continue
        now = s.cost(u, v)
        if now > cost * 1.0001 + 1e-15:
            heapq.heappush(heap, (now, si, u, v))
            continue
        wmap = s.plan(u, v)
        if wmap is None:
            continue
        total -= s.collapse(u, v, wmap)
        push(si, v)
    print("after %d tris (largest error %.2e)" % (total, cost))
    for glb in glbs:
        replaced = {}
        for s in surfaces:
            if s.glb is not glb:
                continue
            order = {}
            indices = []
            for tri in s.tris.values():
                for w in tri:
                    indices.append((order.setdefault(w, len(order)),))
            for name, ai in s.prim["attributes"].items():
                replaced[ai] = [s.attrs[name][w] for w in order]
            if "indices" not in s.prim:
                raise SystemExit("%s: a primitive without indices" % glb.path)
            replaced[s.prim["indices"]] = indices
        if replaced:
            glb.save(replaced)


for job in JOBS:
    run(*job)
