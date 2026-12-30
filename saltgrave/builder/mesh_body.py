"""Bodies for the four rigs, in the rig's own model space at k=1: ground y=0, facing -Z, arms hanging, +X right.

Limbs are sculpted for the right side only; the codec mirrors them for the left.
Sizes and joints follow builder/rigs.py.
"""
from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np

from .mesh_core import (Carve, F, blend, box, capsule, clamp01, curve, cylinder, ellipsoid, fbm, gradient, noise, paint, polyline, rgb, ridge, rot, sculpt, smax, smin,
                        sstep, torus)
from .mesh_heads import barnacle_col, barnacles, braid, grooves, lock, mirror, rust_col, wet_hair_col

TAU = 2 * np.pi


@dataclass
class Build:
    name: str
    sh: float
    hx: float
    arm: tuple  # upper w, lower w
    leg: tuple
    hand: float
    foot: float
    chest: tuple  # rx, rz at the chest
    waist: tuple
    wool: np.ndarray
    skin: np.ndarray
    leather: np.ndarray
    linen: np.ndarray
    cloak: np.ndarray | None = None
    dead: bool = True
    bare: bool = False
    seed: int = 1
    extras: dict = field(default_factory=dict)


YLVA = Build("ylva", 0.76, 0.33, (0.42, 0.36), (0.50, 0.40), 1.0, 0.40, (0.60, 0.37), (0.50, 0.345), rgb(84, 94, 102), rgb(206, 164, 140), rgb(80, 62, 48), rgb(142, 133, 114), rgb(88, 87, 80), dead=False, seed=11)
ROWER = Build("rower", 0.76, 0.33, (0.31, 0.27), (0.42, 0.33), 1.02, 0.38, (0.54, 0.31), (0.38, 0.24), rgb(74, 78, 68), rgb(122, 130, 120), rgb(58, 47, 40), rgb(112, 106, 88), bare=True, seed=23)
SHIELD = Build("shieldman", 0.84, 0.35, (0.44, 0.37), (0.54, 0.42), 1.0, 0.41, (0.66, 0.43), (0.57, 0.385), rgb(82, 68, 62), rgb(126, 130, 120), rgb(62, 49, 40), rgb(108, 100, 82), seed=37)
HALL = Build("hallvard", 1.0, 0.42, (0.58, 0.48), (0.66, 0.53), 1.24, 0.48, (0.84, 0.52), (0.72, 0.52), rgb(68, 78, 86), rgb(116, 126, 122), rgb(62, 50, 43), rgb(102, 96, 80), rgb(72, 74, 70), seed=51)


# ------------------------------------------------------------------- surface helpers
def drape(P, seed, amp=0.022, along=(5.0, 1.5, 5.0)):
    """Hanging folds: sharp crests, mostly vertical, broken by cross pulls."""
    a = ridge(P + 0.10 * noise(P, 2.1, seed)[:, None], along, 2, seed) - 0.42
    b = ridge(P @ rot(0, 0, 38), (6.5, 2.2, 6.5), 2, seed + 5) - 0.42
    return amp * (1.5 * a + 0.8 * b) + amp * 0.35 * noise(P, 9, seed + 2)


def trunk(P, ys, rx, rz, cz, sq=2.3):
    """Body of elliptic slices. sq > 2 squares the slices a little."""
    y = P[:, 1]
    a, b, c = np.interp(y, ys, rx), np.interp(y, ys, rz), np.interp(y, ys, cz)
    k = (np.abs(P[:, 0] / a) ** sq + np.abs((P[:, 2] - c) / b) ** sq) ** (1 / sq)
    return (k - 1) * np.minimum(a, b) * 0.92


def shell(d, t):
    return np.maximum(d, -(d + t))


def cloth(base, seed, wear=0.5, salt=0.35, wet=0.0):
    def f(P, N, ao):
        v = fbm(P, 2.2, 4, seed)
        col = blend(paint(base * 0.78, len(P)), base * 1.22, clamp01(0.5 + 0.55 * v))
        col = blend(col, base * 1.4 + 0.03, wear * 0.45 * sstep(0.90, 1.0, ao) * clamp01(0.5 + noise(P, 11, seed + 1)))
        col = blend(col, rgb(170, 174, 172), salt * sstep(0.45, 1.0, N[:, 1]) * sstep(-0.1, 0.6, fbm(P, 5, 3, seed + 2)))
        if wet:
            col = col * (1 - wet * sstep(-0.3, 0.6, fbm(P, 1.6, 3, seed + 4)) * 0.45)[:, None]
        return col * (0.26 + 0.74 * ao)[:, None]
    return f


def hide(base, seed, edge=0.7):
    def f(P, N, ao):
        v = fbm(P, 3.0, 4, seed)
        col = blend(paint(base * 0.7, len(P)), base * 1.25, clamp01(0.5 + 0.6 * v))
        col = blend(col, base * 1.7 + 0.04, edge * sstep(0.93, 1.0, ao) * clamp01(0.4 + noise(P, 9, seed + 1)))
        return col * (0.24 + 0.76 * ao)[:, None]
    return f


def dead_skin(b: Build):
    def f(P, N, ao):
        col = blend(paint(b.skin, len(P)), b.skin * np.array([0.70, 0.80, 0.80], F), sstep(-0.1, 0.8, fbm(P, 4, 4, b.seed)))
        if b.dead:
            vein = sstep(0.90, 0.99, 1 - np.abs(noise(P + 0.05 * noise(P, 7, 3)[:, None], 4.6, b.seed + 4)))
            col = blend(col, rgb(74, 84, 98), 0.45 * vein)
            col = blend(col, rgb(70, 66, 56), 0.35 * sstep(0.2, 0.8, fbm(P, 3, 4, b.seed + 8)))
        else:
            col = blend(col, rgb(190, 112, 94), 0.25 * sstep(0.0, 0.8, noise(P, 7, 3)))
        return col * (0.30 + 0.70 * ao)[:, None]
    return f


def rope_field(P, pts, r, twist=26.0):
    """Laid rope: a tube with a helical groove."""
    c = np.asarray(pts, F)
    best = np.full(len(P), 1e3, F)
    ph = np.zeros(len(P), F)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))])
    for i in range(len(c) - 1):
        ab = c[i + 1] - c[i]
        L = np.linalg.norm(ab) + 1e-9
        t = clamp01((P - c[i]) @ ab / L**2)
        v = P - c[i] - t[:, None] * ab
        d = np.linalg.norm(v, axis=1)
        m = d < best
        if m.any():
            u = np.cross(ab / L, [0.31, 0.9, 0.31])
            u /= np.linalg.norm(u) + 1e-9
            w = np.cross(ab / L, u)
            ph[m] = (np.arctan2(v[m] @ w, v[m] @ u) * 3 + (s[i] + t[m] * L) * twist / r * 0.055)
            best[m] = d[m]
    return best - r * (0.80 + 0.26 * np.abs(np.sin(ph / 2)))


def near(P, lo, hi, pad, f):
    """Evaluate f only inside a box."""
    lo, hi = np.asarray(lo, F) - pad, np.asarray(hi, F) + pad
    d = np.full(len(P), 1e2, F)
    i = np.flatnonzero(((P > lo) & (P < hi)).all(1))
    if len(i):
        d[i] = f(P[i])
    return d


def ropes(P, pts, r, twist=26.0):
    pts = np.asarray(pts, F)
    return near(P, pts.min(0), pts.max(0), r + 0.06, lambda q: rope_field(q, pts, r, twist))


def bone_box(b, lo, hi, side=None):
    return lo, hi


