"""Houses of the outer shore. Each jarl's hall has its own body, stuff and colour:

Kaldvik     tarred staves under one long bowed roof of golden straw, ox horns on the gables, red cloth
Hollowness  drystone and turf, round as a hill, three smoke hoods, raw linen and ochre
Ternholt    silver driftwood and slate, narrow, steep and tall, on stilts, blue cloth

Local frames: door at -Z, floor at y=0, back wall at +Z.
"""
from __future__ import annotations

import math

from .rbxlx import CF, Inst, cf
from .world_kit import *  # noqa: F403

STRAW, OLDSTRAW, HAY = (156, 129, 78), (118, 98, 64), (148, 124, 74)
LINEN, YOLK = (190, 182, 162), (158, 118, 54)
SILVER, SLATE, SEA_BLUE = (128, 128, 124), (72, 82, 94), (52, 78, 104)
OXBLOOD, SACK, HIDE = (112, 40, 32), (132, 112, 82), (96, 66, 46)
SOD = (92, 86, 56)
WARM = (255, 160, 88)


# ------------------------------------------------------------------ shared joinery
def slab(k: Kit, name, a, b, z0, z1, thick, color, material, **kw):
    """Panel whose section runs from a to b (x, y) and which is z1-z0 long."""
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    c = cf((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (z0 + z1) / 2, 0, 0, math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])))
    return k.part(name, (L, thick, z1 - z0), c, color, material, **kw)


def under(profile, x):
    """Roof height at x on a half profile of (x, y) from eave to ridge."""
    x = abs(x)
    pts = sorted(profile)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if x0 <= x <= x1:
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0 or 1)
    return pts[-1][1]


def shell(k: Kit, w, d, profile, wall, door=6.0, door_h=8.6, thick=1.2):
    """What a body bumps into: walls with one doorway, and the roof."""
    top = max(y for _, y in profile)
    for x in (-1, 1):
        k.hull((thick, wall + 1, d), cf(x * w / 2, wall / 2, 0))
        k.hull(((w - door) / 2, top, thick), cf(x * (w + door) / 4, top / 2, -d / 2))
        for a, b in zip(profile, profile[1:]):
            c = slab(k, "Collider", (x * a[0], a[1]), (x * b[0], b[1]), -d / 2, d / 2, 0.8, (120, 120, 120), "SmoothPlastic", solid=True, shadow=False, alpha=1.0, vary=0)
            del c
    k.hull((door, top - door_h, thick), cf(0, (top + door_h) / 2, -d / 2))
    k.hull((w, top, thick), cf(0, top / 2, d / 2))


def gable(k: Kit, w, z, profile, step, color, material, door=0.0, door_h=8.6, name="GablePlank", thick=0.5):
    """Upright boards that follow the roof line, leaving a doorway."""
    if len(profile) == 2:  # two solid triangles give a clean edge under the roof
        eave, ridge = min(y for _, y in profile), max(y for _, y in profile)
        for x in (-1, 1):
            k.part(name, (thick * 0.7, ridge - eave, w / 2), cf(x * w / 4, (eave + ridge) / 2, z, 0, -x * 90, 0), color, material, "Wedge", shadow=True, vary=3)
        if step >= 1.8:  # small houses: one wall and a few battens
            k.part(name, (w, eave + 0.6, thick), cf(0, eave / 2 - 0.3, z), color, material, shadow=True, vary=4)
            s = 1 if z > 0 else -1
            for i in (-1, 0, 1):
                top = under(profile, i * w * 0.27) - 0.2
                k.part("Stud", (0.35, top - eave + 0.4, 0.24), cf(i * w * 0.27, (top + eave) / 2 - 0.2, z + s * 0.32), mix(color, TAR, 0.35), "Wood", vary=5)
            return
    n = round(w / step)
    for i in range(n):
        x = (i + 0.5) * w / n - w / 2
        top = min(under(profile, x - w / n / 2), under(profile, x + w / n / 2)) + 0.25
        low = door_h if abs(x) < door / 2 else -0.6
        k.part(name, (w / n * 0.97, top - low, thick), cf(x, (top + low) / 2, z + k.r(-0.05, 0.05), 0, 0, k.r(-0.3, 0.3)), color, material, shadow=True, vary=9)


def lining(k: Kit, w, d, wall, profile, color, door=0.0, door_h=8.6, inset=0.4):
    """Boards behind the boards: no daylight through the seams, one calm surface to light."""
    top = max(y for _, y in profile)
    for x in (-1, 1):
        k.part("Lining", (0.2, wall + 0.4, d - 0.6), cf(x * (w / 2 - inset), wall / 2, 0), color, "WoodPlanks", vary=0)
    for z in (-1, 1):
        zz = z * (d / 2 - inset)
        open_ = door if z < 0 else 0.0
        if open_:
            for x in (-1, 1):
                k.part("Lining", ((w - open_) / 2, wall, 0.2), cf(x * (w + open_) / 4, wall / 2, zz), color, "WoodPlanks", vary=0)
            k.part("Lining", (open_, max(0.1, wall - door_h), 0.2), cf(0, (wall + door_h) / 2, zz), color, "WoodPlanks", vary=0)
        else:
            k.part("Lining", (w, wall, 0.2), cf(0, wall / 2, zz), color, "WoodPlanks", vary=0)
        n = 6 if len(profile) > 2 else 0
        for i in range(n):  # steps, hidden behind the outer boards
            y0, y1 = wall + (top - wall) * i / n, wall + (top - wall) * (i + 1) / n
            half = next((q / 20 * w / 2 for q in range(20, 0, -1) if under(profile, q / 20 * w / 2) >= y1 - 0.2), 0.3)
            k.part("Lining", (half * 2, y1 - y0 + 0.05, 0.2), cf(0, (y0 + y1) / 2, zz), color, "WoodPlanks", vary=0)


def lamp(k: Kit, at: CF, light=1.0, reach=16):
    """Oil dish on a chain."""
    p = at.p
    k.bar("LampChain", (p[0], p[1] + 3.2, p[2]), (p[0], p[1] + 0.3, p[2]), 0.07, 0.07, IRON, "CorrodedMetal")
    k.part("LampDish", (0.25, 1.1, 1.1), at * cf(rz=90), IRON, "CorrodedMetal", "Cylinder")
    e = k.part("Ember", (0.34, 0.4, 0.34), at * cf(0, 0.28, 0), (255, 176, 84), "Neon", vary=0, shadow=False)
    e.add(Inst("PointLight", "Glow", Color=WARM, Brightness=light * 1.6, Range=reach * 1.2, Shadows=False))
    e.tags.append("Flicker")


def hearth(k: Kit, z, length_=9.0, light=2.6, reach=34, shadows=True):
    """Long fire between kerb stones."""
    k.part("Ash", (3.2, 0.24, length_), cf(0, 0.1, z), (38, 35, 34), "Ground", vary=0)
    n = round(length_ / 1.5)
    for i in range(n):
        for x in (-1, 1):
            k.part("Kerb", (0.9, 0.8, length_ / n * 0.95), cf(x * 1.9, 0.3, z + (i + 0.5) * length_ / n - length_ / 2, k.r(-4, 4), k.r(-7, 7), k.r(-6, 6)), DARKSTONE, "Slate", shadow=True)
    for e in (-1, 1):
        for x in (-0.95, 0.95):
            k.part("Kerb", (1.8, 0.8, 0.9), cf(x, 0.3, z + e * length_ / 2, 0, k.r(-6, 6), 0), DARKSTONE, "Slate")
    for i in range(round(length_ * 0.9)):
        q = z + k.r(-0.42, 0.42) * length_
        k.bar("Log", (k.r(-1.2, -0.6), 0.35, q), (k.r(0.6, 1.2), k.r(0.4, 0.9), q + k.r(-1.2, 1.2)), 0.42, 0.42, (44, 34, 29), kind="Cylinder", shadow=False)
        k.part("Coal", (0.6, 0.26, 0.5), cf(k.r(-0.9, 0.9), 0.26, z + k.r(-0.42, 0.42) * length_, 0, k.r(0, 90), 0), (236, 98, 34), "Neon", vary=0, shadow=False)
    k.hull((4.4, 1.2, length_ + 0.8), cf(0, 0.6, z))
    for i, s in enumerate((-0.28, 0.28) if length_ > 6 else (0,)):
        host = k.part("Hearth", (1.4, 0.6, 1.4), cf(0, 0.6, z + s * length_), (30, 26, 24), "SmoothPlastic", alpha=1.0, vary=0)
        flame(host, 4.6, 8, light, reach, shadows and i == 0, smoke=i == 0)


