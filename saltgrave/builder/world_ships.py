"""Clinker-built ships: planked, ribbed, carved, and broken ones too. Prow toward local -Z."""
from __future__ import annotations

import math

from .rbxlx import CF, cf
from .world_kit import *  # noqa: F403


def frame(p, z_dir, x_hint) -> CF:
    """Axes from a long direction and an approximate cross direction."""
    def norm(v):
        n = length(v) or 1
        return tuple(c / n for c in v)
    z = norm(z_dir)
    k = sum(x_hint[i] * z[i] for i in range(3))
    x = norm(tuple(x_hint[i] - z[i] * k for i in range(3)))
    y = (z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0])
    return CF(p, (x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]))


class Hull:
    def __init__(self, length_, beam, height, rise=1.6, sheer=2.4):
        self.L, self.B, self.H, self.rise, self.sheer = length_, beam, height, rise, sheer

    def point(self, t, s, side=1):
        """t: -1 prow .. 1 stern. s: 0 keel .. 1 gunwale."""
        a = min(abs(t), 1)
        w = self.B * (1 - a**2.5) ** 0.75 + 0.1
        low, top = self.rise * a**3.2, self.H + self.sheer * a**2.6
        q = s * math.pi / 2
        return (side * w * math.sin(q) ** 0.85, low + (top - low) * (1 - math.cos(q)), t * self.L / 2)

    def half_width(self, t, y):
        for i in range(21):
            p = self.point(t, i / 20)
            if p[1] >= y:
                return p[0]
        return self.point(t, 1)[0]


def dragon_head(k: Kit, at: CF, s=1.0, wood=OLDWOOD):
    """Carved beast head looking along -Z of `at`. About 26 parts."""
    P = lambda n, size, c, col=wood, mat="Wood", kind="Block", **kw: k.part(n, tuple(v * s for v in size), at * cf(c[0] * s, c[1] * s, c[2] * s, *c[3:]), col, mat, kind, **kw)
    lite = mix(wood, PALEWOOD, 0.55)
    P("Skull", (0.86, 0.8, 1.1), (0, 0.02, 0.15, -6))
    P("Cheek", (1.02, 0.5, 0.9), (0, -0.12, 0.1, -12), lite)
    P("Crown", (0.72, 0.5, 1.5), (0, 0.6, 0.1, 6), lite, kind="Wedge")
    P("Snout", (0.68, 0.62, 1.7), (0, 0.1, -1.0, 4), kind="Wedge")
    P("Bridge", (0.2, 0.3, 1.8), (0, 0.42, -0.95, -14), lite)
    P("Lip", (0.76, 0.13, 1.6), (0, -0.2, -1.0, 3), lite)
    P("Nose", (0.5, 0.42, 0.42), (0, 0.1, -1.78, 25), lite, kind="Wedge")
    P("Jaw", (0.56, 0.4, 1.5), (0, -0.58, -0.75, -20, 0, 180), kind="Wedge")
    P("Beard", (0.2, 0.8, 0.5), (0, -0.95, -0.25, 24), lite, kind="Wedge")
    P("Tongue", (0.18, 0.08, 1.3), (0, -0.36, -0.95, -12), RED, "Leather")
    for x in (-1, 1):
        P("Brow", (0.3, 0.26, 0.8), (x * 0.4, 0.42, -0.32, 12, x * 12, 0), lite, kind="Wedge")
        P("Eye", (0.24, 0.24, 0.24), (x * 0.46, 0.22, -0.4), IRON, "Metal", "Ball")
        for i in range(3):
            k.spike("Fang", (0.13 * s, 0.32 * s, 0.13 * s), at * cf(x * 0.27 * s, -0.36 * s, (-0.75 - i * 0.36) * s), BONE, "SmoothPlastic", shadow=False)
        for i in range(4):  # ear that curls back like a wave
            a = i * 38
            P("Curl", (0.2, 0.3, 0.55 - i * 0.07), (x * (0.5 + i * 0.03), 0.55 + 0.42 * math.sin(math.radians(a)), 0.65 + 0.4 * math.cos(math.radians(a * 0.9)) - i * 0.04, 30 + a, 0, 0), lite)