# ------------------------------------------------------------------- limbs
def upper_arm(b: Build):
    x, r = b.sh, b.arm[0] / 2

    def flesh(P):
        s = Carve(P)
        s.d = capsule(P, (x, 4.26, 0), (x, 3.30, 0), r * 0.92, r * 0.70)
        if b.name != "hallvard":
            s.blob((x + 0.03, 4.18, 0.0), (r * 1.18, 0.27, r * 1.20), 0.12)
        s.blob((x - 0.01, 3.80, -r * 0.42), (r * 0.62, 0.30, r * 0.66), 0.10)
        s.blob((x + 0.01, 3.78, r * 0.42), (r * 0.62, 0.33, r * 0.62), 0.10)
        s.blob((x, 3.33, 0.03), (r * 0.72, 0.13, r * 0.78), 0.08)
        return s.d + 0.004 * noise(P, 9, b.seed)

    def sleeve(P, long=True):
        cape = b.name in ("ylva", "hallvard")  # stays under the shoulder cape
        s = capsule(P, (x, 4.10 if cape else 4.28, 0), (x, 3.34, 0.0), r * (0.98 if cape else 1.10), r * 1.02)
        if not cape:
            s = smin(s, ellipsoid(P, (x + 0.01, 4.16, 0), (r * 1.18, 0.30, r * 1.20)), 0.10)
        y = P[:, 1]
        bunch = 0.016 * np.sin(y * 34 + 3.0 * noise(P, 3.0, b.seed)) * sstep(3.75, 3.40, y)  # cloth gathers at the elbow
        return s + drape(P, b.seed + 3, 0.018) + bunch

    out = []
    if b.bare or b.name == "hallvard":
        cut = 3.72 if b.name == "hallvard" else 4.02
        out.append(sculpt(flesh, (x - 0.42, 3.10, -0.44), (x + 0.44, 4.62, 0.44), 0.021, 2000, "skin", dead_skin(b), ao=lambda P: np.where(P[:, 1] > cut, -0.02, 1.0), ao_reach=0.12))

        def torn(P):
            jag = 0.10 * noise(P * [1, 0.2, 1], 7, 3) + 0.05 * noise(P, 17, 5)
            d = (sleeve(P) if b.name == "hallvard" else np.minimum(flesh(P) - 0.035, sleeve(P))) - 0.01
            return smax(shell(d, 0.045), -(P[:, 1] - cut - jag), 0.01)
        out.append(sculpt(torn, (x - 0.52, 3.5, -0.54), (x + 0.54, 4.75, 0.54), 0.018, 2600, "wool", cloth(b.wool, b.seed, wet=0.6), ao=flesh, ao_reach=0.12))
        return out
    out.append(sculpt(sleeve, (x - 0.44, 3.0, -0.46), (x + 0.46, 4.72, 0.46), 0.018, 3000, "wool", cloth(b.wool, b.seed), ao_reach=0.14))
    if b.name == "shieldman":  # layered leather pauldron with iron studs
        def paul(P):
            d = np.full(len(P), 9.0, F)
            for k in range(3):
                o = ellipsoid(P, (x + 0.02, 4.16 - 0.10 * k, 0), (r * 1.38 - 0.02 * k, 0.32, r * 1.44 - 0.02 * k))
                o = smax(shell(o, 0.040), -(P[:, 1] - (4.10 - 0.15 * k) - 0.05 * np.abs(P[:, 2]) / 0.3), 0.012)
                o = smax(o, (P[:, 1] - (4.34 - 0.14 * k)) if k else -1 + 0 * P[:, 1], 0.012)
                d = np.minimum(d, smax(o, -(P[:, 0] - x + 0.20), 0.02))
            return d

        def studs(P):
            s = Carve(P)
            for k in range(3):
                for a in np.linspace(-1.15, 1.15, 7):
                    p = np.array([x + 0.03 + np.cos(a) * r * 1.35, 4.12 - 0.15 * k + 0.05 * abs(np.sin(a)), np.sin(a) * r * 1.55], F)
                    for _ in range(5):
                        p = p - gradient(paul, p[None], 0.01)[0] * paul(p[None])[0]
                    s.blob(p, (0.024, 0.024, 0.024), 0.0)
            return s.d
        out.append(sculpt(paul, (x - 0.3, 3.55, -0.5), (x + 0.5, 4.7, 0.5), 0.0155, 2200, "leather", hide(b.leather, 5), ao_reach=0.10))
        out.append(sculpt(studs, (x - 0.1, 3.6, -0.5), (x + 0.5, 4.5, 0.5), 0.011, 900, "iron", rgb(130, 128, 128), specks=0))
    return out


def lower_arm(b: Build):
    x, r = b.sh, b.arm[1] / 2

    def flesh(P):
        s = Carve(P)
        s.d = capsule(P, (x, 3.30, 0), (x, 2.42, -0.01), r * 0.95, r * 0.62)
        s.blob((x + 0.03, 3.08, -0.02), (r * 0.92, 0.30, r * 0.95), 0.10)
        s.blob((x - 0.03, 3.05, 0.05), (r * 0.80, 0.28, r * 0.80), 0.10)
        s.blob((x + 0.02, 3.31, 0.10), (0.07, 0.09, 0.07), 0.06)
        for z in (-0.35, 0.0, 0.35):  # tendons to the wrist
            s.tube([(x + 0.02, 2.85, z * r), (x + 0.03, 2.44, z * r * 0.8)], [0.02, 0.028], 0.05)
        s.blob((x + r * 0.55, 2.47, 0.06), (0.04, 0.05, 0.05), 0.04)
        return s.d + 0.004 * noise(P, 10, b.seed)

    def wrapped(y0, y1, h, seed):
        def f(P):
            th = np.arctan2(P[:, 2], P[:, 0] - x)
            q = (P[:, 1] + 0.012 * np.sin(th * 2 + 1) + th / TAU * h) / h
            t = q - np.floor(q)
            d = flesh(P) - 0.022 - 0.024 * (1 - t) * sstep(0.0, 0.20, t) - 0.004 * noise(P, 16, seed)
            return smax(shell(d, 0.06), np.maximum(P[:, 1] - y1, y0 - P[:, 1]), 0.015)
        return f

    lo, hi = (x - 0.40, 2.28, -0.40), (x + 0.40, 3.56, 0.40)
    out = []
    if b.name == "ylva":
        wool = lambda P: smax(capsule(P, (x, 3.32, 0), (x, 2.9, 0), r * 1.12, r * 1.02) + drape(P, 4, 0.016) + 0.012 * np.sin(P[:, 1] * 44 + 3 * noise(P, 4, 3)), 3.0 - P[:, 1], 0.03)
        lin = wrapped(2.52, 3.08, 0.105, 7)
        cuff = lambda P: smax(shell(capsule(P, (x, 2.75, 0), (x, 2.36, 0), r * 1.12, r * 0.80) + 0.006 * noise(P, 9, 2), 0.045), np.maximum(P[:, 1] - 2.70 - 0.03 * np.sin(np.arctan2(P[:, 2], P[:, 0] - x) * 2), 2.36 - P[:, 1]), 0.014)
        out.append(sculpt(wool, lo, hi, 0.018, 1300, "wool", cloth(b.wool, 8), ao_reach=0.1))
        out.append(sculpt(lin, lo, hi, 0.0145, 2400, "wool", cloth(b.linen, 9, 0.7, 0.1), ao=wool, ao_reach=0.07))
        out.append(sculpt(cuff, lo, hi, 0.0145, 1300, "leather", hide(b.leather, 3), ao=lin, ao_reach=0.08))
        return out
    if b.name == "shieldman":
        brace = lambda P: smax(flesh(P) - 0.034 - 0.004 * noise(P, 9, 4), np.maximum(P[:, 1] - 3.14, 2.44 - P[:, 1]), 0.02)

        def bands(P):
            d = np.full(len(P), 9.0, F)
            f = flesh(P)
            for y in (3.02, 2.79, 2.56):
                d = np.minimum(d, np.maximum(f - 0.056, np.abs(P[:, 1] - y - 0.01 * P[:, 2]) - 0.034))
            return smax(d, -(f - 0.02), 0.004)
        out.append(sculpt(lambda P: capsule(P, (x, 3.34, 0), (x, 3.05, 0), r * 1.12, r * 1.05) + drape(P, 4, 0.016), lo, hi, 0.018, 900, "wool", cloth(b.wool, 8), ao_reach=0.1))
        out.append(sculpt(brace, lo, hi, 0.016, 1700, "leather", hide(b.leather, 6), ao=bands, ao_reach=0.08))
        out.append(sculpt(bands, lo, hi, 0.0125, 1500, "iron", rust_col(rgb(120, 118, 118), 4), ao=brace, ao_reach=0.06))
        return out
    out.append(sculpt(flesh, lo, hi, 0.0165, 2300, "skin", dead_skin(b), ao_reach=0.12))
    if b.name == "hallvard":  # rope wound on the wrists: he tied himself to the oar
        n = 5
        t = np.linspace(0, n * TAU, n * 14)
        pts = np.stack([x + np.cos(t) * 0.245, 2.80 - 0.088 * t / TAU + 0.012 * np.sin(t * 1.3), np.sin(t) * 0.255], 1)
        end = curve([pts[-1], (x + 0.27, 2.30, 0.12), (x + 0.30, 2.05, 0.15), (x + 0.27, 1.80, 0.11), (x + 0.29, 1.66, 0.10)], 14)
        f = lambda P: np.minimum(ropes(P, pts, 0.052), ropes(P, end, 0.038))
        out.append(sculpt(f, (x - 0.36, 1.58, -0.36), (x + 0.42, 2.95, 0.36), 0.0135, 4600, "wool", cloth(rgb(112, 103, 84), 4, 0.6, 0.2, 0.3), ao=flesh, ao_reach=0.07))
    return out


