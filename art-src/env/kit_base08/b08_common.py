"""Shared helpers for the base08 kit build (#439): dedupe the 665 source meshes into unique pieces.

Pieces are clustered by vertex count, face count and dimensions (within 1.5 cm). Source objects carry a
0.01 scale with the mesh in centimetres, so `obj.dimensions` is already in metres.
"""
import bpy

DIM_TOL = 0.015


def source_meshes():
    return sorted((o for o in bpy.data.objects if o.type == 'MESH'), key=lambda o: o.name)


def tri_count(mesh):
    return sum(len(p.vertices) - 2 for p in mesh.polygons)


def unique_pieces():
    """Returns a list of dicts {rep, members} sorted by representative object name."""
    clusters = []
    for o in source_meshes():
        key = (len(o.data.vertices), len(o.data.polygons))
        d = o.dimensions
        for c in clusters:
            if c['key'] == key and all(abs(d[i] - c['dims'][i]) <= DIM_TOL for i in range(3)):
                c['members'].append(o)
                break
        else:
            clusters.append({'key': key, 'dims': tuple(d), 'rep': o, 'members': [o]})
    return clusters