def stem(k: Kit, hull: Hull, end=-1, tall=6.0, head="dragon", wood=OLDWOOD, scale=1.0, carve=True):
    """Stem post rising out of the hull at one end, carved along its length."""
    z0 = end * hull.L / 2
    top = hull.H + hull.sheer
    # Own frame at the top of the hull's end, facing outward, for a sculpted stand-in
    k = k.sub("Prow", CF())
    reach, high = 3.4 * scale, tall + 2.2 * scale
    k.bounds((1.3 * scale, high, reach * 1.5), cf(0, top + high / 2, z0 + end * 1.4, 0, 0 if end < 0 else 180, 0))
    pts = [hull.point(end * 0.72, 0), hull.point(end * 0.88, 0), (0, hull.rise + 0.2, z0), (0, (top + hull.rise) / 2, z0 + end * 0.5), (0, top, z0 + end * 0.75)]
    for i in range(6):
        u = (i + 1) / 6
        pts.append((0, top + tall * u, z0 + end * (0.75 + 1.25 * math.sin(u * 2.5))))
    n = len(pts) - 1
    for i in range(n):
        w = (0.85 - 0.35 * i / n) * scale
        k.bar("Stem", pts[i], pts[i + 1], w * 0.75, w * 1.35, wood, extra=0.25)
        if i >= 4:
            m = lerp(pts[i], pts[i + 1], 0.5)
            back = -end
            k.bar("Mane", add(m, (0, 0, back * w * 0.55)), add(m, (0, 0.55 * scale, back * (w * 0.55 + 0.5))), 0.16, 0.5 * scale, mix(wood, PALEWOOD, 0.4), up=(1, 0, 0))
            for x in (-1, 1) if carve else ():  # interlace: crossed thin strips
                k.bar("Carving", add(pts[i], (x * w * 0.39, 0, -w * 0.4)), add(pts[i + 1], (x * w * 0.39, 0, w * 0.4)), 0.07, 0.15, PALEWOOD)
                k.bar("Carving", add(pts[i], (x * w * 0.39, 0, w * 0.4)), add(pts[i + 1], (x * w * 0.39, 0, -w * 0.4)), 0.07, 0.15, mix(PALEWOOD, RED, 0.45))
    tip = pts[-1]
    if head == "dragon":
        yaw = 0 if end < 0 else 180
        dragon_head(k, cf(tip[0], tip[1] + 0.3 * scale, tip[2] + end * 0.2, 0, yaw, 0) * cf(rx=-8), 1.15 * scale, wood)
    elif head == "spiral":
        cur = []
        for i in range(9):
            a, r = math.radians(-40 + i * 52), (1.25 - i * 0.12) * scale
            cur.append((0, tip[1] + 0.9 * scale + r * math.sin(a) * 0.95, tip[2] - end * (1.0 * scale - r * math.cos(a))))
        for i in range(8):
            k.bar("Spiral", cur[i], cur[i + 1], 0.42 * scale, (0.42 - i * 0.02) * scale, wood if i % 2 else mix(wood, PALEWOOD, 0.4), extra=0.18)
    return tip


def oar(k: Kit, a, b, broken=False, wood=GREYWOOD):
    """Shaft from grip a to blade b (local points)."""
    e = lerp(a, b, 0.62) if broken else lerp(a, b, 0.8)
    k.bar("OarShaft", a, e, 0.24, 0.24, wood, kind="Cylinder", shadow=True)
    if not broken:
        k.bar("OarBlade", e, b, 0.62, 0.12, wood, shadow=True)
        k.bar("OarSpine", lerp(a, b, 0.78), lerp(a, b, 0.93), 0.14, 0.2, mix(wood, TAR, 0.4))