def fist(b: Build):
    """Closed hand around an axis along Z."""
    x, y, z = b.sh, 2.2, -0.02
    s = b.hand
    o = np.array([x, y, z], F)

    def flesh(P):
        c = Carve((P - o) / s)
        c.d = capsule(c.P, (0.01, 0.24, 0.02), (0.055, 0.12, 0.01), 0.095, 0.085)
        c.add(box(c.P, (0.082, 0.045, 0.0), (0.045, 0.105, 0.165), 0.042, rot(0, 0, -6)), 0.07)
        for i in range(4):
            zz = -0.132 + 0.088 * i
            r = (0.046, 0.049, 0.047, 0.041)[i]
            d = (0.0, 0.010, 0.006, -0.008)[i]
            p = [(0.105, -0.045 - d, zz), (0.062, -0.148 - d, zz * 1.02), (-0.062, -0.150 - d, zz * 1.0), (-0.128, -0.062, zz * 0.97), (-0.092, 0.012, zz * 0.95)]
            c.tube(p, [r * 1.06, r, r * 0.97, r * 0.90, r * 0.74], 0.012)
            c.blob((0.118, -0.050 - d, zz), (r * 0.72, r * 0.85, r * 0.80), 0.03)
            c.blob((0.070, -0.165 - d, zz), (r * 0.7, r * 0.6, r * 0.72), 0.025)
            c.tube([(0.10, 0.10, zz * 0.6), (0.125, -0.02, zz)], [0.012, 0.014], 0.03)
        c.tube([(0.045, 0.125, -0.120), (-0.02, 0.095, -0.200), (-0.100, 0.035, -0.205), (-0.150, -0.030, -0.150)], [0.062, 0.054, 0.047, 0.036], 0.03)
        return c.d * s + 0.003 * noise(P, 16, b.seed)

    lo, hi = (x - 0.25 * s, y - 0.25 * s, z - 0.29 * s), (x + 0.22 * s, y + 0.36 * s, z + 0.24 * s)

    def nails(P, col):
        q = (P - o) / s
        for i in range(4):
            zz = (-0.132 + 0.088 * i) * 0.95
            d = np.linalg.norm((q - np.array([-0.118, 0.010, zz], F)) / np.array([0.03, 0.028, 0.026], F), axis=1)
            col = blend(col, rgb(104, 96, 80) if b.dead else rgb(196, 160, 140), 0.8 * (1 - sstep(0.7, 1.0, d)))
        return col

    if b.name == "ylva":
        base = hide(b.leather, 12, 0.9)
        f = lambda P, N, ao: blend(base(P, N, ao), b.linen * 0.85, 0.55 * sstep(0.02, -0.08, P[:, 0] - x) * clamp01(0.4 + 0.8 * noise(P, 8, 3)))
        glove = lambda P: flesh(P) - 0.006 + 0.0035 * np.sin((P[:, 1] + P[:, 0]) * 120 + 5 * noise(P, 8, 2)) * sstep(0.35, 0.0, np.abs(P[:, 1] - 2.12) / 0.2)
        return [sculpt(glove, lo, hi, 0.0105, 3000, "leather", f, ao_reach=0.07)]
    sk = dead_skin(b)
    return [sculpt(flesh, lo, hi, 0.0105 * min(s, 1.15), 3000, "skin", lambda P, N, ao: nails(P, sk(P, N, ao)), ao_reach=0.07)]


def hem_field(b: Build, top=2.98, hem=1.80, flare=0.20, tat=0.0):
    """Half of the tunic skirt. It rides on the thigh, so the halves part with the stride."""
    def f(P):
        y = P[:, 1]
        t = clamp01((top - y) / (top - hem))
        a, c = b.waist[0] + 0.045 + flare * t, b.waist[1] + 0.055 + flare * 0.85 * t
        th = np.arctan2(P[:, 0] / a, -P[:, 2] / c)
        wave = (0.020 + 0.050 * t) * np.sin(th * 9.0 + 1.6 * noise(P * [1, 0.3, 1], 1.6, b.seed)) + 0.018 * t * np.sin(th * 21 + 2 * noise(P, 2, b.seed + 3))
        d = (np.sqrt((P[:, 0] / a) ** 2 + (P[:, 2] / c) ** 2) - 1) * min(a.min(), c.min()) * 0.95 - wave
        edge = hem + 0.03 * np.sin(th * 5) + tat * (0.30 * noise(P * [1, 0.05, 1], 5.5, 9) + 0.12 * noise(P * [1, 0.1, 1], 15, 2))
        d = shell(d, 0.055)
        d = np.minimum(d, np.maximum(np.abs(d) - 0.012, np.abs(y - edge - 0.035) - 0.022)) if not tat else d
        d = smax(d, np.maximum(y - top, edge - y), 0.016)
        return smax(d, -(P[:, 0] + 0.02 + 0.03 * t * np.sin(y * 5)), 0.02)
    return f


def thigh(b: Build):
    x, r = b.hx, b.leg[0] / 2

    def leg(P):
        s = capsule(P, (x, 2.74, 0), (x, 1.52, -0.01), r * 1.02, r * 0.80)
        s = smin(s, ellipsoid(P, (x + 0.02, 2.35, -0.03), (r * 1.10, 0.48, r * 1.12)), 0.12)
        s = smin(s, ellipsoid(P, (x, 1.56, -0.05), (r * 0.80, 0.16, r * 0.84)), 0.08)
        return s + drape(P, b.seed + 6, 0.018) + 0.016 * np.sin(P[:, 1] * 30 + 3 * noise(P, 3, 5)) * sstep(1.95, 1.60, P[:, 1])

    hemy = {"ylva": 1.82, "rower": 1.70, "shieldman": 1.75, "hallvard": 1.58}[b.name]
    tat = {"rower": 1.0, "hallvard": 0.55}.get(b.name, 0.0)
    hem = hem_field(b, 2.98, hemy, 0.16 if b.name != "hallvard" else 0.20, tat)
    w = b.waist[0] + 0.36
    trousers = b.wool * np.array([0.72, 0.66, 0.62], F)
    return [
        sculpt(leg, (x - 0.46, 1.24, -0.48), (x + 0.48, 2.98, 0.48), 0.024, 1500, "wool", cloth(trousers, b.seed + 2, wet=0.4 if b.dead else 0), ao=hem, ao_reach=0.16),
        sculpt(hem, (-0.10, hemy - (0.34 if tat else 0.08), -b.waist[1] - 0.40), (w, 3.04, b.waist[1] + 0.40), 0.0185, 4200, "wool", cloth(b.wool, b.seed, wet=0.5 if b.dead else 0.0), ao=leg, ao_reach=0.14),
    ]


def shin(b: Build):
    x, r = b.hx, b.leg[1] / 2

    def flesh(P):
        s = capsule(P, (x, 1.52, -0.01), (x, 0.36, 0.02), r * 0.96, r * 0.62)
        s = smin(s, ellipsoid(P, (x + 0.01, 1.14, 0.075), (r * 0.94, 0.34, r * 0.92)), 0.10)
        s = smin(s, ellipsoid(P, (x, 1.52, -0.075), (r * 0.66, 0.12, r * 0.60)), 0.07)
        s = smin(s, capsule(P, (x, 1.40, -r * 0.62), (x, 0.55, -r * 0.42), 0.05, 0.04), 0.07)
        s = smin(s, ellipsoid(P, (x + r * 0.55, 0.40, 0.03), (0.05, 0.06, 0.06)), 0.05)
        return s + 0.004 * noise(P, 8, b.seed)

    def wraps(y0, y1, h=0.115, gap=0.0):
        def f(P):
            th = np.arctan2(P[:, 2], P[:, 0] - x)
            q = (P[:, 1] + 0.018 * np.sin(th + 0.8) + th / TAU * h) / h
            t = q - np.floor(q)
            d = flesh(P) - 0.030 - 0.032 * (1 - t) * sstep(0.0, 0.22, t) - 0.008 * noise(P, 5, b.seed)
            jag = gap * 0.06 * noise(P, 10, 3)
            return smax(shell(d, 0.075), np.maximum(P[:, 1] - y1 + jag, y0 - P[:, 1] + jag), 0.016)
        return f

    def shaft(top):
        def f(P):
            y = P[:, 1]
            d = capsule(P, (x, 1.0, 0.03), (x, 0.32, 0.02), r * 1.20, r * 1.00)
            d = d + 0.022 * np.sin(y * 32 + 2.4 * noise(P, 3.4, b.seed)) * sstep(0.78, 0.45, y) + 0.010 * noise(P, 7, 3)
            d = smax(shell(d, 0.06), y - top, 0.02)
            th = np.arctan2(P[:, 2], P[:, 0] - x)
            fold = shell(capsule(P, (x, 1.0, 0.03), (x, 0.4, 0.02), r * 1.36, r * 1.24) + 0.012 * np.sin(th * 7), 0.05)
            d = smin(d, smax(fold, np.maximum(y - top - 0.02, top - 0.17 + 0.02 * np.sin(th * 4) - y), 0.02), 0.012)
            for yy in (0.46, 0.60):
                d = smin(d, torus(P, (x, yy + 0.03 * np.sin(2), 0.022), r * 1.07, 0.020, 1, 1.5), 0.006)
            return d
        return f

    lo, hi = (x - 0.44, 0.16, -0.46), (x + 0.44, 1.80, 0.48)
    legs = {"ylva": ((0.76, 1.44), 0.86), "rower": ((0.70, 1.26), None), "shieldman": ((0.80, 1.44), 0.90), "hallvard": ((0.78, 1.46), 0.92)}[b.name]
    w = wraps(*legs[0], 0.118 * (b.leg[1] / 0.42) ** 0.6, 1.0 if b.dead else 0.3)
    trousers = b.wool * np.array([0.72, 0.66, 0.62], F)
    out = []
    if legs[1]:
        sh = shaft(legs[1])
        knee = lambda P: smax(flesh(P) - 0.045 + drape(P, 4, 0.016), 1.30 - P[:, 1], 0.03)
        out += [sculpt(knee, lo, hi, 0.019, 700, "wool", cloth(trousers, b.seed + 2), ao=w, ao_reach=0.1),
                sculpt(w, lo, hi, 0.0165, 2700, "wool", cloth(b.linen, b.seed + 4, 0.7, 0.1, 0.5 if b.dead else 0.1), ao=sh, ao_reach=0.07),
                sculpt(sh, lo, hi, 0.0165, 2300, "leather", hide(b.leather, b.seed), ao=w, ao_reach=0.1)]
    else:
        out += [sculpt(flesh, lo, hi, 0.018, 1900, "skin", dead_skin(b), ao=w, ao_reach=0.1), sculpt(w, lo, hi, 0.0155, 2300, "wool", cloth(b.linen, b.seed + 4, 0.6, 0.1, 0.5), ao=flesh, ao_reach=0.07)]
    return out


