"""What people left on the shore: huts, racks, stones, graves, trees, ice."""
from __future__ import annotations

import math

from .rbxlx import CF, Inst, cf
from .world_kit import *  # noqa: F403
from .world_ships import oar


def hut(k: Kit, w=12.0, d=16.0, wall=5.2, pitch=43, lit=False, buried=0.0):
    """Log walls, turf roof, carved gables. Door at local -Z."""
    rows = 6
    dia = wall / rows * 1.08
    for i in range(rows):
        y = (i + 0.5) * wall / rows
        e = 0.9 + k.r(-0.3, 0.35)
        for x in (-1, 1):
            k.bar("Log", (x * w / 2, y, -d / 2 - e), (x * w / 2 + k.r(-0.08, 0.08), y, d / 2 + e), dia, dia, mix(OLDWOOD, GREYWOOD, k.r(0, 0.5)), kind="Cylinder", shadow=True)
        yy = y + wall / rows / 2 - 0.1
        k.bar("Log", (-w / 2 - e, yy, d / 2), (w / 2 + e, yy, d / 2), dia, dia, OLDWOOD, kind="Cylinder")
        for x in (-1, 1):
            k.bar("Log", (x * (w / 2 + e), yy, -d / 2), (x * 1.75, yy, -d / 2), dia, dia, mix(OLDWOOD, GREYWOOD, k.r(0, 0.5)), kind="Cylinder", shadow=True)
    rise = math.tan(math.radians(pitch)) * w / 2
    for z in (-1, 1):
        for i in range(5):
            f = 1 - (i + 0.4) / 5
            k.bar("GableLog", (-w / 2 * f, wall + rise * (i + 0.5) / 5, z * d / 2), (w / 2 * f, wall + rise * (i + 0.5) / 5, z * d / 2), rise / 5 * 1.1, rise / 5 * 1.1, OLDWOOD, kind="Cylinder")
    slope = (w / 2 + 1.5) / math.cos(math.radians(pitch))
    for x in (-1, 1):
        top = cf(0, wall + rise + 0.35, 0, 0, 0, 0) * cf(rz=-x * pitch)
        k.part("RoofBoards", (slope, 0.35, d + 2.4), top * cf(x * slope / 2, 0, 0), OLDWOOD, "WoodPlanks", shadow=True)
        for a in range(3):
            for b in range(3):
                L, D = slope / 3, (d + 2.0) / 3
                k.part("Turf", (L * 1.12, k.r(0.5, 0.95), D * 1.1), top * cf(x * (a + 0.5) * L, 0.42, (b - 1) * D, k.r(-2.5, 2.5), k.r(-4, 4), k.r(-3, 3)),
                       mix(TURF, OLDWOOD, k.r(0, 0.45)), "LeafyGrass" if k.rng.random() < 0.3 else "Ground", shadow=False, vary=9)
        # the blanket: overlapping falls of snow, each with its own thick rounded lip
        z = -(d + 2.0) / 2
        while z < (d + 1.0) / 2:
            wz = k.r(2.4, 4.4)
            L, thick = slope * (k.r(0.5, 1.0) if k.rng.random() < 0.7 else k.r(0.25, 0.5)), k.r(0.4, 0.75)
            c = top * cf(0, 0.86, z + wz / 2, 0, k.r(-3, 3), k.r(-1.5, 1.5))
            k.part("Snow", (L, thick, wz * 1.25), c * cf(x * L / 2, 0, 0, k.r(-2, 2)), SNOW, "Snow", shadow=False, vary=4)
            k.part("SnowLip", (wz * 1.22, thick * 1.35, thick * 1.35), c * cf(x * L, -0.05, 0, 0, 90 + k.r(-9, 9), 0), SNOW, "Snow", "Cylinder", shadow=False, vary=4)
            z += wz * 0.86
        k.bar("Eave", (x * (w / 2 + 1.5) * 0.99, wall - 1.35, -d / 2 - 1.3), (x * (w / 2 + 1.5) * 0.99, wall - 1.35, d / 2 + 1.3), 0.5, 0.5, GREYWOOD, kind="Cylinder")
        for i in range(8):
            if k.rng.random() < 0.8:
                h = k.r(0.5, 2.0)
                k.spike("Icicle", (0.2, h, 0.2), cf(x * (w / 2 + 1.6), wall - 1.5 - h / 2, (i - 3.5) * d / 8 + k.r(-0.6, 0.6), 0, k.r(0, 90), 0), ICE, alpha=0.2, shadow=False)
        for z in (-1, 1):  # crossed gable boards that end in a curl
            zz = z * (d / 2 + 1.35)
            a, b = (x * (w / 2 + 1.7), wall - 1.5, zz), (-x * 1.5, wall + rise + 1.9, zz)
            k.bar("GableBoard", a, b, 0.24, 0.8, mix(OLDWOOD, PALEWOOD, 0.35), up=(0, 0, 1), roll=90, shadow=True)
            cur = [add(b, (-x * 0.55 * math.sin(math.radians(q)) * 1.3, 0.75 * (1 - math.cos(math.radians(q))), 0)) for q in (0, 50, 100, 150, 205, 255)]
            k.chain("GableCurl", cur, 0.5, 0.2, mix(OLDWOOD, PALEWOOD, 0.5), kind="Block")
    k.bar("Ridge", (0, wall + rise + 0.95, -d / 2 - 1.2), (0, wall + rise + 0.95, d / 2 + 1.2), 0.9, 0.9, SNOW, "Snow", "Cylinder")
    # door
    zf = -d / 2 - 0.25
    for i in range(4):
        k.part("DoorPlank", (0.72, 4.1, 0.22), cf(-1.1 + i * 0.73, 2.05, zf + 0.15, 0, 0, k.r(-0.8, 0.8)), WARMWOOD, "WoodPlanks", shadow=True)
    for y in (1.0, 3.2):
        k.part("Hinge", (2.3, 0.22, 0.08), cf(-0.3, y, zf), IRON, "CorrodedMetal")
    k.part("Ring", (0.12, 0.5, 0.5), cf(1.0, 2.1, zf - 0.05, 0, 90, 0), RUST, "CorrodedMetal", "Cylinder")
    for x in (-1, 1):
        k.part("Jamb", (0.6, 4.7, 0.7), cf(x * 1.75, 2.35, zf), OLDWOOD, shadow=True)
        for i in range(5):
            k.part("Carving", (0.34, 0.34, 0.1), cf(x * 1.75, 0.7 + i * 0.85, zf - 0.37, 0, 0, 45), PALEWOOD)
    k.part("Lintel", (4.6, 0.7, 0.9), cf(0, 4.75, zf), OLDWOOD, shadow=True)
    k.part("Step", (3.4, 0.4, 1.8), cf(0, 0.1, zf - 1.1, 0, 3, 0), DARKSTONE, "Slate", solid=False)
    if lit:
        k.part("Gap", (0.09, 3.4, 0.05), cf(1.5, 2.1, zf + 0.02), (226, 138, 62), "Neon", vary=0)
        g = k.part("DoorGlow", (0.3, 0.3, 0.3), cf(0.6, 1.6, zf - 1.8), (0, 0, 0), "SmoothPlastic", alpha=1.0, vary=0, shadow=False)
        g.add(Inst("PointLight", "Glow", Color=(255, 146, 74), Brightness=0.9, Range=12, Shadows=False))
        g.tags.append("Flicker")
    for i in range(9):  # footing stones
        a = i / 9 * 2 * math.pi
        x, z = math.cos(a), math.sin(a)
        m = max(abs(x) / (w / 2 + 0.7), abs(z) / (d / 2 + 0.7))
        if z / m < -d / 2 and abs(x / m) < 2.6:
            continue
        s = k.r(0.9, 1.5)
        k.part("Footing", (s, s * 0.8, s * 0.9), cf(x / m, 0.1, z / m, k.r(-20, 20), k.r(0, 90), k.r(-20, 20)), STONE, "Rock", shadow=False, vary=12)
    k.contact(CF(), max(w, d) * 0.68, strength=0.16)
    k.hull((w + 0.9, wall + 1, d + 0.9), cf(0, wall / 2 + 0.3, 0))
    k.hull((w * 0.55, rise, d), cf(0, wall + rise / 2, 0))