def bench(k: Kit, x, z0, z1, wide=1.8, color=WARMWOOD, high=1.6):
    k.part("Bench", (wide, 0.25, z1 - z0), cf(x, high, (z0 + z1) / 2), color, "WoodPlanks", shadow=True)
    for i in range(3):
        k.part("BenchFoot", (wide * 0.8, high, 0.3), cf(x, high / 2, z0 + 0.6 + i * (z1 - z0 - 1.2) / 2), mix(color, TAR, 0.4), "Wood")
    k.hull((wide, high, z1 - z0), cf(x, high / 2, (z0 + z1) / 2))


def cloth(k: Kit, at: CF, w, h, tones, folds=4, hem=True):
    """Hanging cloth in soft folds, facing local -Z, hung from its top edge."""
    for i in range(folds):
        x = (i + 0.5) * w / folds - w / 2
        L = h * k.r(0.95, 1.03)
        k.part("Cloth", (w / folds * 1.12, L, 0.1), at * cf(x, -L / 2, 0.12 * (-1) ** i, k.r(-1.5, 1.5), (-1) ** i * 14, 0), tones[i % len(tones)], "Fabric", shadow=True, vary=4)
    if hem:
        k.bar("ClothRod", at.point((-w / 2 - 0.4, 0.05, 0)), at.point((w / 2 + 0.4, 0.05, 0)), 0.18, 0.18, TAR, kind="Cylinder")


def sack(k: Kit, at: CF, s=1.0, color=SACK):
    """A filled sack: leaning body, tied neck."""
    k.part("Sack", (1.9 * s, 1.55 * s, 1.55 * s), at * cf(0, 0.8 * s, 0, 0, 0, 90 + k.r(-5, 5)), color, "Fabric", "Cylinder", shadow=True)
    k.part("Sack", (1.5 * s, 1.5 * s, 1.5 * s), at * cf(0, 1.55 * s, 0), color, "Fabric", "Ball", shadow=False)
    k.part("SackNeck", (0.6 * s, 0.6 * s, 0.6 * s), at * cf(0.05, 2.45 * s, 0, 0, k.r(0, 90), 8), mix(color, TAR, 0.2), "Fabric")
    k.part("Tie", (0.14, 0.7 * s, 0.7 * s), at * cf(0, 2.18 * s, 0, rz=90), ROPE, "Fabric", "Cylinder")


def chest(k: Kit, at: CF, size=(3.4, 1.7, 1.8), color=WARMWOOD, open_=False):
    w, h, d = size
    k.part("Chest", (w, h, d), at * cf(0, h / 2, 0), color, "WoodPlanks", shadow=True, solid=True)
    k.part("ChestLid", (w * 1.05, 0.3, d * 1.05), at * (cf(0, h + d * 0.45, d * 0.5, -72) if open_ else cf(0, h + 0.15, 0)), mix(color, TAR, 0.25), "WoodPlanks", shadow=True)
    for x in (-0.32, 0.32):
        k.part("ChestBand", (0.2, h * 1.02, d * 1.03), at * cf(x * w, h / 2, 0), IRON, "CorrodedMetal")
    if open_:
        k.part("Grain", (w * 0.88, 0.2, d * 0.86), at * cf(0, h + 0.03, 0), (176, 146, 84), "Sand", vary=3)


def post(k: Kit, x, y0, y1, z, t, color, bands=(), band=OXBLOOD, sides=8):
    """Round pillar with cut bands and a flared head."""
    k.part("Pillar", (y1 - y0, t, t), cf(x, (y0 + y1) / 2, z, rz=90), color, "Wood", "Cylinder", solid=True, shadow=True)
    for y in bands:
        k.part("PillarBand", (0.35, t * 1.16, t * 1.16), cf(x, y, z, rz=90), band, "Wood", "Cylinder", shadow=False)
    k.part("PillarFoot", (t * 1.4, 0.5, t * 1.4), cf(x, y0 + 0.2, z, 0, 45, 0), DARKSTONE, "Slate")


# ------------------------------------------------------------------ Kaldvik
def horns(k: Kit, at: CF, s=1.0):
    """Two carved ox horns sweeping up from a gable head."""
    for x in (-1, 1):
        pts = [at.point((x * a * s, b * s, 0)) for a, b in ((0.2, 0), (1.8, -0.1), (3.3, 0.6), (4.2, 1.9), (4.4, 3.3), (4.0, 4.4))]
        k.chain("Horn", pts, 0.85 * s, 0.2 * s, BONE, "Wood", "Cylinder", shadow=True)
    k.part("HornBoss", (1.5 * s, 1.5 * s, 0.9 * s), at * cf(0, 0, 0, 0, 0, 45), OXBLOOD, "Wood", shadow=True)
    k.part("HornBoss", (0.3 * s, 0.9 * s, 0.9 * s), at * cf(0, 0, -0.55 * s, 0, 90, 0), YOLK, "Metal", "Cylinder")


def thatch(k: Kit, half, eave, ridge, z0, z1, bays, bow=0.0, rows=3, snow=0.3, over=1.6):
    """Straw in overlapping courses. The ridge bows up in the middle."""
    mid, L = (z0 + z1) / 2, (z1 - z0) / 2
    for b in range(bays):
        a, c = z0 + (z1 - z0) * b / bays, z0 + (z1 - z0) * (b + 1) / bays
        top = ridge + bow * (1 - (((a + c) / 2 - mid) / L) ** 2)
        for x in (-1, 1):
            e, r = (half + over, eave - over * (top - eave) / half), (0, top)
            slab(k, "RoofBoards", (x * e[0], e[1] - 0.2), (0, top - 0.2), a, c, 0.35, mix(OLDWOOD, TAR, 0.3), "WoodPlanks", shadow=True)
            for i in range(rows):
                u0, u1 = i / rows - 0.03, (i + 1) / rows + 0.06
                lift = 0.55 - 0.05 * i
                p, q = lerp((*e, 0), (*r, 0), max(u0, -0.02)), lerp((*e, 0), (*r, 0), min(u1, 1))
                tone = mix(STRAW, OLDSTRAW, min(1, max(0, k.rng.gauss(0.35, 0.25))))
                slab(k, "Thatch", (x * p[0], p[1] + lift + 0.4), (x * q[0], q[1] + lift), a - 0.15, c + 0.15, 0.95, tone, "Grass", shadow=i == 0, vary=6)
            if k.rng.random() < snow:
                u0 = k.r(0.35, 0.6)
                p, q = lerp((*e, 0), (*r, 0), u0), lerp((*e, 0), (*r, 0), 0.99)
                slab(k, "Snow", (x * p[0], p[1] + 1.05), (x * q[0], q[1] + 0.95), a + k.r(0, 0.5), c + k.r(-0.5, 0.3), 0.4, SNOW, "Snow", shadow=False, vary=4)
        k.part("RidgeRoll", ((c - a) * 1.06, 1.5, 1.5), cf(0, top + 0.55, (a + c) / 2, 0, 90, 0), mix(OLDSTRAW, OLDWOOD, 0.3), "Grass", "Cylinder", shadow=True)
        for x in (-1, 1):
            k.bar("RidgePin", (x * 1.9, top - 1.2, (a + c) / 2), (-x * 0.9, top + 2.1, (a + c) / 2), 0.22, 0.22, GREYWOOD)