def boot(b: Build):
    x, w = b.hx, b.foot / 2
    L = 1.12 if b.name == "hallvard" else 1.0

    def upper(P):
        q = P.copy()
        q[:, 0] -= x
        s = Carve(q)
        s.d = capsule(q, (0, 0.46, 0.03), (0, 0.20, 0.06), w * 0.98, w * 0.96)
        s.add(ellipsoid(q, (0, 0.17, 0.12), (w * 0.86, 0.17, 0.24)), 0.08)
        s.add(ellipsoid(q, (0.012, 0.165, -0.34 * L), (w * 1.02, 0.145, 0.34 * L)), 0.10)
        s.add(capsule(q, (0, 0.34, -0.03), (0.01, 0.19, -0.42 * L), w * 0.74, w * 0.60), 0.10)
        crease = 0.011 * np.sin(q[:, 2] * 46 + 2 * noise(q, 4, 3)) * sstep(0.16, 0.02, np.abs(q[:, 2] + 0.20)) * sstep(0.12, 0.26, q[:, 1])
        seam = 0.010 * np.exp(-((q[:, 0] - 0.01) / 0.010) ** 2) * (q[:, 2] < -0.08)
        d = s.d + crease - seam + 0.005 * noise(q, 8, b.seed)
        for z0, y0, z1, y1 in ((-0.02, 0.36, 0.22, 0.20), (-0.16, 0.30, 0.14, 0.12)):  # straps
            n = np.array([0, z0 - z1, -(y0 - y1)], F)
            n = n / np.linalg.norm(n)
            h = np.abs((q - np.array([0, y0, z0], F)) @ n) - 0.030
            d = smin(d, np.maximum(d - 0.016, h), 0.006)
        return smax(d, 0.055 - q[:, 1], 0.02)

    def sole(P):
        q = P.copy()
        q[:, 0] -= x
        d2 = np.minimum(ellipsoid(q * [1, 0.001, 1], (0.012, 0, -0.33 * L), (w * 1.07, 9, 0.37 * L)), ellipsoid(q * [1, 0.001, 1], (0, 0, 0.14), (w * 0.93, 9, 0.26)))
        d2 = smin(d2, box(q, (0, 0.04, -0.1), (w * 0.82, 0.2, 0.28), 0.05), 0.10)
        return smax(d2, np.abs(q[:, 1] - 0.036) - 0.034, 0.012)
    lo, hi = (x - 0.32, -0.02, -0.80 * L), (x + 0.32, 0.66, 0.46)
    return [sculpt(upper, lo, hi, 0.0155, 2600, "leather", hide(b.leather, b.seed + 1), ao=sole, ao_reach=0.1),
            sculpt(sole, lo, hi, 0.0155, 700, "leather", hide(b.leather * 0.5, 3), ao=upper, ao_reach=0.06)]


def bare_foot(b: Build):
    x, w = b.hx, b.foot / 2

    def f(P):
        q = P.copy()
        q[:, 0] -= x
        s = Carve(q)
        s.d = capsule(q, (0, 0.44, 0.03), (0, 0.24, 0.05), w * 0.74, w * 0.72)
        s.add(ellipsoid(q, (0, 0.115, 0.15), (w * 0.66, 0.125, 0.16)), 0.08)
        s.add(capsule(q, (0, 0.27, -0.02), (-0.01, 0.11, -0.36), w * 0.62, w * 0.50), 0.09)
        s.add(ellipsoid(q, (0.0, 0.075, -0.36), (w * 0.94, 0.075, 0.15)), 0.06)
        for sx in (-1, 1):
            s.blob((sx * w * 0.70, 0.30, 0.05), (0.035, 0.045, 0.045), 0.03)
        for i in range(5):
            u = -w * 0.70 + i * w * 0.36
            r = (0.052, 0.036, 0.034, 0.032, 0.029)[i]
            z = (-0.565, -0.575, -0.550, -0.515, -0.470)[i]
            s.tube([(u * 0.96, 0.085, z + 0.17), (u, 0.068, z + 0.06), (u, 0.042, z)], [r * 1.05, r, r * 0.85], 0.014)
            s.tube([(u * 0.3, 0.24, -0.12), (u * 0.9, 0.105, -0.38)], [0.012, 0.013], 0.03)
        return smax(s.d, 0.004 - q[:, 1], 0.01) + 0.003 * noise(q, 12, 3)
    return [sculpt(f, (x - 0.26, -0.02, -0.66), (x + 0.26, 0.60, 0.36), 0.0125, 2600, "skin", dead_skin(b), ao_reach=0.08)]


# ------------------------------------------------------------------- hips
def buckle(P, c, s=1.0, R=None):
    q = P - np.asarray(c, F)
    if R is not None:
        q = q @ R
    ring = np.hypot(np.sqrt(np.maximum(np.hypot(q[:, 0] / 1.15, q[:, 1]) - 0.082 * s, -9) ** 2), q[:, 2]) - 0.020 * s
    pin = capsule(q, (-0.10 * s, 0.0, -0.012), (0.095 * s, 0.004, -0.022), 0.011 * s)
    plate = box(q, (0.155 * s, 0, 0.006), (0.055 * s, 0.062 * s, 0.012), 0.008)
    return np.minimum(np.minimum(ring, pin), plate)