def fish(k: Kit, at: CF, s=1.0):
    k.part("Fish", (0.14 * s, 1.25 * s, 0.42 * s), at * cf(0, -0.7 * s, 0, 0, 0, k.r(-5, 5)), (132, 128, 116), "SmoothPlastic", shadow=True)
    k.part("Tail", (0.08, 0.34 * s, 0.5 * s), at * cf(0, -0.12 * s, 0), (112, 106, 94), "SmoothPlastic", "Wedge")


def fish_rack(k: Kit, w=8.0, h=5.6, rows=2):
    for x in (-1, 1):
        for z in (-1, 1):
            k.bar("Leg", (x * w / 2, -0.6, z * 1.7), (x * w / 2 + k.r(-0.2, 0.2), h + 0.7, -z * 0.35), 0.3, 0.3, GREYWOOD, kind="Cylinder", shadow=True)
    for r in range(rows):
        y, z = h - r * 0.2, (r - (rows - 1) / 2) * 1.0
        k.bar("Pole", (-w / 2 - 0.8, y, z), (w / 2 + 0.8, y + k.r(-0.25, 0.25), z), 0.2, 0.2, GREYWOOD, kind="Cylinder", shadow=True)
        x = -w / 2 + 0.5
        while x < w / 2 - 0.3:
            if k.rng.random() < 0.72:
                fish(k, cf(x, y - 0.1, z, k.r(-6, 6), k.r(-35, 35), 0), k.r(0.85, 1.25))
            x += k.r(0.55, 1.0)
    k.hull((w, h, 1.2), cf(0, h / 2, 0))