def ship(k: Kit, hull: Hull, strakes=6, segs=9, wood=OLDWOOD, prow="dragon", stern="spiral", tall=5.0, damage=0.0, gone=None, ribs=8, benches=0,
         deck=0.0, oars=False, shields=0, mast=0.0, snow=0.0, sail=None, solid=True, head_scale=1.0, carve=True, manned=()):
    """damage: chance a plank is missing (more near the rail). gone: (t0, t1) torn away hull."""
    H = hull
    ts = [-1 + 2 * i / segs for i in range(segs + 1)]
    ts = [math.copysign(abs(t) ** 0.88, t) for t in ts]
    torn = lambda t, s: gone is not None and gone[0] < t < gone[1] and s > 0.18 + 0.25 * math.sin(t * 23)
    # Hulls fail in one or two places per side; the hole is widest at the rail and ragged at its ends.
    holes = {side: [(k.r(-0.75, 0.75), k.r(0.6, 1.2)) for _ in range(2 if damage > 0.15 else 1)] for side in (-1, 1)}
    lost = lambda t, q, side: damage > 0 and any(abs(t - c) < damage * w * (q - 0.3) * 1.3 for c, w in holes[side])
    for side in (-1, 1):
        for i in range(strakes):
            s0, s1 = i / strakes, (i + 1) / strakes
            ragged = k.r(-0.07, 0.07) if damage else 0
            tone = k.tint(mix(wood, TAR if i % 3 == 0 else GREYWOOD, 0.25 if i % 3 == 0 else 0.12 * (i % 3)), 7)
            for j in range(segs):
                tm, sm = (ts[j] + ts[j + 1]) / 2, (s0 + s1) / 2
                if torn(tm + ragged, sm) or lost(tm + ragged, sm, side):
                    continue
                edge = lost(ts[j + 1] + ragged, sm, side) or lost(ts[j] + ragged, sm, side) or torn(ts[j + 1] + ragged, sm) or torn(ts[j] + ragged, sm)
                a, b = (lerp(H.point(ts[q], s0, side), H.point(ts[q], s1, side), 0.5) for q in (j, j + 1))
                up = sub(H.point(tm, s1, side), H.point(tm, s0, side))
                c = frame(lerp(a, b, 0.5), sub(b, a), up) * cf(rz=side * 5, rx=k.r(-7, 7) if edge else k.r(-0.5, 0.5))
                k.part("Strake", (length(up) * 1.2 + 0.08, 0.2, length(sub(b, a)) * 1.05), c, tone, "WoodPlanks" if i == strakes - 1 else "Wood", vary=3,
                       shadow=i >= strakes // 2)
        for j in range(segs):  # rail
            tm = (ts[j] + ts[j + 1]) / 2
            if not torn(tm, 1) and not lost(tm, 1, side):
                k.bar("Rail", H.point(ts[j], 1, side), H.point(ts[j + 1], 1, side), 0.42, 0.3, mix(wood, PALEWOOD, 0.25), extra=0.12)
    keel = [H.point(t, 0) for t in ts]
    for j in range(segs):
        k.bar("Keel", add((0, keel[j][1], keel[j][2]), (0, -0.12, 0)), add((0, keel[j + 1][1], keel[j + 1][2]), (0, -0.12, 0)), 0.5, 0.6, mix(wood, TAR, 0.4), extra=0.1)
    for i in range(ribs):
        t = -0.82 + 1.64 * i / max(ribs - 1, 1)
        for side in (-1, 1):
            top = 1.0 if not damage else k.r(0.8, 1.12)
            pts = [H.point(t, s * top, side) for s in (0, 0.42, 0.72, 1)]
            pts = [(p[0] - side * 0.2, p[1] + 0.12, p[2]) for p in pts]
            for a, b in zip(pts, pts[1:]):
                k.bar("Rib", a, b, 0.32, 0.3, mix(wood, TAR, 0.25), extra=0.15, up=(0, 0, 1), shadow=damage > 0)
    if deck:
        n = max(6, int(H.L * 0.62 / 1.5))
        for i in range(n):
            t = -0.66 + 1.32 * i / (n - 1)
            if gone and gone[0] < t < gone[1] or k.rng.random() < damage:
                continue
            w = H.half_width(t, deck) * 2 - 0.3
            k.part("Deck", (w, 0.16, H.L * 0.66 / n * 0.96), cf(0, deck, t * H.L / 2, rz=k.r(-0.6, 0.6)), mix(wood, GREYWOOD, 0.4), "WoodPlanks", solid=False)
    for i in range(benches):
        t = -0.5 + 1.05 * i / max(benches - 1, 1)
        y = deck + 1.35
        w = H.half_width(t, y)
        if not (gone and gone[0] < t < gone[1]):
            k.part("Bench", (w * 2, 0.2, 0.95), cf(0, y, t * H.L / 2), mix(wood, PALEWOOD, 0.2))
        if oars:
            for side in (-1, 1):
                if (i, side) in manned:  # a rower sits here and brings the oar in their hands
                    continue
                z = t * H.L / 2 - 1.2
                rail = H.point(z / (H.L / 2), 1, side)
                oar(k, (side * 0.7, deck + 2.6, z + 0.3), (rail[0] * 2.0 + side * 6.0, -1.0 + deck * 0.35, z - 2.4 + k.r(-0.4, 0.4)))
    for i in range(shields):
        t = -0.55 + 1.1 * i / max(shields - 1, 1)
        for side in (-1, 1):
            p = H.point(t, 0.93, side)
            c = cf(p[0] + side * 0.3, p[1], p[2], 0, 0, side * -14)
            col = (RED, OCHRE, BLUE, GREYWOOD)[(i + (side > 0) * 2) % 4]
            k.part("Shield", (0.16, 2.3, 2.3), c, col, "WoodPlanks", "Cylinder", shadow=True)
            k.part("Boss", (0.5, 0.6, 0.6), c, IRON, "Metal", "Cylinder")
    if mast:
        k.bar("Mast", (0, deck, 0.8), (0, mast, 0.8), 0.6, 0.6, wood, kind="Cylinder")
        if sail:
            y = mast * 0.9
            k.bar("Yard", (-mast * 0.42, y, 0.4), (mast * 0.42, y, 0.4), 0.4, 0.4, wood, kind="Cylinder")
            n = 5
            for i in range(n):
                x = (-0.5 + (i + 0.5) / n) * mast * 0.8
                belly = 1.4 * math.cos(x / (mast * 0.42) * 1.4)
                for j in range(3):
                    q = (0, 0.5, 1.0)[j]
                    k.part("Sail", (mast * 0.8 / n + 0.05, mast * 0.2, 0.12), cf(x, y - mast * (0.1 + 0.19 * j), 0.2 - belly * (0.5 + 0.5 * math.sin(math.pi * (q * 0.8 + 0.1))), 6 - j * 8, 0, 0),
                           sail[i % len(sail)], "Fabric", shadow=True)
    if snow:
        for side in (-1, 1):
            for j in range(segs):
                tm = (ts[j] + ts[j + 1]) / 2
                if not torn(tm, 1) and not lost(tm, 1, side) and k.rng.random() < snow:
                    a, b = H.point(ts[j], 1, side), H.point(ts[j + 1], 1, side)
                    k.bar("Snow", add(a, (0, 0.2, 0)), add(b, (0, 0.2, 0)), k.r(0.3, 0.5), k.r(0.1, 0.2), SNOW, "Snow", shadow=False, vary=4, roll=k.r(-6, 6))
    if prow:
        stem(k, H, -1, tall, prow, wood, head_scale, carve)
    if stern:
        stem(k, H, 1, tall * 0.8, stern, wood, head_scale * 0.85, False)
    if solid:
        for t, f in ((-0.68, 0.55), (-0.25, 0.92), (0.25, 0.92), (0.68, 0.55)):
            if gone and gone[0] < t < gone[1]:
                continue
            k.hull((H.B * 2 * f, H.H * 0.95, H.L * 0.24), cf(0, H.H * 0.48, t * H.L / 2 * 0.98))