def hips(b: Build):
    rx, rz = b.waist
    ys = [2.40, 2.65, 2.95, 3.30]

    def body(P):
        d = trunk(P, ys, [rx * 0.92, rx * 1.02, rx, rx], [rz * 0.96, rz * 1.06, rz, rz], [0.02, 0.02, 0.0, 0.0])
        d = d + drape(P, b.seed + 1, 0.016)
        return smax(d, np.maximum(P[:, 1] - (3.13 if b.name == "rower" else 3.24), 2.46 - P[:, 1] + 0.25 * np.maximum(np.abs(P[:, 0]) - 0.1, 0)), 0.05)

    yb = 3.02
    plain = lambda P: trunk(P, ys, [rx * 0.92, rx * 1.02, rx, rx], [rz * 0.96, rz * 1.06, rz, rz], [0.02, 0.02, 0.0, 0.0])
    out = []
    lo, hi = (-rx - 0.34, 2.30, -rz - 0.34), (rx + 0.34, 3.32, rz + 0.36)
    gear = []
    if b.name in ("ylva", "shieldman"):
        h = 0.080 if b.name == "ylva" else 0.095

        def belt(P):
            y = P[:, 1] - yb - 0.02 * np.sin(np.arctan2(P[:, 0], P[:, 2]) + 0.6)
            d = plain(P) - 0.052 - 0.008 * np.exp(-(((np.abs(y) - h + 0.018) / 0.010) ** 2))
            d = smax(shell(d, 0.055), np.abs(y) - h, 0.014)
            tail = polyline(P, curve([(0.18, yb, -rz - 0.066), (0.30, yb - 0.03, -rz - 0.075), (0.335, yb - 0.22, -rz - 0.085), (0.32, yb - 0.46, -rz - 0.10)], 10), np.full(10, 0.045, F), 0.30, (0, 0, 1))
            return np.minimum(d, tail)
        iron = lambda P: buckle(P, (0.02, yb, -rz - 0.080), 1.15 if b.name == "shieldman" else 1.0)
        gear = [belt, iron]
        if b.name == "ylva":
            def pouch(P):  # knife sheath, and a flat pouch behind the hip
                d = polyline(P, np.array([(0.575, 3.00, -0.12), (0.615, 2.74, -0.06), (0.645, 2.44, 0.02)], F), np.array([0.062, 0.058, 0.026], F), 0.45, (1, 0, 0))
                bag = box(P, (0.42, 2.80, 0.30), (0.115, 0.135, 0.06), 0.045, rot(0, 48, 0)) - 0.006 * noise(P, 9, 2)
                flap = smax(shell(bag - 0.018, 0.024), 2.80 + 0.10 * np.abs(P[:, 0] - 0.42) - P[:, 1], 0.01)
                return np.minimum(d, np.minimum(bag, flap))
            grip = lambda P: np.minimum(polyline(P, np.array([(0.572, 3.03, -0.125), (0.560, 3.16, -0.155), (0.552, 3.26, -0.18)], F), np.array([0.036, 0.030, 0.042], F)),
                                        ellipsoid(P, (0.551, 3.275, -0.183), (0.040, 0.026, 0.046)))
            hp = curve([(-0.545, 3.00, -0.02), (-0.640, 2.84, -0.10), (-0.680, 2.66, -0.24), (-0.640, 2.55, -0.40), (-0.575, 2.53, -0.54)], 16)
            horn = lambda P: polyline(P, hp, np.linspace(0.105, 0.018, 16)) + 0.004 * np.sin(np.linalg.norm(P - hp[0], axis=1) * 70)
            fit = lambda P: np.minimum(torus((P - hp[0]) @ rot(28, 0, 32), (0, 0, 0), 0.100, 0.014, 1, 1.8), ellipsoid(P, hp[-1], (0.026, 0.026, 0.034)))
            coil = np.concatenate([np.stack([np.cos(t) * (0.20 + 0.004 * k), np.sin(t) * (0.215 + 0.006 * np.sin(k * 2)), np.full(26, 0.030 * k)], 1) for k, t in enumerate([np.linspace(0, TAU, 26) + 0.3 * k for k in range(4)])]).astype(F)
            coil = coil @ rot(4, -24, 6).T + np.array([-0.27, 2.80, 0.395], F)
            out += [sculpt(pouch, lo, hi, 0.0135, 1700, "leather", hide(b.leather * 0.8, 5), ao=plain, ao_reach=0.08),
                    sculpt(grip, (0.46, 2.92, -0.30), (0.68, 3.36, -0.02), 0.009, 500, "wood", hide(rgb(150, 116, 80), 2)),
                    sculpt(horn, (-0.86, 2.34, -0.64), (-0.36, 3.18, 0.14), 0.0125, 1100, "bone", lambda P, N, ao: blend(paint(rgb(206, 190, 156), len(P)), rgb(82, 62, 46), sstep(-0.18, -0.52, P[:, 2] + 0.05 * noise(P, 8, 2))) * (0.35 + 0.65 * ao)[:, None], ao=plain, ao_reach=0.08),
                    sculpt(fit, (-0.80, 2.42, -0.62), (-0.36, 3.20, 0.16), 0.0085, 700, "iron", rgb(150, 142, 122), specks=0),
                    sculpt(lambda P: ropes(P, coil, 0.030), (-0.62, 2.50, 0.18), (0.10, 3.10, 0.66), 0.0105, 3600, "wool", cloth(rgb(118, 108, 86), 4, 0.6, 0.1), ao=plain, ao_reach=0.05)]
        out += [sculpt(belt, lo, hi, 0.0145, 1900, "leather", hide(b.leather * 0.72, 9), ao=body, ao_reach=0.07),
                sculpt(iron, (-0.2, 2.86, -rz - 0.2), (0.32, 3.18, -rz + 0.02), 0.0075, 1000, "iron", rust_col(rgb(150, 148, 146), 3, 0.8), ao=belt, ao_reach=0.05)]
    else:
        n = 2 if b.name == "rower" else 3
        r = 0.045 if b.name == "rower" else 0.060
        t = np.linspace(0, n * TAU, n * 30)
        pts = np.stack([np.sin(t) * (rx + 0.045), yb + 0.05 * (n - 1) - r * 1.9 * t / TAU + 0.014 * np.sin(t * 1.7), -np.cos(t) * (rz + 0.05)], 1)
        side = 0.2 if b.name == "rower" else -0.33
        a = np.array([side, yb, -rz - 0.07])
        e1 = curve([a, a + [0.03, -0.22, -0.035], a + [0.05, -0.55, -0.03], a + [0.03, -0.72, -0.02]], 12)
        e2 = curve([a, a + [-0.08, -0.16, -0.04], a + [-0.10, -0.40, -0.03]], 8)

        def f(P):
            d = np.minimum(ropes(P, pts, r), np.minimum(ropes(P, e1, r * 0.85), ropes(P, e2, r * 0.85)))
            knot = near(P, a - 0.12, a + 0.12, 0.05, lambda q: torus((q - a.astype(F)) @ rot(60, 20, 30), (0, 0, 0), r * 1.1, r * 0.9, 1))
            ends = near(P, e1[-1] - 0.1, e1[-1] + 0.1, 0.05, lambda q: ellipsoid(q, e1[-1], (r * 1.5, r * 1.8, r * 1.5)))
            return np.minimum(d, np.minimum(knot, ends))
        out.append(sculpt(f, (-rx - 0.2, 2.18, -rz - 0.28), (rx + 0.2, 3.34, rz + 0.2), 0.0145, 5200, "wool", cloth(rgb(108, 99, 80), 6, 0.6, 0.25, 0.4), ao=body, ao_reach=0.07))
        if b.name == "hallvard":  # a child's boat on a cord; he carried it out and back
            c = np.array([0.34, 2.52, -0.70], F)

            def toy(P):
                q = (P - c) @ rot(0, 0, 8)
                t = np.abs(q[:, 0]) / 0.20
                w = 0.075 * np.sqrt(np.maximum(1 - t**2.2, 0)) + 0.004
                keel = -0.062 + 0.055 * t**3
                hull = np.maximum(np.abs(q[:, 2]) - w * np.sqrt(clamp01((q[:, 1] - keel) / 0.11 + 0.05)), np.maximum(keel - q[:, 1], q[:, 1] - 0.045 - 0.05 * t**2.4)) * 0.8
                hull = np.maximum(hull, np.abs(q[:, 0]) - 0.205)
                inner = np.maximum(np.abs(q[:, 2]) - w * 0.72, np.maximum(-0.02 - q[:, 1], np.abs(q[:, 0]) - 0.15))
                d = smax(hull, -inner, 0.006)
                stem = np.minimum(capsule(q, (0.19, 0.02, 0), (0.225, 0.16, 0), 0.014, 0.012), capsule(q, (-0.19, 0.02, 0), (-0.22, 0.12, 0), 0.014, 0.011))
                mast = capsule(q, (0, -0.02, 0), (0.004, 0.25, 0), 0.011, 0.009)
                return np.minimum(np.minimum(smin(d, stem, 0.01), mast), capsule(q, (0, -0.0, -0.06), (0, -0.0, 0.06), 0.009))
            cord = curve([(0.30, 3.0, -rz - 0.05), (0.33, 2.86, -0.68), (0.345, 2.76, -0.70)], 6)
            out += [sculpt(toy, (0.06, 2.38, -0.84), (0.62, 2.86, -0.56), 0.0068, 2200, "wood", hide(rgb(170, 134, 92), 7, 0.6), ao_reach=0.05),
                    sculpt(lambda P: polyline(P, cord, np.full(6, 0.013, F)), (0.24, 2.72, -0.76), (0.40, 3.05, -0.50), 0.008, 260, "wool", b.linen)]
    out.insert(0, sculpt(body, lo, hi, 0.022, 1900, "wool", cloth(b.wool, b.seed, wet=0.4 if b.dead else 0), ao=(lambda P: np.minimum(gear[0](P), 9)) if gear else None, ao_reach=0.12))
    return out


# ------------------------------------------------------------------- torsos
def fur(seed, ring, n, rows, length, r0, drop=0.09):
    """Clumps of fur around a neck line. ring(a, row) -> (root, outward)."""
    g = np.random.default_rng(seed)
    out = []
    for row in range(rows):
        for k in range(n):
            a = TAU * (k + 0.5 * (row % 2) + g.uniform(-0.3, 0.3)) / n
            p, o = ring(a, row / max(rows - 1, 1))
            o = o + g.normal(0, 0.22, 3)
            ln = length * g.uniform(0.75, 1.25)
            out.append(([p, p + o * ln * 0.45 + [0, -ln * 0.05, 0], p + o * ln * 0.75 + [0, -ln * 0.42, 0], p + o * ln * 0.85 + [0, -ln * 0.9, 0]], r0 * g.uniform(0.8, 1.2)))
    return out


def fur_field(P, locks):
    s = Carve(P)
    for p, r in locks:
        lock(s, p, r, 0.012, 6, 0.65, up=(p[1][0] - p[0][0], 0.2, p[1][2] - p[0][2]), tip=0.2)
    return s.d


YS = [3.05, 3.25, 3.55, 3.95, 4.25, 4.45, 4.62]


def chest_field(b: Build, puff=0.0):
    (cx, cz), (wx, wz) = b.chest, b.waist
    rx = np.array([wx, wx * 0.99, wx + 0.35 * (cx - wx), cx * 0.985, cx * 0.99, cx * 0.80, cx * 0.42]) + puff
    rz = np.array([wz, wz * 0.98, wz + 0.4 * (cz - wz), cz, cz * 0.94, cz * 0.74, cz * 0.52]) + puff
    zz = [0, 0, -0.01, -0.01, 0.01, 0.02, 0.01]

    def f(P):
        d = trunk(P, YS, rx, rz, zz, 2.4)
        for s in (-1, 1):
            d = smin(d, capsule(P, (s * 0.12, 4.44, 0.03), (s * (b.sh - 0.08), 4.24, 0.0), 0.17 + puff, b.arm[0] * 0.43 + puff), 0.16)
        return smax(d, np.maximum(P[:, 1] - 4.70, 3.06 - P[:, 1]), 0.03)
    return f


def throat(b: Build):
    return lambda P: capsule(P, (0, 4.30, 0.02), (0, 4.75, -0.01), 0.21, 0.165)