def net_rack(k: Kit, w=9.0, h=5.0):
    for x in (-1, 1):
        k.bar("Leg", (x * w / 2, -0.6, 0), (x * w / 2 + k.r(-0.3, 0.3), h + 0.6, k.r(-0.3, 0.3)), 0.36, 0.36, GREYWOOD, kind="Cylinder", shadow=True)
        k.bar("Brace", (x * w / 2, 0, 1.8), (x * w / 2, h * 0.8, 0), 0.22, 0.22, GREYWOOD, kind="Cylinder")
    k.bar("Pole", (-w / 2 - 0.6, h, 0), (w / 2 + 0.6, h, 0), 0.26, 0.26, GREYWOOD, kind="Cylinder", shadow=True)
    sag = lambda x, v: h - v * (h - 1.0) - 0.7 * v * math.cos(x / w * 3) + 0.2 * math.sin(x * 2.1)
    xs = [-w / 2 + 0.4 + i * (w - 0.8) / 9 for i in range(10)]
    for x in xs:
        k.bar("Net", (x, h, 0.05), (x + k.r(-0.3, 0.3), sag(x, 1), 0.5), 0.05, 0.05, ROPE, "Fabric")
    for v in (0.25, 0.5, 0.75, 1.0):
        for a, b in zip(xs[::3], xs[3::3]):
            k.bar("Net", (a, sag(a, v), 0.5 * v), (b, sag(b, v), 0.5 * v), 0.06, 0.06, ROPE, "Fabric")
    for x in xs[1::2]:
        k.part("Float", (0.35, 0.35, 0.35), cf(x, sag(x, 1), 0.5), PALEWOOD, "Wood", "Ball")
    k.hull((w, h, 0.8), cf(0, h / 2, 0))


