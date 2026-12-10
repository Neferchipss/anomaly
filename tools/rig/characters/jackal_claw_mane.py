# Jackal Claw mane layout (exec'd by steps/hair.py, which provides lock(), swoop(), Vector, bvh_body).
# The approved v3 shape (NEFER): 17 flame locks in a big / medium / small rhythm - 2 hero crown locks sweeping far back,
# 3 medium, 3 small, 4 face-framing locks behind the ears, 5 nape locks fanned over the upper back, stopping above
# the harness. Each lock: root direction from the head centre, centreline points relative to the root, petal width W,
# twist sign, parent bone, and a role (sets the strand count in the config).
C = Vector((0, 0.11, 1.56))
# crown / back
lock((0.15, -0.5, 1.0), swoop((0.38, -0.20, 1.0), (0.22, -1.0, 0.10), 0.55), 0.085, 1, role='hero')
lock((-0.20, -0.45, 1.0), swoop((-0.40, -0.15, 1.0), (-0.25, -1.0, 0.12), 0.50), 0.082, -1, role='hero')
lock((0.70, -0.6, 0.6), swoop((0.40, -0.20, 0.9), (0.45, -1.0, 0.0), 0.40), 0.080, 1, role='medium')
lock((-0.70, -0.6, 0.6), swoop((-0.40, -0.20, 0.9), (-0.45, -1.0, 0.0), 0.38), 0.080, -1, role='medium')
lock((0.05, -1.0, 0.45), swoop((0.05, -0.90, 0.25), (0.12, -0.55, -0.85), 0.40), 0.080, 1, role='medium')
lock((0.5, -1.0, 0.1), swoop((0.25, -0.80, 0.25), (0.35, -0.65, -0.75), 0.33), 0.062, 1, role='small')
lock((-0.55, -1.0, 0.2), swoop((-0.28, -0.80, 0.30), (-0.38, -0.65, -0.70), 0.36), 0.066, -1, role='small')
lock((0.0, -0.25, 1.0), swoop((0.0, -0.10, 1.0), (0.05, -1.0, 0.25), 0.30), 0.055, 1, role='small')
# face framing: behind each ear, a touch forward past the ear, then back along the jaw and neck
for s in (-1, 1):
    lock((s * 1.0, -0.30, 0.5), [Vector((0, 0, 0)), Vector((s * 0.05, 0.015, 0.0)), Vector((s * 0.11, -0.05, -0.01)),
                                  Vector((s * 0.16, -0.13, 0.02)), Vector((s * 0.19, -0.23, 0.07))], 0.058, s, role='frame')
    lock((s * 1.0, -0.35, -0.05), [Vector((0, 0, 0)), Vector((s * 0.045, 0.0, -0.02)), Vector((s * 0.10, -0.06, -0.04)),
                                    Vector((s * 0.14, -0.14, -0.04)), Vector((s * 0.16, -0.23, -0.01))], 0.050, s, role='frame')
# nape: shingles down the back of the neck, fanned outward over the trapezius; they follow the torso (parent neck)
for x, zr, L_, W_ in ((-0.09, 0.05, 0.20, 0.044), (-0.045, 0.12, 0.22, 0.048), (0.0, 0.18, 0.21, 0.050),
                      (0.045, 0.12, 0.22, 0.048), (0.09, 0.05, 0.20, 0.044)):
    fx = x * 2.4
    pts = [Vector((0, 0, 0)), Vector((fx * 0.25, -0.045, -0.04)), Vector((fx * 0.55, -0.07, -0.09)),
           Vector((fx * 0.85, -0.08, -0.14)), Vector((fx * 1.05, -0.075, -0.18))]
    lock((x * 5.0, -1.0, zr), [p * (L_ / 0.22) for p in pts], W_, 1 if x >= 0 else -1, parent='neck',
         center=Vector((0, -0.02, 1.40)), bvh=bvh_body, cm=(0, 0.10, 1.32), role='nape')