def mantle_field(b: Build, drop, seed):
    """Heavy shoulder cape: one shell over both shoulders, open at the front."""
    base = chest_field(b, 0.045)

    def f(P):
        q = mirror(P)
        d = base(P)
        d = smin(d, ellipsoid(q, (b.sh + 0.01, 4.08, 0.0), (b.arm[0] * 0.70, 0.42, b.arm[0] * 0.74)), 0.20)
        d = smin(d, capsule(P, (0, 4.42, 0.05), (0, 4.60, 0.03), 0.33, 0.29), 0.10)
        y = P[:, 1]
        th = np.arctan2(P[:, 0], -P[:, 2])
        low = sstep(4.45, 3.85, y)
        d = d - low * (0.034 * np.sin(th * 11 + 2.0 * noise(P * [1, 0.4, 1], 1.7, seed)) + 0.020) + 0.55 * drape(P, seed, 0.022) - 0.010 * noise(P, 5, seed)
        hem = 4.02 - drop * sstep(0.2, 1.0, np.abs(P[:, 0])) - drop * 1.1 * sstep(-0.05, 0.35, P[:, 2]) + 0.025 * np.sin(th * 6)
        d = shell(d, 0.055)
        d = smax(d, hem - y, 0.02)
        gap = np.maximum(np.abs(P[:, 0] - 0.05 * (4.4 - y)) - 0.05 - 0.55 * np.maximum(4.42 - y, 0), P[:, 2])
        d = smax(d, -gap, 0.03)
        return smax(d, y - 4.70, 0.02)
    return f


def torso_ylva(b=YLVA):
    body = chest_field(b)
    tunic = lambda P: body(P) + drape(P, 3, 0.016)

    def jerkin(P):
        q = mirror(P)
        y = P[:, 1]
        d = body(P) - 0.040 - 0.004 * noise(P, 6, 4)
        # horizontal strain where the belt pulls and the body bends
        d = d + 0.011 * np.sin(y * 28 + 3 * noise(P, 2.5, 2)) * sstep(3.55, 3.2, y)
        d = d - 0.010 * np.exp(-(((q[:, 0] - 0.33 - 0.10 * np.sin(y * 2.2)) / 0.010) ** 2)) * (y < 4.3)
        d = shell(d, 0.05)
        d = smax(d, np.maximum(y - 4.36 + 0.6 * np.maximum(0.33 - q[:, 0], 0), q[:, 0] - (b.sh - 0.19)), 0.02)
        open_ = np.maximum(np.abs(P[:, 0]) - 0.050 - 0.10 * sstep(3.9, 4.3, y), P[:, 2])
        return smax(d, -open_, 0.016)

    def laces(P):
        s = Carve(P)
        f = lambda X, Y: -0.44
        for i in range(6):
            y = 3.32 + i * 0.135
            z = -(np.interp(y, YS, [b.waist[1], b.waist[1] * 0.98, 0.36, b.chest[1], b.chest[1] * 0.94, 0.3, 0.2]) + 0.058)
            for sx in (-1, 1):
                s.tube([(-0.095 * sx, y, z + 0.004), (0, y + 0.05, z - 0.016), (0.095 * sx, y + 0.105, z + 0.004)], 0.0125)
        return s.d

    def strap(P):
        d = body(P) - 0.075
        n = np.array([0.79, -0.61, 0.0], F)
        h = np.abs((P - np.array([0.0, 3.78, 0], F)) @ n) - 0.055
        d = shell(d, 0.035) - 0.005 * np.exp(-(((np.abs(h + 0.055) - 0.042) / 0.007) ** 2))
        return smax(smax(d, h, 0.010), np.maximum(P[:, 1] - 4.42, 3.16 - P[:, 1]), 0.02)

    mantle = mantle_field(b, 0.26, 6)

    def scarf(P):  # linen wound at the throat
        th = np.arctan2(P[:, 0], -P[:, 2])
        q = P.copy()
        q[:, 1] += 0.05 * np.cos(th)
        d = np.full(len(P), 9.0, F)
        for k, (y, R0) in enumerate(((4.46, 0.262), (4.555, 0.245), (4.63, 0.222))):
            d = np.minimum(d, torus(q, (0, y + 0.02 * k * 0, 0.0), R0, 0.062, 1, 0.95))
        return d + 0.014 * np.sin(th * 13 + q[:, 1] * 30 + 3 * noise(P, 4, 2)) + 0.006 * noise(P, 13, 2)

    path = [(-0.23, 4.62, -0.22), (-0.30, 4.46, -0.38), (-0.335, 4.24, -0.475), (-0.345, 4.00, -0.500), (-0.335, 3.76, -0.500), (-0.32, 3.52, -0.480)]

    def plait(P):
        s = Carve(P)
        braid(s, path, 0.080, 5.0, 0.006, 70, (0, 0, -1), 0.62)
        s.tube(curve([(-0.32, 3.50, -0.480), (-0.318, 3.42, -0.478), (-0.312, 3.31, -0.462), (-0.305, 3.20, -0.445)], 8), [0.040, 0.050, 0.056, 0.055, 0.047, 0.034, 0.020, 0.004], 0.01)
        d = s.d
        i = np.flatnonzero(np.abs(d) < 0.03)
        if len(i):
            p = P[i]
            d[i] += 0.0028 * np.sin(p[:, 0] * 210 + p[:, 1] * 60 * np.sign(np.sin(p[:, 1] * 26)) + 3 * noise(p, 8, 3))
        return d

    def clasp(P):  # round iron brooch: a wave that closes on itself
        q = (P - np.array([0.135, 4.375, -0.455], F)) @ rot(14, -8, 0)
        r, a = np.hypot(q[:, 0], q[:, 1]), np.arctan2(q[:, 1], q[:, 0])
        d = smax(r - 0.128, np.abs(q[:, 2]) - 0.018, 0.012)
        d = smin(d, torus(q, (0, 0, -0.018), 0.112, 0.016, 2), 0.004)
        w = np.abs(r - 0.066 - 0.020 * np.sin(a * 5)) - 0.009
        d = smin(d, np.maximum(w, np.abs(q[:, 2] + 0.022) - 0.012), 0.005)
        d = smin(d, ellipsoid(q, (0, 0, -0.018), (0.028, 0.028, 0.022)), 0.006)
        return np.minimum(d, capsule(q, (-0.20, -0.10, -0.038), (0.20, 0.10, -0.030), 0.013, 0.010))

    tie = lambda P: np.minimum(torus(P, (-0.32, 3.515, -0.48), 0.045, 0.016, 1), torus(P, (-0.32, 3.475, -0.479), 0.046, 0.016, 1))
    lo, hi = (-1.24, 3.0, -0.66), (1.24, 4.78, 0.70)
    hair = wet_hair_col(rgb(96, 70, 47), rgb(170, 136, 94), 3)
    return [
        sculpt(tunic, lo, hi, 0.026, 2300, "wool", cloth(b.wool, 11), ao=lambda P: np.minimum(jerkin(P), mantle(P)), ao_reach=0.16),
        sculpt(lambda P: np.minimum(jerkin(P), strap(P)), lo, hi, 0.0195, 5200, "leather", hide(b.leather, 21), ao=mantle, ao_reach=0.12),
        sculpt(laces, (-0.16, 3.26, -0.56), (0.16, 4.2, -0.32), 0.0085, 1100, "wool", b.linen * 1.05, specks=0),
        sculpt(mantle, lo, hi, 0.0195, 7000, "wool", cloth(b.cloak, 17, 0.6, 0.6), ao=body, ao_reach=0.14),
        sculpt(scarf, (-0.40, 4.32, -0.40), (0.40, 4.76, 0.40), 0.0135, 2300, "wool", cloth(b.linen, 5, 0.6, 0.1), ao=mantle, ao_reach=0.07),
        sculpt(plait, (-0.52, 3.14, -0.64), (-0.10, 4.74, -0.08), 0.0088, 3400, "hair", hair, ao=mantle, ao_reach=0.06, eps=0.005),
        sculpt(lambda P: np.minimum(clasp(P), tie(P)), (-0.42, 3.42, -0.60), (0.36, 4.54, -0.38), 0.0078, 2000, "iron", rust_col(rgb(158, 154, 148), 5, 0.9), ao_reach=0.03, specks=0.02),
    ]