def carved_post(k: Kit, h=8.0, face=True, cloth=False):
    """Totem-like marker of twisted oak with bands and a worn face looking along -Z."""
    n = 5
    for i in range(n):
        s = 1.15 - 0.09 * i
        k.part("Post", (s, h / n * 1.02, s), cf(0, (i + 0.5) * h / n - 0.5, 0, k.r(-1, 1), i * 45 + k.r(-4, 4), k.r(-1, 1)), OLDWOOD, solid=i < 2, shadow=True)
        k.part("Band", (0.24, s * 1.32, s * 1.32), cf(0, (i + 1) * h / n - 0.5, 0, rz=90), mix(PALEWOOD, RED, 0.3 if i % 2 else 0.0), "Wood", "Cylinder")
        for a in (0, 90, 180, 270):
            if i == 2:
                k.part("Knot", (0.42, 0.42, 0.12), cf(0, (i + 0.5) * h / n - 0.5, 0, 0, a + i * 45, 0) * cf(0, 0, -s / 2 - 0.02, 0, 0, 45), PALEWOOD)
    t = h - 0.4
    if face:
        k.part("Head", (1.05, 1.5, 1.05), cf(0, t + 0.6, 0), OLDWOOD, shadow=True)
        k.part("Nose", (0.24, 0.75, 0.36), cf(0, t + 0.6, -0.66), PALEWOOD, kind="Wedge")
        for x in (-1, 1):
            k.part("Brow", (0.5, 0.2, 0.34), cf(x * 0.27, t + 1.02, -0.58, 0, 0, x * 14), PALEWOOD)
            k.part("EyeHollow", (0.22, 0.16, 0.06), cf(x * 0.27, t + 0.8, -0.54), (18, 17, 18), "SmoothPlastic", vary=0)
            k.part("Braid", (0.2, 1.3, 0.24), cf(x * 0.3, t - 0.4, -0.55, 0, 0, x * 8), PALEWOOD)
        k.part("Beard", (0.6, 1.3, 0.4), cf(0, t - 0.4, -0.5, 184), PALEWOOD, kind="Wedge")
        k.part("Snow", (1.2, 0.35, 1.2), cf(0, t + 1.5, 0, 3, 10, -4), SNOW, "Snow", vary=4)
    if cloth:
        for i in range(3):
            k.part("Cloth", (0.08, k.r(1.4, 2.6), 0.42), cf(0.75, t - 0.9 - i * 0.2, -0.3 + i * 0.35, k.r(-10, 10), 0, 14), (RED, OCHRE, BLUE)[i], "Fabric")
    k.contact(CF(), 1.6)


def torch(k: Kit, h=6.0, shadows=False):
    k.bar("Pole", (0, -0.8, 0), (k.r(-0.25, 0.25), h, k.r(-0.25, 0.25)), 0.34, 0.34, OLDWOOD, kind="Cylinder", shadow=True)
    for a in range(5):
        c = cf(0, h, 0, 0, a * 72, 0)
        k.part("Basket", (0.1, 1.15, 0.1), c * cf(0, 0.45, -0.42, 14), IRON, "CorrodedMetal")
    k.part("Hoop", (0.12, 1.15, 1.15), cf(0, h + 0.72, 0, rz=90), IRON, "CorrodedMetal", "Cylinder")
    e = k.part("Ember", (0.55, 0.22, 0.55), cf(0, h + 0.2, 0, 0, 30, 0), (214, 92, 34), "Neon", vary=0)
    flame(e, 2.6, 6, 1.5, 20, shadows, smoke=False)