def kaldvik_hall(k: Kit, w=25.0, d=58.0):
    wall, rise = 9.0, 12.5
    prof = [(w / 2, wall), (0, wall + rise)]
    shell(k, w, d, prof, wall)
    n = 23
    for x in (-1, 1):  # staves
        for i in range(n):
            z = (i + 0.5) * d / n - d / 2
            k.part("Stave", (0.55, wall + 1.2, d / n * 0.95), cf(x * w / 2, wall / 2, z, 0, 0, k.r(-0.4, 0.4)), mix(TAR, OLDWOOD, k.r(0.1, 0.6)), "WoodPlanks", shadow=True)
        k.bar("Sill", (x * (w / 2 + 0.35), 0.2, -d / 2), (x * (w / 2 + 0.35), 0.2, d / 2), 0.7, 0.9, OLDWOOD, shadow=True)
        k.bar("PaintedBand", (x * (w / 2 + 0.36), wall - 1.4, -d / 2), (x * (w / 2 + 0.36), wall - 1.4, d / 2), 0.16, 0.8, OXBLOOD, "Wood")
        for i in range(8):  # raking posts carry the thrust of the roof
            z = (i + 0.5) * d / 8 - d / 2
            k.bar("Raker", (x * (w / 2 + 4.0), -0.8, z), (x * (w / 2 + 0.3), wall - 0.6, z), 0.8, 0.8, mix(TAR, OLDWOOD, 0.5), solid=False, shadow=True)
    for z, door in ((-d / 2, 6.0), (d / 2, 0)):
        gable(k, w, z, prof, 1.6, mix(TAR, OLDWOOD, 0.45), "WoodPlanks", door)
        s = math.copysign(1, z)
        for y in (wall + 0.4, wall + 5.2):
            half = (w / 2) * (1 - (y - wall) / rise)
            k.bar("PaintedBand", (-half, y, z + s * 0.4), (half, y, z + s * 0.4), 0.3, 0.9, OXBLOOD, "Wood", shadow=True)
        for x in (-1, 1):
            k.bar("BargeBoard", (x * (w / 2 + 1.9), wall - 1.9, z + s * 2.0), (-x * 0.2, wall + rise + 1.3, z + s * 2.0), 0.35, 1.5, mix(OXBLOOD, OLDWOOD, 0.35), up=(0, 0, 1), roll=90, shadow=True)
            for i in range(5):
                q = lerp((x * (w / 2 + 1.0), wall - 0.9, z + s * 2.25), (0, wall + rise + 0.8, z + s * 2.25), (i + 0.5) / 5)
                k.part("Carving", (0.7, 0.7, 0.14), cf(*q, 0, 0, 45), YOLK, "Wood")
        horns(k, cf(0, wall + rise + 2.0, z + s * 2.1, 0, 0 if s < 0 else 180, 0), 1.15)
    thatch(k, w / 2, wall, wall + rise, -d / 2 - 2.0, d / 2 + 2.0, 9, 1.8, 3, 0.3)
    # portal
    for x in (-1, 1):
        k.part("PortalPost", (1.1, 9.6, 1.3), cf(x * 3.5, 4.5, -d / 2 - 0.4), OXBLOOD, "Wood", shadow=True)
        for i in range(6):
            k.part("Carving", (0.5, 0.5, 0.12), cf(x * 3.5, 1.2 + i * 1.35, -d / 2 - 1.1, 0, 0, 45), YOLK, "Wood")
        k.part("DoorLeaf", (0.3, 8.3, 2.9), cf(x * 3.1, 4.2, -d / 2 + 1.9, 0, x * 6, 0), WARMWOOD, "WoodPlanks", shadow=True)
        cloth(k, cf(x * 7.6, wall + 0.6, -d / 2 - 0.7), 2.6, 7.4, (OXBLOOD, mix(OXBLOOD, TAR, 0.25)), 3)
    k.part("Lintel", (9.4, 1.2, 1.6), cf(0, 9.1, -d / 2 - 0.4), OLDWOOD, "Wood", shadow=True)
    k.part("DoorStone", (7.0, 0.3, 3.0), cf(0, -0.02, -d / 2 - 1.6, 0, 2, 0), STONE, "Slate")
    # inside
    lining(k, w, d, wall, prof, (112, 86, 64), 6.0)
    k.part("Floor", (w - 1, 0.3, d - 1), cf(0, 0, 0), (84, 68, 52), "WoodPlanks", vary=0)
    k.part("Runner", (4.6, 0.12, 14), cf(0, 0.2, d / 2 - 12), OXBLOOD, "Fabric", vary=4)
    for i in range(6):
        z = -d / 2 + 5.0 + i * (d - 10) / 5
        for x in (-1, 1):
            post(k, x * 6.6, 0, wall + 5.6, z, 1.15, WARMWOOD, (2.2, 6.6, 7.4, 12.4))
            k.bar("Brace", (x * 6.6, wall + 1.2, z), (x * (w / 2 - 0.4), wall - 0.6, z), 0.5, 0.7, OLDWOOD)
        k.bar("CrossBeam", (-w / 2 + 0.6, wall + 3.4, z), (w / 2 - 0.6, wall + 3.4, z), 0.9, 1.0, OLDWOOD, shadow=True) if i % 1 == 0 and abs(z) < 99 else None
        k.bar("KingPost", (0, wall + 3.8, z), (0, wall + rise, z), 0.6, 0.6, OLDWOOD)
    for x in (-1, 1):
        for z0, z1 in ((-23, -9.5), (-7, 6.5), (9, 19)):
            bench(k, x * 9.9, z0, z1, 3.0)
        for i, z in enumerate((-15, -1, 13)):
            cloth(k, cf(x * (w / 2 - 0.5), wall - 0.6, z, 0, x * 90, 0), 7.0, 4.6, (OXBLOOD, mix(OXBLOOD, OCHRE, 0.5), OXBLOOD, mix(OXBLOOD, TAR, 0.3)), 5)
    hearth(k, -9.0, 14.0)
    for x, z in ((-6.6, 21), (6.6, 21), (0, 4.0)):
        lamp(k, cf(x * 0.72, 7.6, z), 0.9, 18)
    # the high seat, an ox hide over it; seed chests in dated rows
    s = k.sub("HighSeat", cf(0, 0, d / 2 - 4.0))
    s.part("Dais", (13, 0.7, 6), cf(0, 0.35, 0), OLDWOOD, "WoodPlanks", solid=True, shadow=True)
    s.part("Seat", (4.6, 0.4, 2.8), cf(0, 2.6, 0.6), WARMWOOD, "WoodPlanks", solid=True, shadow=True)
    s.part("SeatBack", (4.6, 6.2, 0.4), cf(0, 4.6, 2.0), WARMWOOD, "Wood", shadow=True)
    s.part("Hide", (3.6, 5.0, 0.2), cf(0.1, 4.5, 1.7, 0, 0, 3), HIDE, "Fabric")
    s.part("Hide", (3.4, 0.2, 2.6), cf(0.1, 2.9, 0.4, 3), HIDE, "Fabric")
    for x in (-1, 1):
        s.part("SeatPost", (0.7, 9.4, 0.7), cf(x * 2.7, 5.2, 2.0), OXBLOOD, "Wood", shadow=True)
        s.part("SeatArm", (0.5, 0.4, 3.0), cf(x * 2.3, 4.2, 0.6), OXBLOOD, "Wood")
    horns(s, cf(0, 9.0, 1.8), 0.95)
    for i in range(4):
        x = (-1, 1)[i % 2] * 8.4
        chest(k, cf(x, 0.1, d / 2 - 9.2 + (i // 2) * 2.6, 0, 90, 0), open_=i == 1)
    for i in range(7):
        sack(k, cf(9.4 + (i % 2) * 1.2 - (i // 4) * 0.4, 0.1, 21.2 + (i % 4) * 1.7, 0, i * 40, 0), 1.0 if i % 3 else 0.85, mix(SACK, LINEN, 0.2))
    k.contact(CF(), 34, strength=0.1)


def seed_shed(k: Kit, w=9.0, d=11.0):
    """Store on four staddle stones: mice cannot climb past the caps."""
    wall, rise = 6.0, 5.6
    up = 2.6
    for x in (-1, 1):
        for z in (-1, 1):
            k.part("Staddle", (1.1, up + 0.6, 1.1), cf(x * (w / 2 - 1), up / 2 - 0.5, z * (d / 2 - 1), 0, 12, 0), STONE, "Rock", shadow=True)
            k.part("StaddleCap", (0.4, 2.2, 2.2), cf(x * (w / 2 - 1), up - 0.2, z * (d / 2 - 1), rz=90), DARKSTONE, "Slate", "Cylinder", shadow=True)
    k.part("Deck", (w, 0.5, d), cf(0, up + 0.2, 0), OLDWOOD, "WoodPlanks", shadow=True)
    prof = [(w / 2, up + wall), (0, up + wall + rise)]
    for x in (-1, 1):
        k.part("Wall", (0.4, wall, d), cf(x * w / 2, up + wall / 2, 0), mix(TAR, WARMWOOD, 0.45), "WoodPlanks", shadow=True)
        for i in (0, 3):
            k.part("Stud", (0.35, wall, 0.5), cf(x * (w / 2 + 0.3), up + wall / 2, (i - 1.5) * d / 3.4), TAR, "Wood", shadow=True)
        k.part("Jamb", (0.4, 4.4, 0.5), cf(x * 1.6, up + 2.5, -d / 2 - 0.3), OXBLOOD, "Wood")
        k.bar("BargeBoard", (x * (w / 2 + 1.5), up + wall - 1.7, -d / 2 - 1.1), (0, up + wall + rise + 1.0, -d / 2 - 1.1), 0.25, 0.9, OXBLOOD, up=(0, 0, 1), roll=90, shadow=True)
    for z in (-1, 1):
        gable(k, w, z * d / 2, prof, 1.8 if z < 0 else 3.0, mix(TAR, WARMWOOD, 0.4), "WoodPlanks")
    k.part("ShedDoor", (2.8, 4.2, 0.3), cf(0, up + 2.4, -d / 2 - 0.35), WARMWOOD, "WoodPlanks", shadow=True)
    k.part("DoorBar", (3.6, 0.35, 0.3), cf(0, up + 2.6, -d / 2 - 0.6), IRON, "CorrodedMetal")
    for i in range(4):
        k.part("Step", (2.6, 0.24, 0.7), cf(0, 0.35 + i * 0.68, -d / 2 - 2.6 + i * 0.62), GREYWOOD, "WoodPlanks", shadow=True)
    thatch(k, w / 2, up + wall, up + wall + rise, -d / 2 - 1.0, d / 2 + 1.0, 3, 0, 2, 0.35, 1.3)
    k.hull((w + 0.5, up + wall, d + 0.5), cf(0, (up + wall) / 2, 0))


def ox(k: Kit, at: CF, tone=HIDE, down=False):
    """A working ox: heavy shoulder, low head, wide horns."""
    y = 1.3 if down else 3.3
    P = lambda n, size, c, col=tone, kind="Block", **kw: k.part(n, size, at * cf(*c), col, "Fabric", kind, **{"shadow": True, "vary": 4, **kw})
    P("OxBody", (4.6, 2.7, 2.7), (0, y, 0.6, 0, 90, 0), kind="Cylinder")
    P("OxShoulder", (3.0, 3.0, 3.0), (0, y + 0.25, -1.3), kind="Ball")
    P("OxRump", (2.7, 2.7, 2.7), (0, y, 2.7), kind="Ball")
    P("OxNeck", (1.5, 1.7, 2.2), (0, y + 0.1, -3.0, -14))
    P("OxHead", (1.15, 1.2, 1.9), (0, y - 0.2, -4.5, -28), mix(tone, TAR, 0.2))
    P("OxMuzzle", (0.95, 0.8, 0.7), (0, y - 0.65, -5.3, -28), mix(tone, LINEN, 0.5))
    P("OxTail", (0.2, 2.4, 0.2), (0.1, y - 0.6, 4.05, -8), TAR)
    for x in (-1, 1):
        k.chain("OxHorn", [at.point(p) for p in ((x * 0.5, y + 0.3, -4.0), (x * 1.5, y + 0.5, -4.2), (x * 2.0, y + 1.3, -4.5))], 0.32, 0.12, BONE, "SmoothPlastic", "Cylinder")
        P("OxEar", (0.8, 0.12, 0.4), (x * 0.9, y - 0.05, -3.9, 0, x * -20, x * -15))
        for z in (-1.6, 2.6):
            P("OxLeg", (0.7, 2.7, 0.75) if not down else (0.7, 0.8, 2.0), (x * 0.8, 1.3 if not down else 0.4, z if not down else z - 0.9), mix(tone, TAR, 0.25))
    k.hull((2.8, 4.5, 8.5), at * cf(0, 2.2, -0.6))


def byre(k: Kit, w=36.0, d=15.0):
    """Long and low, open to the yard, warm with animals."""
    wall, rise = 6.4, 6.0
    # the ridge runs along X here: build the roof in a turned frame
    t = k.sub("ByreRoof", cf(ry=90))
    thatch(t, d / 2, wall, wall + rise, -w / 2 - 1.2, w / 2 + 1.2, 6, 0.6, 2, 0.35, 1.6)
    for z in (-1, 1):
        gable(t, d, z * w / 2, [(d / 2, wall), (0, wall + rise)], 1.9, mix(TAR, OLDWOOD, 0.5), "WoodPlanks")
    for i in range(5):
        k.part("BackWall", (w / 5 * 0.98, wall, 0.5), cf((i + 0.5) * w / 5 - w / 2, wall / 2, d / 2), mix(TAR, OLDWOOD, k.r(0.2, 0.7)), "WoodPlanks", shadow=True)
    for i in range(6):
        x = -w / 2 + 0.6 + i * (w - 1.2) / 5
        k.bar("Pillar", (x, -0.6, -d / 2), (x, wall + 0.3, -d / 2), 0.8, 0.8, OLDWOOD, solid=True, shadow=True)
        k.part("Stall", (0.3, 3.8, d * 0.55), cf(x, 1.9, d * 0.16), GREYWOOD, "WoodPlanks", shadow=True, solid=True)
    k.bar("PaintedBand", (-w / 2, wall, -d / 2 - 0.45), (w / 2, wall, -d / 2 - 0.45), 0.3, 1.0, OXBLOOD, shadow=True)
    k.part("Straw", (w - 1, 0.25, d - 0.5), cf(0, 0.1, 0), HAY, "Grass", vary=3)
    for i, (x, z, yaw, tone, down) in enumerate(((-10.6, -0.5, 6, HIDE, False), (-3.4, 1.4, -8, (66, 48, 38), True), (10.6, -0.2, -4, (122, 88, 58), False))):
        ox(k, cf(x, 0.2, z, 0, yaw, 0), tone, down)
        k.part("NameBoard", (2.6, 0.7, 0.16), cf(x, wall - 1.3, -d / 2 - 0.3), PALEWOOD, "Wood")
        for q in range(4):
            k.part("Rune", (0.08, 0.44, 0.06), cf(x - 0.8 + q * 0.5, wall - 1.3, -d / 2 - 0.42, 0, 0, k.r(-30, 30)), TAR, "SmoothPlastic")
    for i in range(5):
        k.part("Hay", (k.r(2, 3),) * 3, cf(3.6 + k.r(-1.6, 1.6), k.r(0, 0.7), 4 + k.r(-1.5, 1.5)), HAY, "Grass", "Ball", shadow=False)
    lamp(k, cf(3.6, 4.4, -4), 1.0, 20)
    k.hull((w, wall + 2, 0.8), cf(0, wall / 2, d / 2))
    for x in (-1, 1):
        k.hull((0.8, wall + 2, d), cf(x * w / 2, wall / 2, 0))


# ------------------------------------------------------------------ Hollowness
def dry_wall(k: Kit, a, b, h, thick, courses=3, step=2.6, color=STONE, solid=True):
    """Rough courses between two local points, leaning in a little."""
    L = length(sub(b, a))
    c = look_at(a, b)
    n = max(1, round(L / step))
    for r in range(courses):
        y, t = (r + 0.5) * h / courses, thick * (1 - 0.1 * r)
        for i in range(n):
            s = L / n * k.r(0.86, 1.3)
            k.part("WallStone", (t * k.r(0.85, 1.08), h / courses * k.r(0.85, 1.35), s), c * cf(k.r(-0.12, 0.12), y, -(i + 0.5 + 0.5 * (r % 2) * (0 if i == n - 1 else 1)) * L / n, k.r(-9, 9), k.r(-9, 9), k.r(-13, 13)),
                   mix(color, k.rng.choice((DARKSTONE, (96, 90, 80), BASALT)), k.r(0, 0.9)), k.rng.choice(("Slate", "Rock", "Granite")), k.rng.choice(("Block", "Block", "Wedge")) if r == courses - 1 else "Block", shadow=True, vary=12)
    if solid:
        k.hull((thick, h, L), c * cf(0, h / 2, -L / 2))


def turf_roof(k: Kit, half, eave, rise, z0, z1, bays, segs=4, snow=0.4, over=1.4, wild=True):
    """Barrel of sod, like the back of a hill. Returns the half profile."""
    prof = [((half + over) * math.cos(math.radians(a)), eave - 0.6 + (rise + 0.6) * math.sin(math.radians(a))) for a in (0, *(12 + 78 * (i + 1) / segs for i in range(segs)))]
    prof[-1] = (0, eave + rise)
    for x in (-1, 1):
        for p, q in zip(prof, prof[1:]):
            slab(k, "RoofBoards", (x * p[0], p[1] - 0.35), (x * q[0], q[1] - 0.35), z0, z1, 0.4, mix(OLDWOOD, TAR, 0.2), "WoodPlanks", shadow=True)
    for b in range(bays):
        a, c = z0 + (z1 - z0) * b / bays, z0 + (z1 - z0) * (b + 1) / bays
        for x in (-1, 1):
            for i, (p, q) in enumerate(zip(prof, prof[1:])):
                t = k.r(0.9, 1.25)
                tone = mix(SOD, (74, 64, 50), k.r(0, 0.7))
                out = 1.03
                slab(k, "Turf", (x * p[0] * out, p[1] + 0.25), (x * q[0] * (out if i < segs - 1 else 1), q[1] + 0.3), a - 0.3, c + 0.3, t, tone, "LeafyGrass" if k.rng.random() < 0.75 else "Ground", shadow=i == 0, vary=7)
                if k.rng.random() < snow * (0.5 + i / segs):
                    u = k.r(0, 0.4)
                    e = lerp((*p, 0), (*q, 0), u)
                    slab(k, "Snow", (x * e[0] * out, e[1] + 0.8), (x * q[0], q[1] + 0.88), a + k.r(-0.2, 1.2), c - k.r(-0.2, 1.2), 0.4, SNOW, "Snow", shadow=False, vary=4)
        if wild:
            for i in range(1):  # last year's grass stands along the back
                x = k.r(-0.5, 0.5) * half
                k.part("Blade", (0.06, k.r(0.9, 1.9), 0.1), cf(x, under(prof, x) + 1.2, k.r(a, c), k.r(-18, 18), k.r(0, 180), k.r(-18, 18)), OCHRE, "Fabric", shadow=False)
    return prof


def smoke_hood(k: Kit, at: CF, s=1.0, big=True):
    """Little roofed louvre over a fire, smoking."""
    for x in (-1, 1):
        for z in (-1, 1):
            k.part("HoodPost", (0.4 * s, 3.4 * s, 0.4 * s), at * cf(x * 1.3 * s, 1.0 * s, z * 1.3 * s), OLDWOOD, "Wood", shadow=True)
        k.part("HoodRoof", (2.7 * s, 0.35 * s, 4.4 * s), at * cf(x * 1.05 * s, 3.1 * s, 0, 0, 0, -x * 35), SLATE, "Slate", shadow=True)
        k.part("HoodSnow", (1.7 * s, 0.3 * s, 3.6 * s), at * cf(x * 0.8 * s, 3.55 * s, 0, 0, 0, -x * 35), SNOW, "Snow", shadow=False, vary=4)
    k.part("Louvre", (2.4 * s, 1.0 * s, 2.4 * s), at * cf(0, 0.3 * s, 0), TAR, "WoodPlanks", shadow=True)
    p = k.part("SmokeHole", (0.5, 0.5, 0.5), at * cf(0, 1.8 * s, 0), (20, 20, 20), "SmoothPlastic", alpha=1.0, vary=0, shadow=False)
    chimney(p, 1.0 if big else 0.6)


def chimney(host: Inst, s=1.0, rate=4.0):
    """A column of smoke that leans with the wind."""
    host.add(Inst("ParticleEmitter", "Smoke", Texture="rbxasset://textures/particles/smoke_main.dds", Rate=rate, Lifetime=(9, 14), Speed=(3.2, 4.4), SpreadAngle=(6, 6),
                  Size=[(0, 1.4 * s), (0.4, 5.0 * s, 1), (1, 11.0 * s, 2)], RotSpeed=(-12, 12), Rotation=(0, 360), Color=(126, 128, 134), LightInfluence=1.0,
                  Transparency=[(0, 1), (0.08, 0.62), (0.5, 0.82), (1, 1)], Acceleration=(0.5, 0.05, 0.25)))


def cot(k: Kit, at: CF, blanket, someone=False):
    k.part("CotFrame", (3.0, 0.4, 6.4), at * cf(0, 1.1, 0), WARMWOOD, "WoodPlanks", shadow=True)
    for z in (-1, 1):
        k.part("CotEnd", (3.0, 2.0, 0.3), at * cf(0, 1.0, z * 3.1), OLDWOOD, "WoodPlanks", shadow=True)
    k.part("Straw", (2.7, 0.5, 6.0), at * cf(0, 1.45, 0), HAY, "Fabric", vary=4)
    k.part("Pillow", (0.8, 2.0, 0.8), at * cf(0, 1.95, 2.3, 0, 0, 90), LINEN, "Fabric", "Cylinder", vary=4)
    if someone:  # only the shape under the wool: they are asleep
        k.part("Blanket", (4.2, 1.5, 1.5), at * cf(0, 1.75, -0.6, 0, 90, 3), blanket, "Fabric", "Cylinder", shadow=True, vary=4)
        k.part("Blanket", (2.9, 0.4, 4.6), at * cf(0, 1.75, -0.6), blanket, "Fabric", vary=4)
    else:
        k.part("Blanket", (2.6, 0.55, 1.6), at * cf(0, 1.95, -2.0), blanket, "Fabric", vary=4)
    k.hull((3.0, 2.0, 6.4), at * cf(0, 1.0, 0))


def hollowness_hall(k: Kit, w=27.0, d=44.0):
    wall, rise = 6.6, 9.0
    prof = turf_roof(k, w / 2, wall, rise, -d / 2 - 0.6, d / 2 + 0.6, 7, 4, 0.5)
    shell(k, w, d, [prof[0], prof[2], prof[-1]], wall, thick=2.2)
    for x in (-1, 1):
        dry_wall(k, (x * w / 2, -0.8, -d / 2), (x * w / 2, -0.8, d / 2), wall + 0.8, 2.4, 3, 3.0, solid=False)
        dry_wall(k, (x * (w / 2 + 0.4), -0.8, -d / 2), (x * 3.8, -0.8, -d / 2), wall + 0.8, 2.4, 4, 2.4, solid=False)
    dry_wall(k, (-w / 2, -0.8, d / 2), (w / 2, -0.8, d / 2), wall + 0.8, 2.4, 3, 3.0, solid=False)
    for z, door in ((-d / 2, 7.6), (d / 2, 0)):  # the tympanum over the stones
        n = 12
        for i in range(n):
            x = (i + 0.5) * w / n - w / 2
            low, top = (8.8 if abs(x) < door / 2 else wall - 0.4), under(prof, abs(x) + 0.8) + 0.1
            if top - low > 0.2:
                k.part("GablePlank", (w / n * 0.97, top - low, 0.5), cf(x, (top + low) / 2, z), mix(GREYWOOD, WARMWOOD, k.r(0, 0.8)), "WoodPlanks", shadow=True)
    # porch: two crooked uprights and a sod hood
    for x in (-1, 1):
        k.chain("PortalPost", [(x * 4.4, -0.8, -d / 2 - 4.2), (x * 4.6, 4, -d / 2 - 4.4), (x * 3.7, 9.2, -d / 2 - 4.2)], 1.0, 0.8, GREYWOOD, solid=False, shadow=True)
        k.hull((1.2, 8, 1.2), cf(x * 4.5, 4, -d / 2 - 4.3))
        slab(k, "Turf", (x * 5.6, 8.0), (0, 11.0), -d / 2 - 5.6, -d / 2 + 0.5, 1.0, SOD, "LeafyGrass", shadow=True)
        slab(k, "RoofBoards", (x * 5.3, 7.4), (0, 10.4), -d / 2 - 5.4, -d / 2 + 0.5, 0.3, OLDWOOD, "WoodPlanks", shadow=True)
        cloth(k, cf(x * 2.7, 8.6, -d / 2 + 0.4), 2.2, 7.8, (LINEN, mix(LINEN, YOLK, 0.4)), 3)
    k.part("Lintel", (9.6, 1.0, 1.2), cf(0, 8.9, -d / 2 - 4.2), OLDWOOD, "Wood", shadow=True)
    k.part("DoorStone", (7.4, 0.3, 5.0), cf(0, -0.02, -d / 2 - 2.6, 0, -2, 0), DARKSTONE, "Slate")
    for z, s in ((-12, 0.9), (1.5, 1.2), (14, 0.9)):
        smoke_hood(k, cf(0, wall + rise + 0.6, z), s, s > 1)
    # inside: a hall turned into a sickroom
    lining(k, w, d, wall, prof, (124, 100, 74), 7.6, 8.8, 1.8)
    k.part("Floor", (w - 2, 0.3, d - 2), cf(0, 0, 0), (92, 78, 62), "WoodPlanks", vary=0)
    for i in range(5):
        z = -d / 2 + 5 + i * (d - 10) / 4
        for x in (-1, 1):
            post(k, x * 5.6, 0, under(prof, 5.6) - 0.6, z, 0.95, GREYWOOD, (4.4,), YOLK)
        k.bar("CrossBeam", (-w / 2 + 1, wall + 2.4, z), (w / 2 - 1, wall + 2.4, z), 0.7, 0.8, OLDWOOD, shadow=True)
    wool = ((122, 104, 74), YOLK, (104, 108, 104), (128, 82, 58), (150, 140, 118))
    for i in range(10):
        x, z = (-1, 1)[i % 2], -16.4 + (i // 2) * 7.6
        if i == 9:
            continue  # her chair stands where the last bed would
        cot(k, cf(x * 9.7, 0.1, z, 0, -x * 90, 0), wool[i % 5], someone=i not in (2, 5))
        if i % 3 == 0:
            cloth(k, cf(x * 9.0, wall + 1.4, z + 3.8), 5.4, 5.6, (LINEN, mix(LINEN, STONE, 0.15)), 4)
    hearth(k, -9.0, 6.0, 2.4, 32)
    hearth(k, 5.0, 4.6, 1.8, 24, False)
    c = k.sub("ThyrasChair", cf(8.6, 0.1, 14.6, 0, 60, 0))
    c.part("Seat", (2.4, 0.3, 2.2), cf(0, 1.8, 0), WARMWOOD, "WoodPlanks", solid=True, shadow=True)
    c.part("SeatBack", (2.4, 3.4, 0.3), cf(0, 3.4, 1.0, -8), WARMWOOD, "Wood", shadow=True)
    c.part("Blanket", (2.6, 0.2, 2.0), cf(0.2, 2.02, -0.2, 6, 0, 3), YOLK, "Fabric")
    for x in (-1, 1):
        for z in (-0.9, 0.9):
            c.part("ChairLeg", (0.25, 1.8, 0.25), cf(x, 0.9, z), OLDWOOD, "Wood")
    b = k.sub("Basin", cf(-3.4, 0.1, 15.6))
    for a in range(3):
        b.bar("StoolLeg", cf(ry=a * 120).point((0.2, 1.8, 0)), cf(ry=a * 120).point((1.0, 0, 0)), 0.24, 0.24, OLDWOOD, kind="Cylinder")
    b.part("Stool", (0.25, 2.2, 2.2), cf(0, 1.9, 0, rz=90), WARMWOOD, "Wood", "Cylinder", solid=True, shadow=True)
    b.part("BasinBowl", (0.7, 1.9, 1.9), cf(0, 2.3, 0, rz=90), (120, 84, 52), "Metal", "Cylinder", shadow=True)
    b.part("Water", (0.06, 1.65, 1.65), cf(0, 2.64, 0, rz=90), (112, 128, 134), "Glass", "Cylinder", alpha=0.2, vary=0, Reflectance=0.12)
    b.part("Towel", (0.9, 0.1, 1.5), cf(1.0, 2.1, 0.3, 0, 20, -38), LINEN, "Fabric")
    for i in range(3):  # wood that was not there in autumn is stacked to the beam now
        for j in range(4):
            k.bar("Firewood", (3.4 + j * 0.8, 0.4 + i * 0.75, 18.4), (3.4 + j * 0.8, 0.4 + i * 0.75, 20.8), 0.75, 0.75, mix(OLDWOOD, PALEWOOD, k.r(0, 0.7)), kind="Cylinder")
    for i in range(9):  # herbs to dry
        x = k.r(-4.6, 4.6)
        k.part("Herbs", (0.5, 1.5, 0.5), cf(x, wall + 1.2, -d / 2 + 5 + (i % 4) * (d - 10) / 4 + 0.6, k.r(-6, 6), k.r(0, 90), 184), mix((90, 98, 62), YOLK, k.r(0, 0.7)), "LeafyGrass", "Corner", shadow=False)
    for x, z in ((-5.6, 12.5), (5.6, 20)):
        lamp(k, cf(x * 0.7, 6.4, z), 0.9, 18)
    k.contact(CF(), 26, strength=0.12)


def turf_hut(k: Kit, w=11.0, d=13.0, wall=4.4, rise=4.6, lit=False):
    """Small round-backed house of stone and sod."""
    prof = turf_roof(k, w / 2, wall, rise, -d / 2 - 0.5, d / 2 + 0.5, 3, 3, 0.45, 1.0)
    for x in (-1, 1):
        dry_wall(k, (x * w / 2, -0.8, -d / 2), (x * w / 2, -0.8, d / 2), wall + 0.8, 1.7, 2, 3.0, solid=False)
        dry_wall(k, (x * w / 2, -0.8, -d / 2), (x * 2.0, -0.8, -d / 2), wall + 0.8, 1.7, 2, 2.0, solid=False)
        k.part("Jamb", (0.6, 5.2, 0.8), cf(x * 1.9, 2.4, -d / 2 - 0.7), OLDWOOD, "Wood", shadow=True)
    dry_wall(k, (-w / 2, -0.8, d / 2), (w / 2, -0.8, d / 2), wall + 0.8, 1.7, 2, 3.0, solid=False)
    for z in (-1, 1):
        for i in range(6):
            x = (i + 0.5) * w / 6 - w / 2
            low, top = wall - 0.5, under(prof, abs(x) + w / 12) + 0.1
            k.part("GablePlank", (w / 6 * 0.97, max(0.3, top - low), 0.4), cf(x, (top + low) / 2, z * d / 2), mix(GREYWOOD, OLDWOOD, k.r(0, 0.8)), "WoodPlanks", shadow=True)
    k.part("Lintel", (4.8, 0.7, 1.0), cf(0, 5.0, -d / 2 - 0.7), OLDWOOD, "Wood", shadow=True)
    k.part("HutDoor", (3.2, 4.8, 0.3), cf(0, 2.3, -d / 2 - 0.3), WARMWOOD, "WoodPlanks", shadow=True)
    if lit:
        k.part("Gap", (0.12, 4.2, 0.08), cf(1.45, 2.3, -d / 2 - 0.5), (236, 146, 66), "Neon", vary=0, shadow=False)
        g = k.part("DoorGlow", (0.3, 0.3, 0.3), cf(0.6, 1.8, -d / 2 - 2.6), (0, 0, 0), "SmoothPlastic", alpha=1.0, vary=0, shadow=False)
        g.add(Inst("PointLight", "Glow", Color=WARM, Brightness=1.0, Range=14, Shadows=False))
        g.tags.append("Flicker")
    smoke_hood(k, cf(0, wall + rise + 0.4, 1.5), 0.6, False)
    k.hull((w + 1.4, wall + 1, d + 1.4), cf(0, wall / 2, 0))
    k.hull((w * 0.6, rise, d), cf(0, wall + rise / 2, 0))
    k.contact(CF(), max(w, d) * 0.7, strength=0.14)


def washing(k: Kit, pts, ground):
    """Line of linen between forked poles. pts are world (x, z)."""
    tops = []
    for x, z in pts:
        y = ground(x, z)
        t = (x + k.r(-0.3, 0.3), y + 8.2 + k.r(-0.5, 0.5), z + k.r(-0.3, 0.3))
        k.bar("LinePole", (x, y - 0.8, z), t, 0.34, 0.34, GREYWOOD, kind="Cylinder", shadow=True)
        tops.append(t)
    for a, b in zip(tops, tops[1:]):
        L = length(sub(b, a))
        line = k.rope(a, b, 0.5, 8, 0.09)
        yaw = math.degrees(math.atan2(-(b[2] - a[2]), b[0] - a[0]))
        u = 1.0
        while u < L - 2.4:
            w = k.rng.choice((1.6, 2.8, 3.8))
            f = (u + w / 2) / L
            if f > 0.96:
                break
            i = min(int(f * 8), 7)
            p = lerp(line[i], line[i + 1], f * 8 - i)
            h = k.r(3.0, 5.0) if w > 2 else k.r(1.6, 2.6)
            tone = k.rng.choice((LINEN, LINEN, mix(LINEN, STONE, 0.15), YOLK if w < 2 else mix(LINEN, YOLK, 0.25)))
            swing = k.r(4, 13)  # all of it leans with the same wind
            n = 2 if w > 2 else 1
            for q in range(n):
                k.part("Linen", (w / n * 1.03, h, 0.09), cf(*p, 0, yaw, 0) * cf((q + 0.5) * w / n - w / 2, 0, 0, swing, (-1) ** q * 9, 0) * cf(0, -h / 2, 0), tone, "Fabric", shadow=True, vary=3)
            u += w + k.r(0.4, 1.6)


# ------------------------------------------------------------------ Ternholt
def slates(k: Kit, half, eave, rise, z0, z1, bays, rows, over=1.3, snow=0.2, tone=SLATE):
    """Steep slate in courses, with the ridge capped in driftwood."""
    e = (half + over, eave - over * rise / half)
    for x in (-1, 1):
        slab(k, "RoofBoards", (x * e[0], e[1] - 0.25), (0, eave + rise - 0.25), z0, z1, 0.3, mix(SILVER, TAR, 0.5), "WoodPlanks", shadow=True)
        for b in range(bays):
            a, c = z0 + (z1 - z0) * b / bays, z0 + (z1 - z0) * (b + 1) / bays
            for i in range(rows):
                p, q = lerp((*e, 0), (0, eave + rise, 0), i / rows - 0.015), lerp((*e, 0), (0, eave + rise, 0), min(1, (i + 1) / rows + 0.02))
                o = (0.34, 0.12)
                slab(k, "SlateCourse", (x * (p[0] + o[0]), p[1] + o[0]), (x * (q[0] + o[1]), q[1] + o[1]), a + 0.04, c - 0.04, 0.26, mix(tone, (92, 96, 104), k.r(0, 0.8)), "Slate", shadow=i == 0, vary=9)
            if k.rng.random() < snow:
                p, q = lerp((*e, 0), (0, eave + rise, 0), k.r(0.5, 0.75)), (0.1, eave + rise)
                slab(k, "Snow", (x * (p[0] + 0.5), p[1] + 0.5), (x * (q[0] + 0.3), q[1] + 0.3), a + k.r(0, 1), c - k.r(0, 1), 0.3, SNOW, "Snow", shadow=False, vary=4)
    k.bar("RidgeCap", (0, eave + rise + 0.5, z0 - 0.4), (0, eave + rise + 0.5, z1 + 0.4), 0.9, 0.6, SILVER, "Wood", shadow=True)


def tern(k: Kit, at: CF, s=1.0):
    """Ridge-end finial: a sea bird about to drop, cut from two boards."""
    k.bar("Finial", at.point((0, -1 * s, 0)), at.point((0, 2.6 * s, -0.9 * s)), 0.35 * s, 0.6 * s, SILVER, "Wood", shadow=True)
    for x in (-1, 1):
        k.chain("FinialWing", [at.point(p) for p in ((0, 2.2 * s, -0.7 * s), (x * 1.7 * s, 3.5 * s, 0), (x * 3.4 * s, 3.1 * s, 1.0 * s))], 0.5 * s, 0.16 * s, SILVER, "Wood", "Block", shadow=True)
    k.bar("FinialBeak", at.point((0, 2.5 * s, -0.8 * s)), at.point((0, 2.0 * s, -2.4 * s)), 0.3 * s, 0.36 * s, SEA_BLUE, "Wood")


def stilts(k: Kit, w, d, foot, y=-0.4, nx=2, nz=3, t=0.8, brace=True, only=None):
    """Legs down to whatever is below. foot(local x, local z) -> local ground height."""
    legs = {}
    for i in range(nx):
        for j in range(nz):
            x, z = (i / (nx - 1) - 0.5) * w, (j / (nz - 1) - 0.5) * d
            if only and not only(x, z):
                continue
            g = foot(x * 1.06, z * 1.04)
            if g > y - 0.8:
                continue
            k.bar("Stilt", (x * 1.06, g - 1.2, z * 1.04), (x, y, z), t, t, mix(SILVER, TAR, k.r(0, 0.5)), kind="Cylinder", solid=True, shadow=True)
            legs[i, j] = (x, z, g)
    if brace:
        for (i, j), (x, z, g) in legs.items():
            for o in ((i + 1, j), (i, j + 1)):
                if o in legs and y - max(g, legs[o][2]) > 3.5:
                    a, b, h = legs[o]
                    top, low = y - 0.6, max(g, h) + 1.0
                    span = min(top - low, 10)
                    k.bar("StiltBrace", (x, top, z), (a, top - span, b), 0.3, 0.42, SILVER, "Wood", shadow=True)
                    k.bar("StiltBrace", (x, top - span, z), (a, top, b), 0.3, 0.42, SILVER, "Wood", shadow=True)


def ternholt_hall(k: Kit, foot, w=21.0, d=40.0):
    """Narrow and tall as a ship on end; the far half stands out over the drop."""
    wall, rise = 9.5, 19.0
    prof = [(w / 2, wall), (0, wall + rise)]
    shell(k, w, d, prof, wall)
    k.hull((w + 1, 1.0, d + 1), cf(0, -0.3, 0), "WalkDeck")
    for i in range(20):
        k.part("FloorPlank", (w + 1, 0.4, d / 20 * 0.95), cf(k.r(-0.2, 0.2), 0.0, (i + 0.5) * d / 20 - d / 2), mix(SILVER, WARMWOOD, k.r(0.2, 0.8)), "WoodPlanks", shadow=i % 2 == 0)
    for x in (-1, 0, 1):
        k.bar("FloorBeam", (x * w / 2.1, -0.75, -d / 2 - 0.8), (x * w / 2.1, -0.75, d / 2 + 1.4), 0.8, 1.0, mix(SILVER, TAR, 0.4), shadow=True)
    stilts(k, w * 0.95, d * 0.97, foot, -1.0, 3, 5, 1.1)
    for x in (-1, 1):
        for i in range(18):
            z = (i + 0.5) * d / 18 - d / 2
            k.part("Board", (0.45, wall + 0.6, d / 18 * 0.94), cf(x * w / 2, wall / 2 + 0.1, z), mix(SILVER, GREYWOOD, k.r(0, 1)), "WoodPlanks", shadow=True)
        k.bar("WallRail", (x * (w / 2 + 0.3), 4.6, -d / 2), (x * (w / 2 + 0.3), 4.6, d / 2), 0.25, 0.5, mix(SILVER, TAR, 0.4))
    for z, door in ((-d / 2, 6.0), (d / 2, 0)):
        gable(k, w, z, prof, 1.5, mix(SILVER, GREYWOOD, 0.4), "WoodPlanks", door)
        s = math.copysign(1, z)
        for x in (-1, 1):
            k.bar("BargeBoard", (x * (w / 2 + 1.5), wall - 2.7, z + s * 1.5), (0, wall + rise + 0.6, z + s * 1.5), 0.3, 1.1, SEA_BLUE, up=(0, 0, 1), roll=90, shadow=True)
        for y in (wall + 0.3, wall + 7):
            half = (w / 2) * (1 - (y - wall) / rise)
            k.bar("WallRail", (-half, y, z + s * 0.35), (half, y, z + s * 0.35), 0.25, 0.7, SEA_BLUE, "Wood", shadow=True)
        tern(k, cf(0, wall + rise + 0.6, z + s * 1.4, 0, 0 if s < 0 else 180, 0), 1.2)
        for x in ((-3.1, 0, 3.1) if z > 0 else ()):  # lit windows, seen from the beach
            k.part("Window", (1.5, 2.6, 0.12), cf(x, wall + 3.4, z + 0.36), (240, 158, 78), "Neon", vary=0, shadow=False)
            k.part("WindowBar", (0.16, 2.8, 0.2), cf(x, wall + 3.4, z + 0.46), TAR, "Wood")
            k.part("WindowBar", (1.7, 0.16, 0.2), cf(x, wall + 3.4, z + 0.46), TAR, "Wood")
    slates(k, w / 2, wall, rise, -d / 2 - 1.4, d / 2 + 1.4, 5, 6)
    # a second, smaller roof standing out of the first
    lantern = k.sub("Lantern", cf(0, wall + rise * 0.72, 2))
    for x in (-1, 1):
        lantern.part("Board", (0.35, 6.4, 9), cf(x * 2.9, 2.0, 0), SILVER, "WoodPlanks", shadow=True)
    for z in (-1, 1):
        gable(lantern, 5.8, z * 4.5, [(2.9, 5.0), (0, 11)], 1.45, SILVER, "WoodPlanks")
    slates(lantern, 2.9, 5.0, 6.4, -5.3, 5.3, 2, 3, 0.8)
    tern(lantern, cf(0, 11.8, -5.2), 0.9)
    p = lantern.part("SmokeHole", (0.5, 0.5, 0.5), cf(0, 6, 5.2), (20, 20, 20), "SmoothPlastic", alpha=1.0, vary=0, shadow=False)
    chimney(p, 0.8)
    for x in (-1, 1):
        k.part("PortalPost", (0.9, 9.6, 1.1), cf(x * 3.4, 4.4, -d / 2 - 0.4), SEA_BLUE, "Wood", shadow=True)
        k.part("DoorLeaf", (0.3, 8.3, 2.9), cf(x * 3.0, 4.2, -d / 2 + 1.9, 0, x * 5, 0), GREYWOOD, "WoodPlanks", shadow=True)
        cloth(k, cf(x * 6.7, wall + 0.2, -d / 2 - 0.6), 2.2, 7.6, (SEA_BLUE, mix(SEA_BLUE, SAIL, 0.25)), 3)
    k.part("Lintel", (8.6, 1.0, 1.4), cf(0, 9.0, -d / 2 - 0.4), SILVER, "Wood", shadow=True)
    lining(k, w, d, wall, prof, (120, 114, 104), 6.0)
    # inside: supper table, grain drying under the roof
    for i in range(5):
        z = -d / 2 + 4 + i * (d - 8) / 4
        for x in (-1, 1):
            post(k, x * 6.4, 0, under(prof, 6.4) - 0.3, z, 0.9, SILVER, (3.0, 8.0), SEA_BLUE)
            k.bar("Brace", (x * 6.4, wall + 1, z), (x * 2.2, wall + 5.4, z), 0.4, 0.55, SILVER, shadow=False)
        k.bar("CrossBeam", (-w / 2 + 0.5, wall + 1.4, z), (w / 2 - 0.5, wall + 1.4, z), 0.7, 0.9, mix(SILVER, OLDWOOD, 0.4), shadow=True)
        k.bar("CollarBeam", (-4.4, wall + 9, z), (4.4, wall + 9, z), 0.5, 0.6, mix(SILVER, OLDWOOD, 0.4))
    for x in (-3.0, 3.0):
        k.bar("DryPole", (x, wall + 1.9, -d / 2 + 3), (x, wall + 1.9, d / 2 - 3), 0.3, 0.3, GREYWOOD, kind="Cylinder")
        for i in range(8):
            z = -d / 2 + 5.4 + i * 4.1
            if abs(x) and k.rng.random() < 0.85:
                hang_sack(k, cf(x, wall + 1.8, z, 0, k.r(-30, 30), 0), k.r(0.85, 1.1))
    hearth(k, -8.0, 8.0, 2.6, 34)
    t = k.sub("Table", cf(-5.0, 0.2, 9.5))
    t.part("TableTop", (3.4, 0.3, 11), cf(0, 2.9, 0), WARMWOOD, "WoodPlanks", solid=True, shadow=True)
    for z in (-4.2, 4.2):
        t.part("Trestle", (2.6, 2.8, 0.4), cf(0, 1.4, z), OLDWOOD, "WoodPlanks", shadow=True)
    for i in range(6):
        t.part("Bowl", (0.45, 1.0, 1.0), cf(k.r(-1, 1), 3.25, -4.5 + i * 1.8, rz=90), mix(WARMWOOD, PALEWOOD, k.r(0, 1)), "Wood", "Cylinder")
    t.part("Loaf", (1.4, 0.9, 0.9), cf(0.3, 3.4, 0.4, 0, 30, 0), (150, 104, 62), "Fabric", "Cylinder")
    t.part("LoafEnd", (0.9, 0.9, 0.9), cf(-0.3, 3.4, 0.76), (150, 104, 62), "Fabric", "Ball")
    t.hull((3.4, 3, 11), cf(0, 1.5, 0))
    bench(k, -8.6, 4.5, 14.5, 1.6, GREYWOOD)
    for i in range(11):
        sack(k, cf(8.4 - (i % 2) * 1.6, 0.2, 2.5 + (i // 2) * 2.2, 0, i * 50, 0), k.r(0.9, 1.15))
    bench(k, 8.8, -15, -4, 2.0, GREYWOOD)
    s = k.sub("HighSeat", cf(0, 0.2, d / 2 - 3.2))
    s.part("Seat", (4.2, 0.4, 2.4), cf(0, 2.4, 0.4), GREYWOOD, "WoodPlanks", solid=True, shadow=True)
    s.part("SeatBack", (4.2, 5.8, 0.4), cf(0, 4.4, 1.7), GREYWOOD, "Wood", shadow=True)
    s.part("SeatCloth", (3.0, 5.4, 0.14), cf(0, 4.4, 1.42), SEA_BLUE, "Fabric")
    for x in (-1, 1):
        s.part("SeatPost", (0.55, 8.6, 0.55), cf(x * 2.4, 4.4, 1.7), SILVER, "Wood", shadow=True)
        s.part("SeatFoot", (0.4, 2.3, 2.2), cf(x * 1.8, 1.2, 0.4), GREYWOOD, "Wood")
        cloth(k, cf(x * 6.4, wall + 1.0, d / 2 - 0.7), 4.0, 7.2, (SEA_BLUE, mix(SEA_BLUE, TAR, 0.3)), 4)
    for x, z in ((-5.0, 9.5), (4.2, 15.5)):
        lamp(k, cf(x, 7.0, z), 1.0, 20)


def hang_sack(k: Kit, at: CF, s=1.0):
    """Sack hung by the neck to dry."""
    k.bar("Hanger", at.p, at.point((0, -0.9 * s, 0)), 0.08, 0.08, ROPE, "Fabric")
    k.part("SackNeck", (0.5 * s, 0.5 * s, 0.5 * s), at * cf(0, -0.95 * s, 0), SACK, "Fabric", vary=6)
    k.part("Sack", (1.7 * s, 1.15 * s, 1.15 * s), at * cf(0, -1.95 * s, 0, 0, 0, 90), SACK, "Fabric", "Cylinder", shadow=True, vary=9)
    k.part("Sack", (1.3 * s,) * 3, at * cf(0, -2.8 * s, 0), mix(SACK, TAR, 0.12), "Fabric", "Ball", vary=6, shadow=False)


def stilt_house(k: Kit, foot, w=9.0, d=11.0, wall=8.0, rise=11.0, lit=False, steps=True):
    """Tall thin house on legs."""
    stilts(k, w * 0.92, d * 0.92, foot, -0.5, 2, 2, 0.7)
    k.part("Deck", (w + 2.0, 0.4, d + 4.4), cf(0, -0.2, -1.2), SILVER, "WoodPlanks", shadow=True)
    prof = [(w / 2, wall), (0, wall + rise)]
    for x in (-1, 1):
        k.part("Wall", (0.4, wall, d), cf(x * w / 2, wall / 2, 0), mix(SILVER, GREYWOOD, k.r(0.2, 0.9)), "WoodPlanks", shadow=True)
        for i in range(4):
            k.part("Stud", (0.3, wall, 0.4), cf(x * (w / 2 + 0.25), wall / 2, (i - 1.5) * d / 3.2), mix(SILVER, TAR, 0.35), "Wood", shadow=True)
        k.bar("BargeBoard", (x * (w / 2 + 1.2), wall - 2.7, -d / 2 - 1.0), (0, wall + rise + 0.5, -d / 2 - 1.0), 0.24, 0.8, mix(SEA_BLUE, SILVER, 0.2), up=(0, 0, 1), roll=90, shadow=True)
    for z in (-1, 1):
        gable(k, w, z * d / 2, prof, 1.8, mix(SILVER, GREYWOOD, 0.5), "WoodPlanks")
    slates(k, w / 2, wall, rise, -d / 2 - 0.9, d / 2 + 0.9, 2, 4, 1.1, 0.3)
    k.part("HouseDoor", (2.8, 5.0, 0.3), cf(-1.2, 2.5, -d / 2 - 0.35), mix(SEA_BLUE, GREYWOOD, 0.4), "WoodPlanks", shadow=True)
    k.part("Window", (1.3, 1.5, 0.12), cf(1.9, 4.0, -d / 2 - 0.32), (236, 150, 72) if lit else (38, 40, 44), "Neon" if lit else "SmoothPlastic", vary=0, shadow=False)
    k.part("WindowBar", (0.14, 1.6, 0.18), cf(1.9, 4.0, -d / 2 - 0.42), TAR, "Wood")
    if lit:
        g = k.part("DoorGlow", (0.3, 0.3, 0.3), cf(1.6, 3.2, -d / 2 - 2.2), (0, 0, 0), "SmoothPlastic", alpha=1.0, vary=0, shadow=False)
        g.add(Inst("PointLight", "Glow", Color=WARM, Brightness=0.9, Range=16, Shadows=False))
        g.tags.append("Flicker")
    g = foot(0, -d / 2 - 5)
    if steps and g < -1.5:  # ladder
        for x in (-0.9, 0.9):
            k.bar("LadderRail", (x, 0.6, -d / 2 - 3.2), (x, g - 0.3, -d / 2 - 5.0), 0.22, 0.3, GREYWOOD, shadow=True)
        for i in range(max(2, int(-g / 1.1))):
            q = lerp((0, 0, -d / 2 - 3.3), (0, g, -d / 2 - 4.9), (i + 0.5) / max(2, int(-g / 1.1)))
            k.bar("Rung", (-1.0, q[1], q[2]), (1.0, q[1], q[2]), 0.2, 0.2, GREYWOOD, kind="Cylinder")
    low = min(foot(x * w / 2, z * d / 2) for x in (-1, 1) for z in (-1, 1))
    k.hull((w + 0.6, wall - low, d + 0.6), cf(0, (wall + low) / 2, 0))


def drying_rack(k: Kit, w=10.0, h=6.6):
    """Sacks of wet grain hung out in the wind."""
    for x in (-1, 1):
        for z in (-1, 1):
            k.bar("Leg", (x * w / 2, -0.6, z * 1.9), (x * w / 2, h + 0.8, -z * 0.3), 0.34, 0.34, GREYWOOD, kind="Cylinder", shadow=True)
    k.bar("DryPole", (-w / 2 - 0.9, h, 0), (w / 2 + 0.9, h, 0), 0.3, 0.3, GREYWOOD, kind="Cylinder", shadow=True)
    n = int(w / 1.7)
    for i in range(n):
        if k.rng.random() < 0.88:
            hang_sack(k, cf((i + 0.5) * w / n - w / 2, h - 0.1, 0, k.r(-4, 4), k.r(-30, 30), k.r(-4, 4)), k.r(0.85, 1.15))
    k.hull((w, h, 1.4), cf(0, h / 2, 0))