def torso_rower(b=ROWER):
    base = chest_field(b, -0.055)

    def ribcage(P):
        q = mirror(P)
        s = Carve(q)
        s.d = smin(base(P), throat(b)(P), 0.12)
        s.d = smax(s.d, -ellipsoid(q, (0, 3.30, -0.32), (0.34, 0.24, 0.17)), 0.14)  # hollow belly
        for i in range(7):
            y = 4.20 - i * 0.135
            w = (0.30, 0.37, 0.415, 0.43, 0.42, 0.395, 0.355)[i]
            z = (0.235, 0.265, 0.275, 0.275, 0.262, 0.240, 0.205)[i]
            fx = 0.05 + 0.028 * max(i - 3, 0)
            pts = curve([(fx, y - 0.02 - 0.035 * max(i - 4, 0), -z - 0.012), (w * 0.60, y - 0.045, -z * 0.95), (w * 1.04, y + 0.02, -z * 0.38), (w * 1.10, y + 0.12, z * 0.35), (w * 0.62, y + 0.17, z * 0.98), (0.05, y + 0.17, z * 1.08)], 14)
            s.tube(pts, 0.026, 0.038)
        s.tube([(0, 4.30, -0.265), (0, 4.0, -0.288), (0, 3.72, -0.280)], [0.045, 0.040, 0.03], 0.05)
        s.tube(curve([(0.05, 4.38, -0.225), (0.26, 4.43, -0.20), (0.48, 4.42, -0.09), (0.70, 4.40, -0.01)], 8), 0.036, 0.05)
        for i in range(9):
            s.blob((0, 4.52 - i * 0.165, 0.298 - 0.03 * abs(i - 3) * 0.6), (0.035, 0.050, 0.042), 0.05)
        s.tube([(0.16, 4.28, 0.27), (0.42, 4.30, 0.20)], [0.03, 0.035], 0.07)
        s.tube([(0.19, 4.24, 0.275), (0.27, 3.86, 0.265)], [0.03, 0.024], 0.07)
        s.tube([(0.07, 4.72, -0.10), (0.035, 4.40, -0.20)], [0.03, 0.02], 0.05)
        return s.d + 0.005 * noise(P, 8, 5)

    def rag(P):
        d = smin(ribcage(P), base(P) - 0.03, 0.10) - 0.030 + drape(P, 9, 0.026, (5, 1.2, 5))
        y = P[:, 1]
        line = 0.62 * (P[:, 0] + 0.02) - (y - 4.02)  # worn over his left shoulder only
        jag = 0.16 * noise(P * [1, 0.6, 1], 3.2, 7) + 0.07 * noise(P, 10, 3)
        d = shell(d, 0.048)
        d = smax(d, y - 4.50 - 0.03 * noise(P, 6, 2), 0.02)
        d = smax(d, -(np.maximum(-line, 3.36 - y) * 0 + np.where(y > 3.42, -line, 1.0) + jag) * 0.75, 0.014)
        hole = np.minimum(np.linalg.norm((P - np.array([-0.26, 3.72, -0.30], F)) * [1, 0.7, 0.4], axis=1) - 0.12, np.linalg.norm((P - np.array([-0.12, 3.62, 0.30], F)) * [0.8, 1, 0.4], axis=1) - 0.15) + 0.6 * jag
        return smax(d, -hole, 0.012)

    def weed(P):
        s = Carve(P)
        for p in ([(-0.34, 4.64, -0.12), (-0.34, 4.44, -0.31), (-0.22, 4.05, -0.37), (-0.24, 3.65, -0.36), (-0.18, 3.30, -0.37)], [(-0.12, 4.70, 0.16), (-0.08, 4.4, 0.36), (0.05, 3.95, 0.385), (0.02, 3.50, 0.34)], [(0.30, 4.58, 0.12), (0.40, 4.35, 0.25), (0.38, 3.95, 0.31), (0.44, 3.60, 0.26)]):
            k = curve(p, 26)
            k[:, 0] += 0.018 * np.sin(np.arange(26) * 1.2)
            s.tube(k, np.linspace(0.052, 0.018, 26), 0.004, flat=0.26, up=(0, 0, 1))
        return s.d

    shells = lambda P: (lambda s: (barnacles(s, ribcage, [(0.58, 4.52, 0.05), (0.40, 4.52, 0.12), (0.45, 3.75, -0.12), (0.30, 3.95, 0.32)], 0.034, 4, 8), s.d)[1])(Carve(P))
    lo, hi = (-0.98, 3.0, -0.50), (0.98, 4.80, 0.54)
    return [
        sculpt(ribcage, lo, hi, 0.0185, 9000, "skin", dead_skin(b), ao=rag, ao_reach=0.13, eps=0.010),
        sculpt(rag, lo, hi, 0.0185, 4200, "wool", cloth(b.wool, 23, wet=0.7), ao=ribcage, ao_reach=0.10, specks=0.05),
        sculpt(weed, (-0.5, 3.2, -0.46), (0.56, 4.78, 0.50), 0.0125, 1500, "leather", lambda P, N, ao: blend(paint(rgb(44, 58, 34), len(P)), rgb(90, 96, 48), clamp01(0.5 + noise(P, 8, 2))) * (0.4 + 0.6 * ao)[:, None], ao=ribcage, ao_reach=0.05, specks=0),
        sculpt(shells, (0.05, 3.55, -0.40), (0.80, 4.75, 0.50), 0.0105, 1800, "bone", barnacle_col, ao=ribcage, ao_reach=0.05, specks=0.001),
    ]


def torso_shieldman(b=SHIELD):
    body = chest_field(b)
    coat = lambda P: body(P) + drape(P, 3, 0.014)

    def scales(P):
        y, th = P[:, 1], np.arctan2(P[:, 0] / b.chest[0], -P[:, 2] / b.chest[1])
        d = body(P) - 0.030
        i = np.flatnonzero(np.abs(d) < 0.12)
        out = np.maximum(d - 0.08, 0.0) + 0.02
        if len(i):
            p, yy, t = P[i], y[i], th[i]
            H, W = 0.165, TAU / 26
            best = np.full(len(i), -1.0, F)
            r0 = np.floor(yy / H)
            for dr in (0, 1):  # this row and the one lapping over it from above
                row = r0 + dr
                u = t / W + 0.5 * (row % 2)
                c = np.round(u)
                rnd = np.sin(c * 12.9898 + row * 78.233) * 43758.5453
                rnd = rnd - np.floor(rnd)
                fu = (u - c) * W * 0.56
                fy = yy - row * H  # 0 at this row's lower line
                fy = fy + (rnd - 0.5) * 0.016 + (rnd - 0.5) * 0.25 * fu
                half = 0.062
                foot = -0.045 + 0.055 * (np.abs(fu) / half) ** 2.4  # rounded lower edge
                inside = (np.abs(fu) < half) & (fy > foot) & (fy < H * 1.05)
                lost = (rnd > 0.955) | ((np.sin(c * 3.1) * 0.5 + 0.5) * (yy < 3.5) > 0.985)
                h = 0.052 * (1 - clamp01((fy - foot) / (H * 1.25))) + 0.006 + 0.010 * (1 - (fu / half) ** 2)
                rivet = 0.012 * (np.hypot(fu, fy - H * 0.62) < 0.013)
                best = np.where(inside & ~lost, np.maximum(best, h + rivet), best)
            out[i] = np.where(best > 0, d[i] - best, d[i] + 0.03) * 0.7
        q = mirror(P)
        return smax(out, np.maximum(np.maximum(3.12 - y, y - 4.34), np.maximum(q[:, 0] - (b.sh - 0.20), -(d + 0.05))), 0.012)

    def leather(P):
        q = mirror(P)
        cape = mantle_field(b, 0.02, 9)(P)
        st = polyline(q, curve([(0.36, 4.52, -0.15), (0.39, 4.36, -0.38), (0.385, 4.14, -0.51), (0.37, 3.96, -0.52)], 10), np.full(10, 0.066, F), 0.30, (0, 0.25, 1))
        return np.minimum(cape, st)

    studs = lambda P: np.minimum(np.minimum(buckle(P, (0.37, 4.08, -0.545), 0.62, rot(0, 0, 90)), buckle(P, (-0.37, 4.08, -0.545), 0.62, rot(0, 0, 90))), 9)
    shells = lambda P: (lambda s: (barnacles(s, scales, [(-0.42, 3.60, -0.36), (-0.52, 3.72, -0.20), (0.30, 3.30, -0.40)], 0.036, 4, 8), s.d)[1])(Carve(P))
    lo, hi = (-1.32, 3.0, -0.72), (1.32, 4.80, 0.74)
    return [
        sculpt(coat, lo, hi, 0.027, 1700, "wool", cloth(b.wool, 11, wet=0.5), ao=lambda P: np.minimum(scales(P), leather(P)), ao_reach=0.12),
        sculpt(scales, (-0.80, 3.06, -0.60), (0.80, 4.42, 0.60), 0.0128, 14500, "iron", rust_col(rgb(136, 136, 140), 17), ao=leather, ao_reach=0.055, eps=0.006, agg=4),
        sculpt(leather, lo, hi, 0.0195, 4200, "leather", hide(b.leather * 1.05, 25), ao=coat, ao_reach=0.12),
        sculpt(studs, (-0.52, 3.9, -0.64), (0.52, 4.32, -0.48), 0.0078, 1100, "iron", rgb(140, 138, 136), specks=0),
        sculpt(shells, (-0.72, 3.12, -0.60), (0.50, 3.92, 0.02), 0.0110, 1300, "bone", barnacle_col, ao=scales, ao_reach=0.05, specks=0.001),
        sculpt(throat(b), (-0.26, 4.35, -0.26), (0.26, 4.76, 0.28), 0.03, 300, "skin", dead_skin(b)),
    ]