def runestone(k: Kit, h=7.0, w=3.4, lean=4.0):
    k.bounds((w * 1.15, h, 1.4), cf(0, h / 2 - 0.4, 0))
    c = cf(rx=lean, rz=k.r(-3, 3))
    k.part("Stone", (w, h * 0.72, 1.1), c * cf(0, h * 0.36 - 0.6, 0), DARKSTONE, "Slate", solid=True, shadow=True)
    k.part("Stone", (w * 0.86, h * 0.72, 1.24), c * cf(-0.05, h * 0.36 - 0.5, 0.12, 2, 4, 3), DARKSTONE, "Slate", shadow=True)
    for x in (-1, 1):  # shoulders
        k.part("Shoulder", (1.1, h * 0.27, w / 2), c * cf(x * w / 4, h * 0.855 - 0.62, 0, 0, -x * 90, 0), DARKSTONE, "Slate", "Wedge", shadow=True)
    y0, z = 0.5, -0.66
    for x in (-1, 1):  # the ribbon that carries the text
        k.part("Ribbon", (0.09, h * 0.62, 0.06), c * cf(x * (w / 2 - 0.28), h * 0.36 - 0.2, z), PALEWOOD, "SmoothPlastic")
        k.part("Ribbon", (0.09, h * 0.62, 0.06), c * cf(x * (w / 2 - 0.92), h * 0.36 - 0.2, z), PALEWOOD, "SmoothPlastic")
        for i in range(int(h * 0.62 / 0.62)):
            y = y0 + i * 0.62 - 0.1
            k.part("Rune", (0.07, 0.46, 0.06), c * cf(x * (w / 2 - 0.6), y, z), RUNE, "SmoothPlastic")
            if i % 3 == 0:
                k.part("Rune", (0.06, 0.26, 0.06), c * cf(x * (w / 2 - 0.6) + 0.08, y + k.r(-0.1, 0.12), z, 0, 0, k.rng.choice((-45, 45))), RUNE, "SmoothPlastic")
    ship_y = h * 0.42  # a little ship, cut in the middle
    for i in range(5):
        a = (i - 2) * 0.2
        k.bar("Cut", c.point((a * 1.6, ship_y + a * a * 1.2, z)), c.point(((i - 1) * 0.2 * 1.6, ship_y + ((i - 1) * 0.2) ** 2 * 1.2, z)), 0.06, 0.1, RUNE, "SmoothPlastic")
    k.part("Cut", (0.06, 0.9, 0.06), c * cf(0, ship_y + 0.5, z), RUNE, "SmoothPlastic")
    k.part("Snow", (w * 0.4, 0.3, 1.0), c * cf(0.1, h * 0.97 - 0.62, 0, 0, 3, 7), SNOW, "Snow", vary=4)
    k.contact(CF(), w * 0.85)


def cairn(k: Kit, h=3.0, mark="oar"):
    """Stones over a rower. The oar stands where a head would lie."""
    y, r, i = 0.0, 1.0, 0
    while y < h:
        n = max(1, round(4.4 * r))
        for q in range(n):
            a = q / n * 2 * math.pi + i
            s = k.r(0.9, 1.35) * (0.65 + 0.4 * r)
            d = r * 1.35 if n > 1 else 0
            k.part("CairnStone", (s * 1.25, s * 0.7, s), cf(math.cos(a) * d, y + 0.15, math.sin(a) * d * 1.3, k.r(-12, 12), k.r(0, 180), k.r(-12, 12)), mix(STONE, DARKSTONE, k.r(0, 1)), k.rng.choice(("Slate", "Rock", "Granite")), vary=12, shadow=True)
        y += 0.62
        r -= 0.62 / h * 0.95
        i += 1
    k.part("Snow", (1.5, 0.3, 1.8), cf(0.1, h * 0.86, 0.1, 5, 20, -6), SNOW, "Snow", vary=4)
    if mark == "oar":
        oar(k, (0.2, 0, 1.6), (0.9, 8.4 + k.r(-1, 0.6), 2.3))
        k.part("Rag", (0.08, 1.7, 0.6), cf(0.75, 5.4, 2.1, 8, 20, 10), RED, "Fabric", shadow=True)
    k.hull((2.6, h, 3.0), cf(0, h / 2 - 0.2, 0))
    k.contact(CF(), 2.6)


