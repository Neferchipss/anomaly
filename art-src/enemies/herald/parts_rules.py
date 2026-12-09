"""Which part each loose piece of the Higgsfield Herald belongs to (metres, Z up, faces +Y, feet at z = 0)."""

STILT_TOP = 1.40   # legs below this height (and inside the robe's width) are the stilts
CROWN_Z = 2.45     # horns and their brackets start about here
HEAD_X = 0.36      # the gas mask sits inside this half-width; horns are outside it or above 3.10 m


def classify(c, lo, hi, nfaces):
    if c.z < STILT_TOP and abs(c.x) < 0.86 and hi.z < STILT_TOP + 0.25 and abs(c.x) > 0.06 and _inside_legs(c) and lo.x > -0.70 and hi.x < 0.70:
        return "stilt_l" if c.x < 0 else "stilt_r"
    if lo.z > CROWN_Z and (abs(c.x) > HEAD_X or c.z > 3.10):
        return "horn_crown"
    return "body"


def _inside_legs(c):
    # cables hang outside the legs (|x| > 0.86 m at hand height); everything else under the robe hem is leg
    return abs(c.x) < 0.80