def torso_hallvard(b=HALL):
    body0 = chest_field(b)

    def body(P):
        d = body0(P)
        d = smin(d, ellipsoid(P, (0, 3.42, -0.10), (0.66, 0.44, 0.50)), 0.12)
        return smin(d, ellipsoid(P, (0, 4.12, 0.22), (0.82, 0.52, 0.46)), 0.14)
    tunic = lambda P: body(P) + drape(P, 3, 0.020)

    def coat(P):
        q = mirror(P)
        y = P[:, 1]
        d = body(P) - 0.055 - 0.008 * noise(P, 3.5, 4) + 0.013 * np.sin(y * 24 + 4 * noise(P, 2, 2)) * sstep(3.7, 3.2, y)
        d = d - 0.012 * np.exp(-(((q[:, 0] - 0.46) / 0.012) ** 2)) * (P[:, 2] < 0)
        d = shell(d, 0.062)
        half = 0.13 + 0.16 * sstep(3.6, 3.1, y) + 0.10 * sstep(4.1, 4.4, y) + 0.02 * noise(P * [0.2, 1, 0.2], 6, 5)
        d = smin(d, smax(np.abs(d) - 0.020, np.abs(q[:, 0] - half - 0.045) - 0.035 + 9 * (P[:, 2] > 0), 0.01), 0.01)
        d = smax(d, -np.maximum(q[:, 0] - half, P[:, 2]), 0.016)
        slash = polyline(P, np.array([(0.30, 4.18, -0.62), (0.58, 3.62, -0.52)], F), np.array([0.012, 0.020], F)) * 1.0
        d = smax(d, -slash, 0.012)
        return smax(d, np.maximum(q[:, 0] - (b.sh - 0.20), y - 4.44), 0.02)

    def toggles(P):  # driftwood pegs and cord
        s = Carve(P)
        for y in (3.52, 3.80, 4.08):
            z = -0.62 if y < 3.7 else -0.60
            s.tube([(-0.105, y - 0.008, z), (0.0, y + 0.006, z - 0.008), (0.11, y + 0.018, z)], [0.022, 0.032, 0.020], 0.004)
        return s.d

    def cords(P):
        s = Carve(P)
        for y in (3.52, 3.80, 4.08):
            for sx in (-1, 1):
                s.tube(curve([(sx * 0.03, y, -0.655), (sx * 0.15, y + 0.02, -0.625), (sx * 0.27, y - 0.01, -0.590)], 6), 0.014)
        return s.d

    def ring(a, row):
        o = np.array([np.sin(a), 0.10, -np.cos(a) * 0.9])
        r = 0.34 + 0.34 * row
        p = np.array([np.sin(a) * r * 1.35, 4.68 - 0.13 * row - 0.05 * abs(np.sin(a)) * row, 0.04 - np.cos(a) * r * 0.98])
        return p, o * [1, 1, 1] + [0, 0.10 * (1 - row), 0]
    locks = [l for l in fur(5, ring, 46, 6, 0.19, 0.040) if not (abs(l[0][0][0]) < 0.10 and l[0][0][2] < 0)]
    pelt = lambda P: grooves(P, np.minimum(smin(fur_field(P, locks), smax(shell(body(P) - 0.07, 0.10), 4.36 - P[:, 1] + 0.2 * np.abs(P[:, 0]), 0.05), 0.03), 9), 120, 0.004, band=0.05)
    mantle = mantle_field(b, 0.22, 16)

    def rime(P):
        d = pelt(P)
        m = noise(P, 5, 8) + 0.5 * noise(P, 17, 3) + 1.8 * (P[:, 1] - 4.80)
        return np.where(m > 0.35, np.maximum(d - 0.006 * sstep(0.35, 0.8, m), -(d + 0.016)), 0.05)

    shells = lambda P: (lambda s: (barnacles(s, mantle, [(-0.86, 4.52, -0.16), (-0.95, 4.42, 0.06), (-0.78, 4.40, -0.36)], 0.042, 4, 9), barnacles(s, coat, [(0.56, 3.62, -0.42), (0.44, 3.42, -0.52)], 0.036, 6, 8), s.d)[2])(Carve(P))
    lo, hi = (-1.62, 3.0, -0.86), (1.62, 4.92, 0.94)
    return [
        sculpt(tunic, lo, hi, 0.030, 2100, "wool", cloth(b.wool, 11, wet=0.6), ao=coat, ao_reach=0.16),
        sculpt(coat, lo, hi, 0.022, 5000, "leather", hide(b.leather * 1.05, 31), ao=mantle, ao_reach=0.14, specks=0.05),
        sculpt(mantle, lo, hi, 0.022, 5600, "wool", cloth(b.cloak, 27, 0.6, 0.7, 0.4), ao=pelt, ao_reach=0.14, specks=0.05),
        sculpt(pelt, (-1.10, 4.10, -0.86), (1.10, 5.0, 0.90), 0.0165, 9500, "hair", lambda P, N, ao: blend(paint(rgb(60, 56, 50), len(P)), rgb(132, 126, 112), clamp01(0.45 + 0.4 * noise(P, 16, 2) + 0.3 * noise(P, 5, 4))) * (0.18 + 0.82 * ao)[:, None], ao=mantle, ao_reach=0.10, eps=0.009, specks=0.002),
        sculpt(rime, (-1.10, 4.30, -0.86), (1.10, 5.0, 0.90), 0.0165, 2000, "snow", lambda P, N, ao: paint(rgb(214, 224, 232), len(P)) * (0.55 + 0.45 * ao)[:, None], specks=0.02),
        sculpt(toggles, (-0.2, 3.44, -0.72), (0.2, 4.16, -0.54), 0.0085, 700, "wood", hide(rgb(170, 146, 112), 3), specks=0),
        sculpt(cords, (-0.32, 3.44, -0.70), (0.32, 4.16, -0.54), 0.0085, 900, "wool", b.linen, specks=0),
        sculpt(shells, (-1.2, 3.25, -0.72), (0.8, 4.75, 0.30), 0.0125, 1900, "bone", barnacle_col, ao=mantle, ao_reach=0.06, specks=0.001),
        sculpt(throat(b), (-0.30, 4.35, -0.30), (0.30, 4.80, 0.30), 0.03, 300, "skin", dead_skin(b)),
    ]


# ------------------------------------------------------------------- cloaks
def cloak(b: Build, i, top, widths, lengths, z, torn=False):
    """One of three hinged panels. All three share the same fold function, so the seams line up at rest."""
    y1 = top - sum(lengths[:i])
    y0 = y1 - lengths[i]
    total = sum(lengths)
    zz = z + 0.05 * (i + 1)

    def f(P):
        x, y = P[:, 0], P[:, 1]
        t = (top - y) / total
        half = np.interp(t, [0, lengths[0] / total, 1], [widths[0] * 0.46, widths[1] * 0.50, widths[2] * 0.55])
        u = x / half
        amp = 0.030 + 0.075 * t
        w = amp * np.sin(u * 8.6 + 1.1 * noise(np.stack([x * 0, y * 0.7, y * 0], 1).astype(F), 1.0, b.seed)) + 0.45 * amp * np.sin(u * 17 + 1.7 + 0.8 * np.sin(y * 1.6))
        sheet = z + (0.10 if b.name == "ylva" else 0.10 + 0.16 * sstep(0.0, 0.09, t)) + (0.22 if b.name == "ylva" else 0.16) * sstep(0.0, 0.45, t) - 0.20 * u**2 + np.maximum(w, -0.45 * amp) + 0.012 * noise(P, 4, 4)
        d = (np.abs(P[:, 2] - sheet) - 0.026) * 0.62
        hem = np.abs(x) - half + 0.02 * np.sin(y * 7)
        d = smax(d, hem, 0.02)
        bottom = top - total
        if torn:
            cut = bottom + 0.05 + 0.34 * clamp01(0.35 + 0.8 * noise(np.stack([x, x * 0, x * 0], 1).astype(F), 4.2, 5)) + 0.06 * noise(P, 13, 3)
            d = smax(d, cut - y, 0.012)
            hole = np.linalg.norm((P[:, :2] - np.array([0.38, 2.35], F)) * [1.4, 0.8], axis=1) - 0.13 + 0.06 * noise(P, 9, 6)
            d = smax(d, -hole, 0.012)
        elif i == 2:
            d = smin(d, smax((np.abs(P[:, 2] - sheet) - 0.036) * 0.62, np.abs(y - bottom - 0.05) - 0.03, 0.01), 0.008)
        lap = 0.035
        return np.maximum(d, np.maximum(y - y1 - lap, (y0 if i == 2 else y0 - lap) - y))
    half = max(widths) * 0.60
    base = cloth(b.cloak, 17, 0.6, 0.35, 0.5 if torn else 0.15)

    def col(P, N, ao):
        c = base(P, N, ao)
        t = (top - P[:, 1]) / total
        mud = sstep(0.62, 1.0, t + 0.12 * noise(P, 4, 7))
        c = blend(c, rgb(66, 58, 48) * (0.4 + 0.6 * ao)[:, None], 0.6 * mud)
        return blend(c, rgb(196, 204, 208), 0.30 * sstep(0.80, 1.05, t + 0.15 * noise(P, 9, 5)) * ao)  # rime along the hem
    return [sculpt(f, (-half, y0 - 0.06, z - 0.36), (half, y1 + 0.06, z + 0.62), 0.0195, 3000, "wool", col, ao_reach=0.13, specks=0.05)]


CLOAKS = {"ylva": (YLVA, 4.34, (1.15, 1.36, 1.52), (1.05, 0.98, 0.86), 0.40, False), "hallvard": (HALL, 4.40, (1.55, 1.75, 1.85), (1.15, 1.05, 0.90), 0.56, True)}


def registry():
    reg = {}
    for b, torso in ((YLVA, torso_ylva), (ROWER, torso_rower), (SHIELD, torso_shieldman), (HALL, torso_hallvard)):
        n = b.name
        reg[f"torso_{n}"] = torso
        for part, fn in (("hips", hips), ("upperarm", upper_arm), ("lowerarm", lower_arm), ("hand", fist), ("thigh", thigh), ("shin", shin), ("foot", boot)):
            reg[f"{part}_{n}"] = (lambda fn=fn, b=b: fn(b))
    reg["footbare_rower"] = lambda: bare_foot(ROWER)
    for n, (b, *a) in CLOAKS.items():
        for i in range(3):
            reg[f"cloak{i + 1}_{n}"] = (lambda b=b, a=a, i=i: cloak(b, i, *a))
    return reg