def pine(k: Kit, h=20.0, tiers=7):
    """Storm-bent spruce: drooping branch fans with snow lying on them."""
    k.bounds((h * 0.42, h, h * 0.42), cf(0, h / 2 - 0.5, 0))
    lean = k.r(1, 4)
    c = cf(rx=lean)
    k.bar("Trunk", (0, -1, 0), c.point((0, h * 0.5, 0)), h * 0.05, h * 0.05, (58, 48, 42), kind="Cylinder", shadow=True, solid=True)
    k.bar("Trunk", c.point((0, h * 0.5, 0)), c.point((0, h * 0.97, 0)), h * 0.028, h * 0.028, (58, 48, 42), kind="Cylinder", shadow=True)
    for t in range(tiers):
        f = t / (tiers - 1)
        y = h * (0.2 + 0.72 * f)
        reach = h * (0.24 * (1 - f) ** 0.85 + 0.045)
        n = 7 if t < 3 else 6 if t < tiers - 1 else 4
        for i in range(n):
            a = i * 360 / n + t * 37 + k.r(-14, 14)
            L = reach * k.r(0.7, 1.2)
            b = c * cf(0, y + k.r(-0.7, 0.7), 0, 0, a, 0) * cf(rx=-(24 + 20 * (1 - f) + k.r(-8, 8)), rz=k.r(-16, 16))
            k.part("Branch", (L * k.r(0.32, 0.5), h * 0.035, L), b * cf(0, 0, -L * 0.5), mix((36, 47, 42), (50, 55, 46), k.r(0, 1)), "LeafyGrass", "Wedge", shadow=True, vary=6)
            if k.rng.random() < 0.42:
                q = L * k.r(0.25, 0.45)  # a thin load that follows the needles down
                k.part("Snow", (q * 0.55, h * 0.022, q), b * cf(0, h * 0.012, -L + q * 0.5 + L * k.r(0.02, 0.3), 0, k.r(-6, 6), 0), SNOW, "Snow", "Wedge", vary=4, shadow=False)
    k.part("Tip", (0.35, h * 0.1, 0.35), c * cf(0, h, 0), (44, 54, 48), "LeafyGrass", "Corner")
    k.contact(CF(), h * 0.13)


def driftwood(k: Kit, n=4):
    k.bounds((7.5, 1.6, 4), cf(0, 0.5, 0))
    p = (-3.4, 0.2, 0)
    pts = [p]
    for i in range(n):
        p = add(p, (6.8 / n, k.r(-0.1, 0.4), k.r(-0.9, 0.9)))
        pts.append(p)
    k.chain("Trunk", pts, 0.9, 0.35, GREYWOOD, shadow=True)
    for i in range(1, n):
        q = add(pts[i], (k.r(0.6, 1.6), k.r(0.6, 1.8), k.r(-1.4, 1.4)))
        k.bar("Snag", pts[i], q, 0.24, 0.24, GREYWOOD, kind="Cylinder")
    for i in range(3):  # root claws
        k.bar("Root", pts[0], add(pts[0], (-k.r(0.7, 1.4), k.r(-0.2, 1.2), (i - 1) * 0.9)), 0.3, 0.3, GREYWOOD, kind="Cylinder")
    k.part("Snow", (2.6, 0.14, 0.5), cf(-1.6, 0.78, pts[1][2], 0, 8, 3), SNOW, "Snow", vary=4)


def fence(k: Kit, a, b, ground):
    """Leaning stakes and two rails between world points, following the ground."""
    n = max(1, round(length(sub(b, a)) / 5))
    pts = []
    for i in range(n + 1):
        x, _, z = lerp(a, b, i / n)
        x, z = x + k.r(-0.35, 0.35), z + k.r(-0.35, 0.35)
        pts.append((x, ground(x, z), z))
        top = add(pts[-1], (k.r(-0.5, 0.5), k.r(2.9, 3.7), k.r(-0.4, 0.4)))
        k.bar("Stake", add(pts[-1], (0, -0.8, 0)), top, 0.36, 0.36, GREYWOOD, kind="Cylinder", shadow=True)
        k.part("Snow", (0.45, 0.2, 0.45), cf(*add(top, (0, 0.05, 0)), k.r(-8, 8), 20, k.r(-8, 8)), SNOW, "Snow", vary=4)
    for p, q in zip(pts, pts[1:]):
        if k.rng.random() < 0.12:
            continue
        for y in (1.2, 2.4):
            drop = -1.0 if k.rng.random() < 0.2 else k.r(-0.2, 0.2)
            k.bar("Rail", add(p, (0, y, 0)), add(q, (0, max(0.2, y + drop), 0)), 0.2, 0.3, GREYWOOD, extra=0.8, shadow=True)


def barrel(k: Kit, at: CF, s=1.0, lid=True):
    for i, r in enumerate((0.86, 1.0, 0.86)):
        k.part("Barrel", (0.95 * s, 1.75 * r * s, 1.75 * r * s), at * cf(0, (0.45 + i * 0.85) * s, 0, rz=90), WARMWOOD, "WoodPlanks", "Cylinder", solid=i == 1, shadow=True)
    for y in (0.75, 1.85):
        k.part("Hoop", (0.13 * s, 1.84 * s, 1.84 * s), at * cf(0, y * s, 0, rz=90), RUST, "CorrodedMetal", "Cylinder")
    if lid:
        k.part("Snow", (0.2 * s, 1.5 * s, 1.5 * s), at * cf(0, 2.68 * s, 0, rz=90), SNOW, "Snow", "Cylinder", vary=4)


def shroud(k: Kit, at: CF, s=1.0):
    """One of the dead, sewn in canvas and tied in four places."""
    c = SAIL
    pts = ((-2.75, 0.62), (-2.1, 0.86), (-1.25, 1.35), (0.2, 1.2), (1.5, 0.92), (2.4, 0.66), (2.9, 0.86))
    for (z0, d0), (z1, d1) in zip(pts, pts[1:]):
        d = (d0 + d1) / 2
        k.part("Canvas", ((z1 - z0) * s * 1.12, d * s, d * s), at * cf(0, d * 0.42 * s, (z0 + z1) / 2 * s, math.degrees(math.atan2(d0 - d1, (z1 - z0) * 2)), 90 + k.r(-3, 3), 0), c, "Fabric", "Cylinder", shadow=True, vary=5)
    for z, d in (pts[0], pts[2], pts[-1]):
        k.part("Canvas", (d * s, d * s, d * s), at * cf(0, d * 0.42 * s, z * s), c, "Fabric", "Ball", vary=4)
    for z, d in ((-1.8, 1.08), (-0.4, 1.36), (1.1, 1.08), (2.3, 0.76)):
        k.part("Tie", (0.12, d * s, d * s), at * cf(0, d * 0.43 * s, z * s, k.r(-6, 6), 90, 0), (96, 84, 66), "Fabric", "Cylinder")


def shorefire(k: Kit, reach=30.0, shadows=True):
    """Ring of stones, burning logs, a kettle hook and a seat. Returns the hearth part."""
    ring = k.sub("FireRing", CF(), (5.6, 1.4, 5.6), 0.4)
    ring.part("Ash", (0.3, 4.2, 4.2), cf(0, 0.05, 0, rz=90), (34, 32, 32), "Ground", "Cylinder", vary=0)
    for i in range(11):
        a, s = math.radians(i * 360 / 11 + k.r(-5, 5)), k.r(0.85, 1.25)
        ring.part("RingStone", (s, s * 0.8, s * 0.8), cf(math.cos(a) * 2.35, 0.25, math.sin(a) * 2.35, k.r(-15, 15), -math.degrees(a) + 90 + k.r(-12, 12), k.r(-15, 15)), DARKSTONE, "Basalt", vary=10, shadow=True)
    for i in range(6):
        a = math.radians(i * 60 + k.r(-9, 9))
        ring.bar("Log", (math.cos(a) * 1.75, 0.25, math.sin(a) * 1.75), (-math.cos(a) * 0.2, 1.75, -math.sin(a) * 0.2), 0.42, 0.42, (42, 32, 27), kind="Cylinder", shadow=True)
        ring.part("Coal", (0.5, 0.3, 0.45), cf(math.cos(a + 0.4) * 0.8, 0.28, math.sin(a + 0.4) * 0.8, 0, k.r(0, 90), 0), (232, 96, 32), "Neon", vary=0)
    hearth = k.part("Hearth", (1.6, 1.0, 1.6), cf(0, 0.8, 0), (30, 26, 24), "SmoothPlastic", alpha=1.0, vary=0)
    flame(hearth, 6.0, 10, 2.8, reach, shadows)
    k.contact(CF(), 4.2, strength=0.25)
    # seat log, kettle hook, a pair of standing oars that mark the fire from afar
    k.bar("Seat", (-3.6, 0.55, 4.3), (2.4, 0.6, 5.0), 1.15, 1.15, GREYWOOD, kind="Cylinder", shadow=True, solid=True)
    k.part("Snow", (2.0, 0.18, 0.8), cf(-2.2, 1.12, 4.5, 0, 6, 0), SNOW, "Snow", vary=4)
    hook = [(3.0, -0.5, -1.2), (2.9, 4.6, -1.1), (1.2, 5.2, -0.5), (0.2, 4.9, 0)]
    k.chain("Hook", hook, 0.24, 0.14, IRON, "CorrodedMetal")
    k.bar("Chain", hook[-1], (0.2, 3.7, 0), 0.07, 0.07, IRON, "CorrodedMetal")
    k.part("Kettle", (1.0, 1.3, 1.3), cf(0.2, 3.1, 0, rz=90), (40, 40, 43), "CorrodedMetal", "Cylinder", shadow=True)
    oar(k, (-3.4, -0.6, -2.2), (-5.0, 10.2, -3.4))
    oar(k, (-5.2, -0.6, -3.6), (-3.2, 9.6, -2.0))
    k.part("Lashing", (0.7, 0.5, 0.7), cf(-4.25, 5.0, -2.85, 0, 40, 0), ROPE, "Fabric")
    k.part("Rag", (0.08, 2.2, 0.8), cf(-4.4, 3.9, -2.9, 6, 25, 7), OCHRE, "Fabric", shadow=True)
    return hearth


def basalt_column(k: Kit, at: CF, r, h, cap=True):
    """Six-sided prism out of three slabs."""
    for a in (0, 60, 120) if cap else (0, 90):
        k.part("Column", (r * 2, h, r * 1.155), at * cf(0, h / 2, 0, 0, a, 0), BASALT, "Basalt", solid=a == 0, shadow=True, vary=9)
    if cap:
        k.part("Snow", (0.35, r * 1.8, r * 1.8), at * cf(0, h + 0.1, 0, rz=90), SNOW, "Snow", "Cylinder", vary=4)


def icefall(k: Kit, x0, face, top=46.0):
    """A frozen fall: ropes of ice that fan out down the cliff, with fringes where they broke.
    The body of the ice is terrain; face(x, y) finds its skin."""
    pale = lambda: mix((208, 217, 223), (146, 172, 187), k.r(0, 1))
    n = 13
    for i in range(n):
        u = (i + 0.5) / n * 2 - 1 + k.r(-0.06, 0.06)
        hi, lo = top * k.r(0.72, 1.0) * (1 - 0.18 * abs(u)), k.r(5, 16)
        pts = []
        for j in range(5):
            y = hi + (lo - hi) * j / 4
            x = x0 + u * (3.4 + 6.0 * (1 - y / top)) + k.r(-0.4, 0.4)
            pts.append((x, y, face(x, y) - 0.15))
        w = k.r(0.9, 2.3)
        for j in range(4):
            k.bar("IceRope", pts[j], pts[j + 1], w * (0.75 + j * 0.14), w * (0.75 + j * 0.14), pale(), k.rng.choice(("Glacier", "Glacier", "Ice")), "Cylinder", extra=w * 0.5, shadow=True)
        for j in (1, 2, 3):  # fringe hanging off a bulge
            x, y, z = pts[j]
            L, t = k.r(2.0, 5.5), k.r(0.35, 0.8)
            if k.rng.random() < 0.75 and face(x, y) - face(x, max(y - L, 1)) < 4:
                k.spike("Icicle", (t, L, t), cf(x + k.r(-0.8, 0.8), y - L / 2, z - w * 0.55, 0, k.r(0, 90), k.r(-3, 3)), pale(), "Ice", shadow=False)
