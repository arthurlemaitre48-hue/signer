"""Weapons and shore props. Every design and ornament here was drawn for Saltgrave.

Weapons use the weapon frame of rigs.py: grip at the origin, haft along Z, blade toward -Z, bit toward -Y.
World props fill the `Bounds` part of the matching model: origin = centre of that box, outward is -Z.
"""
from __future__ import annotations

import numpy as np

from .mesh_body import TAU, cloth, hide, near, ropes, shell
from .mesh_core import (Carve, F, Section, blend, box, capsule, clamp01, curve, cylinder, ellipsoid, fbm, grid_surface, noise, paint, polyline, rgb, ridge, rot, sculpt,
                        smax, smin, sstep, torus)
from .mesh_heads import barnacle_col, barnacles, rust_col


def polygon(u, v, pts):
    """Signed distance to a closed 2D polygon."""
    p = np.asarray(pts, F)
    best, inside = np.full(len(u), 1e9, F), np.zeros(len(u), bool)
    for (ax, ay), (bx, by) in zip(p, np.roll(p, 1, 0)):
        ex, ey, wx, wy = bx - ax, by - ay, u - ax, v - ay
        t = clamp01((wx * ex + wy * ey) / (ex * ex + ey * ey + 1e-12))
        best = np.minimum(best, (wx - ex * t) ** 2 + (wy - ey * t) ** 2)
        inside ^= ((ay > v) != (by > v)) & (u < (bx - ax) * (v - ay) / (by - ay + 1e-12) + ax)
    return np.where(inside, -1, 1) * np.sqrt(best)


def spline(pts, n):
    return curve([(a, b, 0) for a, b in pts], n)[:, :2]


def plait_relief(s, v, half, pitch):
    """Height 0..1 of a flat three-strand plait along s, |v| < half. Strands pass over and under."""
    h = np.zeros(len(s), F)
    for i in range(3):
        ph = TAU * (s / pitch + i / 3)
        slope = np.cos(ph) * half * 0.66 * TAU / pitch
        d = np.abs(v - np.sin(ph) * half * 0.66) / np.sqrt(1 + slope**2) / (half * 0.36)
        h = np.maximum(h, np.sqrt(np.maximum(1 - d**2, 0)) * (0.72 + 0.28 * np.cos(2 * ph)))
    return h


def wood_col(base, seed, groove=None, dirt=0.8, grain=(3, 3, 0.35), pale=0.6):
    def f(P, N, ao):
        g = noise(P + 0.06 * noise(P, 2.5, seed)[:, None], np.array(grain, F) * 6, seed)
        col = blend(paint(base * 0.72, len(P)), base * 1.25, clamp01(0.5 + 0.45 * g + 0.25 * noise(P, 3, seed + 1)))
        col = blend(col, base * 1.35 + 0.08, pale * sstep(0.90, 1.0, ao) * clamp01(0.5 + noise(P, 6, seed + 2)))
        if groove is not None:  # old paint that only survived in the cuts
            col = blend(col, groove, 0.75 * sstep(0.86, 0.62, ao) * clamp01(0.75 + 0.6 * noise(P, 5, seed + 3)))
        col = blend(col, base * 0.28, dirt * (1 - ao))
        return col * (0.42 + 0.58 * ao)[:, None]
    return f


# ------------------------------------------------------------------- weapons
def axe():
    back, tip = 0.72, -2.03
    head = tip + 0.2

    def haft(P):
        z = P[:, 2]
        c = 0.018 * np.sin((z + 0.6) * 1.5)  # a slow curve, cut from a bent limb
        a = 0.075 + 0.030 * sstep(0.45, 0.70, z) - 0.006 * sstep(-0.2, -1.2, z)
        b = 0.098 + 0.045 * sstep(0.42, 0.70, z) - 0.008 * sstep(-0.2, -1.2, z)
        d = (np.hypot(P[:, 0] / a, (P[:, 1] - c) / b) - 1) * 0.072
        d = d + 0.004 * np.cos(np.arctan2(P[:, 1] - c, P[:, 0]) * 8) + 0.0025 * noise(P * [1, 1, 0.12], 40, 3)
        m = (z < -0.38) & (z > -1.46)  # plait cut into both cheeks between ring cuts
        if m.any():
            r = plait_relief(z[m], P[m, 1] - c[m], 0.066, 0.36)
            d[m] += 0.013 * (1 - r) * sstep(0.072, 0.062, np.abs(P[m, 1] - c[m])) * (np.abs(P[m, 0]) > 0.02)
        for zz in (-0.345, -0.375, -1.47, -1.50):
            d += 0.010 * np.exp(-(((z - zz) / 0.008) ** 2))
        return smax(d, np.maximum(z - back + 0.6 * P[:, 1] ** 2, tip - 0.055 - z), 0.03)

    def grip(P):
        t = P[:, 2] / 0.105 + np.arctan2(P[:, 1], P[:, 0]) / TAU
        t = t - np.floor(t)
        d = haft(P) - 0.012 - 0.013 * np.sin(np.pi * t) ** 0.6 - 0.003 * noise(P, 20, 2)
        return smax(shell(d, 0.04), np.abs(P[:, 2] - 0.02) - 0.30, 0.01)

    # bit profile in (z, y): a long beard back toward the hand
    top = spline([(head - 0.115, -0.10), (head - 0.13, -0.24), (head - 0.20, -0.42), (head - 0.36, -0.60)], 16)
    edge = spline([(head - 0.36, -0.60), (head - 0.24, -0.71), (head - 0.03, -0.775), (head + 0.20, -0.785), (head + 0.37, -0.74), (head + 0.50, -0.65)], 26)
    beard = spline([(head + 0.50, -0.65), (head + 0.36, -0.54), (head + 0.22, -0.42), (head + 0.14, -0.27), (head + 0.115, -0.10)], 18)
    outline = np.concatenate([top[:-1], edge[:-1], beard])

    def cut(P):
        q = np.stack([P[:, 2], P[:, 1], P[:, 0] * 0], 1).astype(F)
        return polyline(q, np.column_stack([edge, np.zeros(len(edge))]).astype(F), np.zeros(len(edge), F))

    def mark(P, e):
        """Three-lobed knot in a ring, the smith's mark. <0 inside the cut."""
        cy, cz = P[:, 1] + 0.36, P[:, 2] - head - 0.03
        r, a = np.hypot(cy, cz), np.arctan2(cy, cz)
        return np.minimum(np.abs(r - 0.062 - 0.022 * np.cos(3 * a)) - 0.0085, np.abs(r - 0.108) - 0.006) + 9 * (e < 0.13)

    def iron(P):
        x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
        e = cut(P)
        th = 0.004 + 0.030 * sstep(0.0, 0.085, e) + 0.014 * sstep(0.05, 0.45, e) + 0.030 * sstep(-0.36, -0.14, y)
        for zz, r in ((head - 0.13, 0.020), (head + 0.10, 0.012), (head + 0.27, 0.026)):  # nicks
            th = th - 0.024 * np.exp(-((np.hypot(z - zz, e) / r) ** 2))
        th = th - 0.006 * np.exp(-(((e - 0.105 - 0.010 * np.sin(z * 34)) / 0.009) ** 2))  # weld line of the steel edge
        th = th - 0.010 * (mark(P, e) < 0)
        bit = smax(polygon(z, y, outline), x - th, 0.006)
        eye = smax((np.hypot(P[:, 0] / 0.128, (y + 0.005) / 0.185) - 1) * 0.128, np.abs(z - head) - 0.165 + 0.35 * np.maximum(np.abs(y) - 0.12, 0), 0.014)
        langet = smax(np.maximum(x - 0.112, np.abs(y) - 0.045 - 0.1 * (z - head - 0.15)), np.abs(z - head - 0.21) - 0.085, 0.01)
        d = smin(smin(eye, bit, 0.07), smin(box(P, (0, 0.175, head), (0.066, 0.055, 0.115), 0.022), langet, 0.02), 0.035)
        d = smin(d, ellipsoid(np.stack([x, y, z], 1), (0.112, 0, head + 0.245), (0.018, 0.022, 0.022)), 0.004)
        return d + 0.0022 * noise(P, 26, 4) + 0.003 * noise(P, 8, 5)

    base = rust_col(rgb(112, 112, 116), 9, 0.5)

    def iron_col(P, N, ao):
        e = cut(P)
        col = blend(base(P, N, ao), rgb(206, 208, 210), sstep(0.100, 0.055, e + 0.012 * noise(P, 18, 3)))
        return blend(col, rgb(196, 176, 128), 0.75 * (mark(P, e) < 0.002) * (P[:, 1] < -0.2))  # brass rubbed into the mark

    return [sculpt(haft, (-0.14, -0.18, tip - 0.10), (0.14, 0.18, back + 0.06), 0.0098, 5200, "wood", wood_col(rgb(150, 116, 80), 3, rgb(52, 36, 28)), ao=iron, ao_reach=0.05, eps=0.005),
            sculpt(grip, (-0.16, -0.18, -0.32), (0.16, 0.18, 0.36), 0.0088, 2200, "leather", hide(rgb(76, 56, 44), 4, 0.8), ao=haft, ao_reach=0.04),
            sculpt(iron, (-0.16, -0.82, head - 0.42), (0.16, 0.27, head + 0.56), 0.0072, 6500, "iron", iron_col, ao=haft, ao_reach=0.06, eps=0.004)]


def oar(drowned=False):
    back, tip = 1.75, -4.85
    root = tip + 1.95
    KT, KW = [0, 0.05, 0.16, 0.45, 0.75, 0.92, 1.05, 1.2], [0.12, 0.235, 0.300, 0.325, 0.290, 0.190, 0.11, 0.09]

    def wood(P):
        z, x, y = P[:, 2], P[:, 0], P[:, 1]
        t = (z - tip) / 1.95
        r = 0.098 + 0.020 * sstep(0.9, 1.7, z)
        shaft = smax((np.hypot(x / r, y / r) - 1) * r, np.maximum(z - back, root - 0.7 - z), 0.03)
        w = np.interp(t, KT, KW)
        th = np.interp(t, [0, 0.1, 0.6, 1.0, 1.2], [0.030, 0.042, 0.055, 0.085, 0.09]) * (1 - 0.55 * clamp01(np.abs(y) / w) ** 2)
        blade = smax(np.maximum(np.abs(y) - w, np.abs(x) - th), np.maximum(tip - z, z - root - 0.25), 0.02) * 0.85
        d = smin(smin(shaft, blade, 0.06), capsule(P, (0, 0, tip + 0.25), (0, 0, root), 0.030, 0.092), 0.06)
        m = (t > 0.18) & (t < 0.86)  # a wave cut into each face of the blade
        d[m] += 0.012 * np.exp(-(((np.abs(y[m]) - w[m] * 0.56 - 0.022 * np.sin(z[m] * 17)) / 0.012) ** 2))
        for zz in (-0.60, -0.66, -1.95, -2.01):
            d += 0.016 * np.exp(-(((z - zz) / 0.013) ** 2))
        m = (z < -0.70) & (z > -1.02)  # tally of crossings
        if m.any():
            k = (z[m] + 0.72) / 0.052
            d[m] += 0.018 * np.exp(-(((k - np.round(k) + 2.5 * y[m]) / 0.20) ** 2)) * (x[m] > 0.03) * (np.abs(y[m]) < 0.075)
        d = smax(d, -np.maximum(np.abs(y + 0.10 + 0.012 * np.sin(z * 9)) - 0.006 * sstep(0.62, 0.0, t), t - 0.60), 0.006)
        d = smin(d, ellipsoid(P, (0, 0, back - 0.02), (0.150, 0.150, 0.170)), 0.05)
        return d + 0.004 * noise(P * [1, 1, 0.12], 26, 3) + (0.010 * sstep(0.4, 0.9, noise(P * [1, 1, 0.4], 9, 5)) if drowned else 0)

    def iron(P):
        z, y, x = P[:, 2], P[:, 1], np.abs(P[:, 0])
        t = (z - tip) / 1.95
        f = wood(P)
        bands = np.minimum(np.abs(z - tip - 0.34), np.abs(z - tip - 1.24)) - 0.050
        rim = np.maximum(np.interp(t, KT, KW) - 0.050 - np.abs(y), np.maximum(t - 0.66, 0.12 - t) * 1.9)
        d = np.maximum(smax(f - 0.020, np.minimum(bands, rim), 0.006), -(f + 0.019))
        q = np.stack([x, y, z], 1)
        for zz in (tip + 0.34, tip + 1.24):
            for yy in (-0.21, 0.0, 0.21):
                d = smin(d, ellipsoid(q, (0.074 if yy else 0.102, yy, zz), (0.022, 0.026, 0.026)), 0.005)
        return d + 0.002 * noise(P, 20, 4)

    def winding(z0, turns, r=0.030, R0=0.126):
        t = np.linspace(0, turns * TAU, turns * 14)
        p = np.stack([np.cos(t) * R0, np.sin(t) * R0, z0 + r * 1.75 * (t / TAU - turns / 2)], 1)
        return lambda P: ropes(P, p, r, 22)
    w1, w2 = winding(0.0, 9), winding(1.05, 7)
    collar = lambda P: smax(shell(np.hypot(P[:, 0], P[:, 1]) - 0.128 - 0.004 * noise(P, 12, 2) - 0.006 * np.sin(P[:, 2] * 60), 0.05), np.abs(P[:, 2] + 1.35) - 0.27, 0.012)
    out = [sculpt(wood, (-0.17, -0.36, tip - 0.04), (0.17, 0.36, back + 0.18), 0.0155, 7200, "wood", wood_col(rgb(112, 102, 84) if drowned else rgb(140, 116, 86), 6, rgb(64, 46, 34)), ao=iron, ao_reach=0.07, eps=0.008),
           sculpt(iron, (-0.17, -0.38, tip - 0.02), (0.17, 0.38, tip + 1.40), 0.0105, 3600, "iron", rust_col(rgb(104, 100, 98), 5, 0.2 if drowned else 0.6), ao=wood, ao_reach=0.05, specks=0.02),
           sculpt(lambda P: np.minimum(w1(P), w2(P)), (-0.18, -0.18, -0.32), (0.18, 0.18, 1.32), 0.0092, 6000, "wool", cloth(rgb(116, 106, 84), 4, 0.6, 0.1), ao=wood, ao_reach=0.04),
           sculpt(collar, (-0.17, -0.17, -1.66), (0.17, 0.17, -1.04), 0.0125, 900, "leather", hide(rgb(58, 45, 37), 6), ao_reach=0.04)]
    if drowned:
        def crust(P):
            s = Carve(P)
            barnacles(s, wood, [(0.08, 0.12, tip + 1.62), (-0.07, -0.18, tip + 0.75), (0.06, 0.16, tip + 0.60), (0.09, 0.03, -2.45), (-0.09, 0, -2.75)], 0.034, 3, 9)
            return s.d
        kelp = [curve([(0.02, -0.12, z), (0.06, -0.34, z - 0.04), (0.02, -0.60, z - 0.08), (0.07, -0.90, z - 0.06)], 16) for z in (-2.2, tip + 1.05)]

        def weed(P):
            s = Carve(P)
            for k in kelp:
                s.tube(k, np.linspace(0.055, 0.014, 16) * (1 + 0.25 * np.sin(np.arange(16) * 2.0)), 0.004, flat=0.24, up=(1, 0, 0))
            return s.d
        out += [sculpt(crust, (-0.24, -0.40, tip + 0.3), (0.24, 0.40, -2.2), 0.0098, 2400, "bone", barnacle_col, ao=wood, ao_reach=0.04, specks=0.001),
                sculpt(weed, (-0.08, -1.2, tip + 0.9), (0.16, 0, -2.1), 0.0115, 800, "leather", lambda P, N, ao: blend(paint(rgb(44, 58, 34), len(P)), rgb(92, 98, 48), clamp01(0.5 + noise(P, 9, 2))) * (0.4 + 0.6 * ao)[:, None], specks=0)]
    return out


def shield():
    R0 = 1.22
    dish = lambda P: 0.075 * (1 - (P[:, 1] ** 2 + P[:, 2] ** 2) / R0**2)

    def boards(P):
        r = np.hypot(P[:, 1], P[:, 2])
        u = P[:, 2] / 0.33 + 0.5
        k = np.floor(u)
        gap = sstep(0.150, 0.166, np.abs(u - k - 0.5) * 0.33)
        warp = 0.006 * np.sin(k * 2.7) + 0.003 * np.sin(k * 5 + P[:, 1] * 2)
        d = smax(np.abs(P[:, 0] + dish(P) - warp) - 0.046 + 0.026 * gap, r - R0 + 0.03, 0.012)
        d = smax(d, -capsule(P, (-0.20, 1.24, -0.66), (0.10, 0.62, -0.38), 0.030, 0.014), 0.008)  # an old axe bite
        d = smax(d, -capsule(P, (-0.14, -0.30, 0.55), (-0.10, -0.72, 0.86), 0.022, 0.006), 0.008)
        return d + 0.0035 * noise(P * [1, 0.12, 1], 26, 3)

    wood = wood_col(rgb(112, 92, 70), 8, grain=(3, 0.35, 3))

    def col(P, N, ao):
        """Three waves turning around the boss, mostly weathered off."""
        r, a = np.hypot(P[:, 1], P[:, 2]), np.arctan2(P[:, 2], P[:, 1])
        s = np.sin(3 * a + 5.2 * np.sqrt(r) + 0.15 * noise(P, 3, 2))
        p = blend(paint(rgb(112, 44, 36), len(P)), rgb(176, 162, 134), sstep(-0.08, 0.08, s))
        p = blend(p, rgb(44, 34, 30), 0.8 * np.exp(-((s / 0.14) ** 2)))
        worn = clamp01(0.82 - 1.0 * sstep(0.1, 0.75, fbm(P * [1, 0.4, 1], 4.2, 4, 9)) - 0.6 * (ao < 0.7))
        return blend(wood(P, N, ao), p * (0.5 + 0.5 * ao)[:, None], worn * ((P[:, 0] < -0.02) & (N[:, 0] < -0.3)))

    def rim(P):
        r, a = np.hypot(P[:, 1], P[:, 2]), np.arctan2(P[:, 2], P[:, 1])
        lace = 0.010 * np.maximum(np.sin(a * 46 + P[:, 0] * 22), 0) ** 3
        d = np.hypot(np.maximum(np.abs(r - R0 + 0.01) - 0.03, 0), P[:, 0] + dish(P)) - 0.060 - lace + 0.006 * noise(P, 8, 4)
        return smax(d, -capsule(P, (-0.3, 1.26, -0.70), (0.2, 1.0, -0.56), 0.05), 0.012)

    def boss(P):
        r, a = np.hypot(P[:, 1], P[:, 2]), np.arctan2(P[:, 2], P[:, 1])
        q = P + np.array([0.075, 0, 0], F)
        d = np.maximum(ellipsoid(q, (-0.035, 0, 0), (0.215, 0.262, 0.262)), q[:, 0] + 0.035)
        d = smin(d, ellipsoid(q, (-0.262, 0, 0), (0.035, 0.040, 0.040)), 0.03)
        d = d + 0.006 * np.exp(-(((r - 0.19) / 0.010) ** 2)) + 0.012 * np.exp(-((np.hypot(P[:, 1] - 0.12, P[:, 2] - 0.09) / 0.06) ** 2))
        d = smin(d, smax(np.abs(q[:, 0] + 0.052) - 0.016, r - 0.375 - 0.012 * np.cos(a * 6), 0.01), 0.035)
        for t in np.arange(6) * TAU / 6:
            d = smin(d, ellipsoid(q, (-0.072, 0.315 * np.cos(t), 0.315 * np.sin(t)), (0.028, 0.036, 0.036)), 0.006)
        return d + 0.003 * noise(P, 11, 3)

    brace = lambda P: np.minimum.reduce([box(P, (0.075, 0, 0), (0.045, 0.075, 1.04), 0.025), box(P, (0.05, 0.62, 0), (0.028, 0.05, 0.92), 0.018), box(P, (0.05, -0.62, 0), (0.028, 0.05, 0.92), 0.018)]) + 0.003 * noise(P * [1, 1, 0.15], 20, 3)
    return [sculpt(boards, (-0.18, -1.27, -1.27), (0.10, 1.27, 1.27), 0.0155, 7000, "wood", col, ao=lambda P: np.minimum(rim(P), boss(P)), ao_reach=0.09, eps=0.009),
            sculpt(rim, (-0.16, -1.34, -1.34), (0.12, 1.34, 1.34), 0.0155, 4400, "leather", hide(rgb(84, 64, 48), 3), ao=boards, ao_reach=0.08),
            sculpt(boss, (-0.40, -0.42, -0.42), (0.02, 0.42, 0.42), 0.0118, 3400, "iron", rust_col(rgb(124, 122, 122), 13), ao=boards, ao_reach=0.08),
            sculpt(brace, (0.0, -0.72, -1.1), (0.16, 0.72, 1.1), 0.0165, 700, "wood", wood_col(rgb(98, 78, 58), 4), ao=boards, ao_reach=0.08)]


# ------------------------------------------------------------------- ships
def _stem_line(tall=6.0, high=8.2):
    """Same curve as world_ships.stem, in the frame of its Bounds."""
    u = np.linspace(-0.10, 1, 60)
    return np.stack([u * 0, tall * u - high / 2, 0.65 - 1.25 * np.sin(np.maximum(u, 0) * 2.5) - 0.6 * np.minimum(u, 0)], 1).astype(F)


def _along(P, line):
    """Nearest point on a curve in the YZ plane -> arc length, signed forward offset, total length."""
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    best, arc, off = np.full(len(P), 1e9, F), np.zeros(len(P), F), np.zeros(len(P), F)
    for i in range(len(line) - 1):
        a, e = line[i, 1:], line[i + 1, 1:] - line[i, 1:]
        L = np.linalg.norm(e)
        t = clamp01(((P[:, 1:] - a) @ e) / L**2)
        v = P[:, 1:] - a - t[:, None] * e
        d2 = (v**2).sum(1)
        m = d2 < best
        best[m], arc[m] = d2[m], s[i] + t[m] * L
        side = v[m] @ np.array([e[1], -e[0]], F)  # toward -Z when the curve climbs
        off[m] = np.sqrt(d2[m]) * np.where(side >= 0, -1, 1) * -1
    return arc, off, s[-1]


def _snow_on(f, h=0.10, lo=-9.0, seed=4):
    """What settles on upward faces: the shape lifted a little, minus the shape."""
    def g(P):
        q = P.copy()
        q[:, 1] -= h * (0.55 + 0.9 * clamp01(0.5 + noise(P, 1.6, seed)))
        d = smax(f(q) + 0.01, -(f(P) + 0.012), 0.03)
        return smax(d + 0.02 * noise(P, 7, seed), lo - P[:, 1], 0.02)
    return g


def snow_col(P, N, ao):
    return blend(paint(rgb(196, 208, 224), len(P)), rgb(236, 241, 246), clamp01(0.35 + 0.65 * ao)) * (0.72 + 0.28 * ao)[:, None]


def mirror_x(P):
    q = P.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def prow_heron():
    """The beast of the ship Heron: a long-billed wader with a serpent's neck, its crest swept back like spray."""
    line = _stem_line()
    top = line[-1] + np.array([0, 0.30, 0.0], F)
    R = rot(-7, 0, 0)

    def beast(P):
        m = mirror_x((P - top) @ R)
        s = Carve(m)
        s.d = ellipsoid(m, (0, 0.12, 0.05), (0.330, 0.400, 0.560))
        s.add(capsule(m, (0, -0.42, 0.30), (0, 0.0, 0.10), 0.34, 0.30), 0.18)
        # bill: deep at the root, hooked at the tip, held a little open
        s.tube(curve([(0, 0.18, -0.30), (0, 0.19, -0.90), (0, 0.10, -1.55), (0, -0.12, -2.02), (0, -0.30, -2.12)], 14), np.linspace(0.225, 0.045, 14), 0.10)
        s.tube(curve([(0.09, -0.14, -0.20), (0.06, -0.28, -0.80), (0.03, -0.40, -1.40), (0.0, -0.46, -1.82)], 12), np.linspace(0.150, 0.045, 12), 0.09)
        gape = m * np.array([0.12, 1, 1], F)
        s.cut(polyline(gape, np.array([(0, -0.045, -0.52), (0, -0.115, -1.2), (0, -0.27, -2.0)], F), np.array([0.040, 0.066, 0.075], F)), 0.02)
        s.tube([(0.115, 0.215, -0.72), (0.085, 0.215, -1.02)], [0.022, 0.012], 0.02, cut=True)
        s.tube(curve([(0, 0.46, -0.10), (0, 0.42, -0.60), (0, 0.29, -1.20), (0, 0.08, -1.75)], 10), np.linspace(0.075, 0.030, 10), 0.04)
        for i in range(7):  # teeth: a serpent's, not a bird's
            z, x, y = -0.62 - i * 0.185, 0.150 - 0.012 * i, 0.010 - 0.018 * i
            s.tube([(x, y, z), (x * 0.96, y - 0.115 + 0.006 * i, z + 0.02)], [0.052 - 0.003 * i, 0.012], 0.012)
        # eye: a bulging boss ringed by a spiral that runs into the brow
        s.blob((0.300, 0.215, -0.205), (0.120, 0.165, 0.175), 0.05)
        t = np.linspace(0, 1, 34)
        a, r = 0.4 + t * 8.2, 0.125 + 0.165 * t
        s.tube(np.stack([0.385 - 0.09 * t**2, 0.215 + np.sin(a) * r, -0.205 + np.cos(a) * r * 1.05], 1), np.linspace(0.038, 0.052, 34), 0.012)
        s.blob((0.405, 0.215, -0.210), (0.075, 0.088, 0.088), 0.010)
        s.tube(curve([(0.16, 0.44, -0.62), (0.27, 0.47, -0.36), (0.33, 0.44, 0.0), (0.30, 0.36, 0.42)], 10), [0.035, 0.055, 0.066, 0.070, 0.070, 0.066, 0.058, 0.048, 0.036, 0.02], 0.03)
        for i, (h, L) in enumerate(((0.44, 1.35), (0.24, 1.12), (0.02, 0.86))):  # crest plumes, curling at the ends
            x = 0.12 + 0.085 * i
            c = curve([(x, h, 0.10), (x + 0.05, h + 0.24, 0.52), (x + 0.07, h + 0.30 - 0.05 * i, 0.55 + 0.5 * L), (x + 0.06, h + 0.10, 0.45 + 0.86 * L), (x + 0.05, h - 0.13, 0.42 + 0.74 * L), (x + 0.05, h - 0.06, 0.40 + 0.60 * L)], 26)
            s.tube(c, np.interp(np.linspace(0, 1, 26), [0, 0.2, 0.7, 1], [0.075, 0.105, 0.066, 0.038]), 0.03)
        for i in range(5):  # throat ruff
            s.tube(curve([(0.16, -0.30 - 0.05 * i, -0.16 + 0.13 * i), (0.20, -0.52 - 0.04 * i, -0.24 + 0.13 * i), (0.14, -0.76 - 0.03 * i, -0.18 + 0.13 * i)], 7), [0.06, 0.075, 0.07, 0.058, 0.044, 0.028, 0.01], 0.015)
        i = np.flatnonzero(np.abs(s.d) < 0.08)
        if len(i):  # feather cuts on cheek and plumes
            p = m[i]
            s.d[i] += 0.013 * np.sin((p[:, 1] * 0.9 + p[:, 2] * 0.35) * 34 + 1.2 * np.sin(p[:, 2] * 5)) ** 6 * sstep(0.15, 0.40, p[:, 2])
        return s.d

    def whole(P):
        arc, off, L = _along(P, line)
        t = arc / L
        w = 0.42 - 0.15 * t
        half = w * 1.45
        x = np.abs(P[:, 0])
        d = smax(x - w * 0.86, np.abs(off) - half, 0.10)
        inner = half * 0.70  # framed panel with a deep plait on each cheek
        d = d + 0.110 * sstep(inner * 1.06, inner * 0.98, np.abs(off)) * (1 - plait_relief(arc, off, inner, 1.45)) * (x > w * 0.45)
        d = d + 0.030 * np.exp(-(((np.abs(off) - half * 0.80) / 0.025) ** 2)) * (x > w * 0.4)
        f = arc / 0.34 - np.floor(arc / 0.34)  # breast feathers in front, hackles behind
        d = d - 0.055 * (1 - f) * sstep(half * 0.80, half, off)
        g = arc / 0.52 - np.floor(arc / 0.52)
        fin = smax(x - 0.085 * (1 - 0.5 * g), -(off + half + 0.36 * (1 - g) ** 0.7 * (0.75 + 0.25 * t)), 0.03)
        d = smin(d, np.maximum(fin, off + half - 0.15) * 0.8, 0.03)
        d = smax(d, line[0, 1] + 0.02 - P[:, 1], 0.03)
        i = np.flatnonzero(P[:, 1] > top[1] - 1.5)
        if len(i):
            d[i] = smin(d[i], beast(P[i]), 0.10)
        crack = np.abs(P[:, 0] + 0.10 + 0.05 * noise(P * [0, 1, 1], 1.1, 3)) - 0.012 * sstep(-0.2, 0.7, noise(P * [0, 1, 1], 0.7, 8))
        return smax(d, -crack, 0.012) + 0.010 * noise(P * [1, 0.2, 1], 9, 5)

    base = wood_col(rgb(104, 92, 78), 12, rgb(104, 42, 32), grain=(2.0, 0.22, 2.0))

    def col(P, N, ao):
        c = base(P, N, ao)
        eye = np.linalg.norm((mirror_x((P - top) @ R) - np.array([0.41, 0.215, -0.215], F)) / np.array([0.09, 0.08, 0.08], F), axis=1)
        c = blend(c, rgb(186, 150, 78), 0.9 * (eye < 1))
        c = blend(c, rgb(158, 128, 74), 0.40 * sstep(0.9, 1.0, ao) * clamp01(noise(P, 3.2, 6)))
        return blend(c, rgb(150, 160, 150), 0.22 * sstep(0.2, 0.8, fbm(P, 2, 4, 3)))
    lo, hi = (-0.62, -4.75, -2.95), (0.62, 3.55, 2.05)
    return [sculpt(whole, lo, hi, 0.028, 17500, "wood", col, ao_reach=0.24, eps=0.016),
            sculpt(_snow_on(whole, 0.11), lo, hi, 0.045, 2600, "snow", snow_col, specks=0.12)]


def prow_spiral():
    """A plainer stem that closes in a rolled wave."""
    line = _stem_line()
    tip = line[-1]
    a = np.linspace(-0.45, 6.6, 90)
    r = np.interp(a, [-0.45, 6.6], [1.16, 0.17])
    c = np.stack([a * 0, tip[1] + 0.85 + r * np.sin(a) * 0.95, tip[2] + 0.95 - r * np.cos(a)], 1).astype(F)
    full = np.concatenate([line[:-3], c])

    def f(P):
        arc, off, L = _along(P, full)
        t = arc / L
        w = np.interp(t, [0, 0.5, 0.72, 1.0], [0.40, 0.33, 0.27, 0.17])
        half = w * np.interp(t, [0, 0.5, 0.75, 1], [1.6, 1.3, 0.85, 0.75])
        x = np.abs(P[:, 0])
        d = smax(x - w * 0.86, np.abs(off) - half, 0.07)
        d = d + 0.035 * np.exp(-(((np.abs(off) - half * 0.62) / 0.028) ** 2)) * (x > w * 0.4)
        k = arc / 0.30  # gouge cuts between two running lines
        g = np.hypot((k - np.round(k)) * 0.30 + 0.18 * off, off / 1.9)
        d = d + 0.040 * np.exp(-((g / (0.055 + 0.02 * w)) ** 2)) * (x > w * 0.4)
        d = smin(d, ellipsoid(P, c[-1], (0.24, 0.19, 0.19)), 0.03)
        return smax(d, line[0, 1] + 0.02 - P[:, 1], 0.03) + 0.010 * noise(P * [1, 0.2, 1], 9, 5)
    lo, hi = (-0.52, -4.75, -1.6), (0.52, 4.5, 2.6)
    return [sculpt(f, lo, hi, 0.040, 7200, "wood", wood_col(rgb(108, 95, 80), 15, rgb(82, 44, 34), grain=(2.0, 0.25, 2.0)), ao_reach=0.28, eps=0.022),
            sculpt(_snow_on(f, 0.10), lo, hi, 0.05, 1400, "snow", snow_col, specks=0.12)]


# ------------------------------------------------------------------- stone
def _boulder(P, c, r, seed, cuts=13, soft=0.10):
    """Broken stone: many random planes through a lump."""
    g = np.random.default_rng(seed)
    q = (P - np.asarray(c, F)) / np.asarray(r, F)
    d = np.linalg.norm(q, axis=1) - 1.0
    for _ in range(cuts):
        n = g.normal(0, 1, 3)
        n[1] = n[1] * 0.75 + 0.15
        d = smax(d, q @ (n / np.linalg.norm(n)).astype(F) - g.uniform(0.56, 0.84), soft)
    return d * float(np.min(r))


def rock(seed, main, extra, tone, size=(4.5, 3.0, 4.2)):
    """Fills `size`; the bottom third sits in the ground."""
    w, h, dd = size
    tilt = rot(14 + seed % 9, seed * 40 % 360, 10)

    def f(P):
        d = _boulder(P, *main, seed)
        for i, e in enumerate(extra):
            d = smin(d, _boulder(P, *e, seed + 10 + i, 10), 0.05)
        layer = (P @ tilt)[:, 1] * 3.4 + 0.5 * noise(P, 0.7, seed)
        s = layer - np.floor(layer)
        d = d + 0.055 * sstep(0.0, 0.16, s) * sstep(0.42, 0.18, s) * clamp01(0.4 + noise(P, 0.8, seed + 2))
        crack = np.abs(noise(P, 0.95, seed + 5) + 0.35 * noise(P, 2.4, seed + 6))
        d = d + 0.10 * np.exp(-((crack / 0.045) ** 2)) + 0.050 * fbm(P, 1.8, 4, seed) + 0.020 * ridge(P, 5.5, 2, seed + 3) - 0.01
        return smax(d, np.abs(P[:, 1]) - h / 2, 0.08)

    def col(P, N, ao):
        c = blend(paint(tone * 0.70, len(P)), tone * 1.28, clamp01(0.5 + 0.7 * fbm(P, 1.1, 4, seed)))
        c = blend(c, tone * 1.5 + 0.03, 0.45 * sstep(0.90, 1.0, ao))
        c = blend(c, rgb(140, 136, 92), 0.3 * sstep(0.38, 0.62, fbm(P, 2.3, 4, seed + 7)) * sstep(-0.3, 0.5, N[:, 1]))  # lichen
        c = blend(c, rgb(186, 184, 170), 0.3 * sstep(0.55, 0.72, fbm(P, 3.1, 3, seed + 8)))
        wet = sstep(-h * 0.16, -h * 0.34, P[:, 1] + 0.15 * noise(P, 1.5, 2))
        return blend(c, c * np.array([0.45, 0.48, 0.50], F), 0.8 * wet) * (0.30 + 0.70 * ao)[:, None]
    lo, hi = (-w * 0.58, -h * 0.52, -dd * 0.58), (w * 0.58, h * 0.56, dd * 0.58)
    return [sculpt(f, lo, hi, 0.050, 5200, "stone", col, ao_reach=0.45, eps=0.024),
            sculpt(_snow_on(f, 0.17, -h * 0.08, seed), lo, hi, 0.045, 1700, "snow", snow_col, specks=0.35)]


ROCKS = {
    "rock1": (3, ((-0.25, -0.05, 0.1), (1.75, 1.60, 1.65)), [((1.35, -0.75, -0.75), (0.85, 0.75, 0.80)), ((0.9, -0.95, 1.25), (0.75, 0.55, 0.70))], rgb(112, 114, 118)),
    "rock2": (14, ((0.2, 0.05, 0.15), (1.95, 1.35, 1.40)), [((-1.35, -0.75, -0.85), (0.90, 0.80, 0.85))], rgb(94, 98, 106)),
    "rock3": (27, ((-0.1, 0.0, 0.0), (1.35, 1.75, 1.30)), [((1.05, -0.45, 0.55), (0.95, 1.10, 0.95)), ((-1.25, -0.9, 0.6), (0.8, 0.6, 0.9))], rgb(104, 102, 100)),
    "rock4": (41, ((0.0, -0.45, 0.0), (2.15, 1.05, 1.95)), [((-0.6, 0.35, 0.4), (1.10, 0.85, 1.00))], rgb(84, 88, 96)),
}


def runestone():
    """Raised for the crew. One band runs up, over and down; inside it a small ship with no one in it.
    The letters are the shore's own marks and spell nothing."""
    g = np.random.default_rng(6)
    prof = spline([(-1.62, -3.6), (-1.72, -1.6), (-1.60, 0.6), (-1.28, 2.2), (-0.62, 3.12), (0.10, 3.36), (0.85, 2.95), (1.38, 1.9), (1.62, 0.2), (1.70, -1.8), (1.58, -3.6)], 60)
    band = spline([(-1.18, -2.55), (-1.24, -1.0), (-1.14, 0.7), (-0.78, 2.0), (0.05, 2.62), (0.80, 1.98), (1.12, 0.7), (1.22, -1.0), (1.14, -2.55)], 70)
    arc = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(band, axis=0), axis=1))])

    def pave(P):
        """Along and across the text band."""
        best, s, v = np.full(len(P), 9.0, F), np.zeros(len(P), F), np.zeros(len(P), F)
        for i in range(len(band) - 1):
            e = band[i + 1] - band[i]
            L = np.linalg.norm(e)
            q = P[:, :2] - band[i]
            t = clamp01(q @ e / L**2)
            r = q - t[:, None] * e
            d = np.hypot(r[:, 0], r[:, 1])
            m = d < best
            best[m], s[m], v[m] = d[m], arc[i] + t[m] * L, r[m] @ np.array([-e[1], e[0]], F) / L
        return s, v

    strokes = []
    for i in range(1, int(arc[-1] / 0.27)):
        x = i * 0.27
        if i % 7 == 6:  # word mark: two dots
            strokes += [((x, -0.05), (x, -0.03)), ((x, 0.03), (x, 0.05))]
            continue
        strokes.append(((x, -0.165), (x, 0.165)))
        for _ in range(int(g.integers(1, 3))):
            y = g.choice([-0.10, 0.0, 0.10])
            strokes.append(((x, y), (x + g.choice([-0.10, 0.10]), y + g.choice([-0.07, 0.07]))))
    arcs = [spline([(-0.78, 0.62), (-0.70, 0.05), (-0.40, -0.26), (0.0, -0.33), (0.40, -0.26), (0.70, 0.05), (0.80, 0.66)], 24), spline([(-0.62, -0.02), (-0.3, -0.13), (0, -0.16), (0.3, -0.13), (0.62, -0.02)], 14),
            np.array([(0.0, -0.16), (0.02, 1.25)]), spline([(-0.78, 0.62), (-0.72, 0.78), (-0.58, 0.74), (-0.62, 0.62)], 9), spline([(0.80, 0.66), (0.73, 0.80), (0.60, 0.74), (0.65, 0.63)], 9)]
    for r in range(2):  # the sea under it
        x = np.linspace(-0.85, 0.85, 34)
        arcs.append(np.stack([x, -0.75 - 0.30 * r + 0.07 * np.sin(x * 13 + r * 1.6)], 1))
    arcs += [np.array([(x, -0.10), (x + 0.16, 0.26)]) for x in (-0.45, -0.23, 0.24, 0.46)]  # oars, all shipped
    arcs = [np.column_stack([c, np.zeros(len(c))]).astype(F) for c in arcs]

    def cuts(P):
        """Distance to any carved line on the front face."""
        s, v = pave(P)
        d = np.abs(np.abs(v) - 0.215) - 0.010
        inb = np.flatnonzero(np.abs(v) < 0.2)
        if len(inb):
            q = np.stack([s[inb], v[inb], v[inb] * 0], 1).astype(F)
            k = np.full(len(inb), 9.0, F)
            for a, b in strokes:
                j = np.flatnonzero(np.abs(q[:, 0] - a[0]) < 0.18)
                if len(j):
                    k[j] = np.minimum(k[j], capsule(q[j], (*a, 0), (*b, 0), 0.012))
            d[inb] = np.minimum(d[inb], k)
        i = np.flatnonzero((np.abs(P[:, 0]) < 0.95) & (np.abs(P[:, 1] + 0.1) < 1.75))
        if len(i):
            q = np.stack([P[i, 0], P[i, 1], P[i, 0] * 0], 1).astype(F)
            for c in arcs:
                d[i] = np.minimum(d[i], polyline(q, c, np.full(len(c), 0.014, F)))
        return d

    def raw(P):
        z = P[:, 2] - 0.05 * P[:, 1] / 3.5
        a = polygon(P[:, 0] + 0.05 * noise(P * [0, 1, 1], 1.3, 5), P[:, 1] + 0.04 * noise(P * [1, 0, 1], 1.6, 6), prof)
        th = 0.50 + 0.10 * noise(P * [1, 1, 0], 0.55, 7) - 0.16 * sstep(1.5, 3.4, P[:, 1])
        d = smax(a, np.maximum(z - th, -z - th * 0.86), 0.16)
        crack = np.abs(P[:, 0] * 0.62 + P[:, 1] - 1.55 + 0.22 * noise(P, 1.4, 3)) - 0.012
        d = smax(d, -np.maximum(crack, 0.35 - P[:, 0]), 0.03)
        return d - 0.015 + 0.04 * ridge(P, 1.9, 3, 9) * sstep(-0.45, -0.05, a) + 0.028 * fbm(P, 2.6, 4, 2)

    def f(P):
        d = raw(P)
        i = np.flatnonzero((np.abs(d) < 0.10) & (P[:, 2] < -0.15))
        if len(i):
            d[i] += 0.050 * sstep(0.022, -0.008, cuts(P[i]))
        return smax(d, -(P[:, 1] + 3.5), 0.03)

    def col(P, N, ao):
        c = blend(paint(rgb(72, 76, 82), len(P)), rgb(120, 122, 124), clamp01(0.5 + 0.6 * fbm(P, 0.9, 4, 4)))
        c = blend(c, rgb(150, 152, 150), 0.35 * sstep(0.93, 1.0, ao) * clamp01(0.4 + noise(P, 4, 2)))
        c = blend(c, rgb(150, 142, 84), 0.55 * sstep(0.42, 0.62, fbm(P, 1.9, 4, 17)))
        c = blend(c, rgb(176, 178, 168), 0.5 * sstep(0.52, 0.68, fbm(P, 2.7, 3, 23)))
        i = np.flatnonzero(P[:, 2] < -0.15)
        red = np.zeros(len(P), F)
        red[i] = sstep(0.030, 0.0, cuts(P[i])) * clamp01(0.85 + 0.5 * noise(P[i], 2.2, 8))
        c = blend(c, rgb(118, 42, 30), 0.9 * red)
        return blend(c, c * 0.45, 0.8 * sstep(-2.4, -3.2, P[:, 1] + 0.3 * noise(P, 1.2, 4))) * (0.34 + 0.66 * ao)[:, None]
    lo, hi = (-1.98, -3.56, -0.82), (1.98, 3.66, 0.86)
    return [sculpt(f, lo, hi, 0.030, 16500, "stone", col, ao_reach=0.25, eps=0.016, agg=3),
            sculpt(_snow_on(raw, 0.20, 0.2, 2), lo, hi, 0.04, 900, "snow", snow_col, specks=0.5)]


# ------------------------------------------------------------------- trees
def pine(seed, h=20.0, tiers=17, bend=1.0):
    """Storm spruce: branches are fans of needle blades, with snow lying along their backs."""
    g = np.random.default_rng(seed)
    y0, UP = -h / 2 + 0.5, np.array([0, 1.0, 0])
    top = h * 0.985 + y0
    lean = lambda y: np.array([0.35 * np.sin((y - y0) / h * 2.2), 0, 0.55 * ((y - y0) / h) ** 2]) * bend * h * 0.05
    trunk = np.array([lean(y) + [0, y, 0] for y in np.linspace(y0 - 0.6, top, 22)], F)
    tr = np.interp(np.linspace(0, 1, 22), [0, 0.06, 0.2, 1], [0.052, 0.034, 0.027, 0.003]) * h
    th = np.linspace(0, TAU, 18, endpoint=False)
    ring = np.zeros((18, 22, 3), F)
    for j in range(22):
        r = tr[j] * (1 + 0.28 * np.sin(th * 5 + 1) * max(0, 1 - j / 3)) * (1 + 0.05 * np.sin(th * 7 + j))
        ring[:, j] = trunk[j] + np.stack([np.cos(th) * r, th * 0, np.sin(th) * r], 1)
    bark = grid_surface(ring[::-1], "bark", lambda v, n: blend(paint(rgb(62, 52, 45), len(v)), rgb(112, 98, 84), clamp01(0.5 + 0.7 * noise(v, 1.6, 3))) * np.where(v[:, 1] > y0 + h * 0.2, 0.6, 1)[:, None], closed_u=True)
    if (bark.nrm * (bark.pos - np.tile(trunk, (18, 1)))).sum(1).mean() < 0:
        bark = Section("bark", bark.pos, -bark.nrm, bark.col, bark.tri[:, ::-1])
    pos, nrm, col, tri, sp, sn, sc, st = ([] for _ in range(8))

    def blade(a, b, w, up, c0, c1, bow):
        """Kite of needles, two triangles, folded along the middle."""
        ax = b - a
        side = np.cross(ax, up)
        side /= np.linalg.norm(side) + 1e-9
        m, o = a + ax * 0.42 - up * bow, len(pos)
        soft = up * 0.75 + ax / (np.linalg.norm(ax) + 1e-9) * 0.35
        pos.extend([a, m + side * w, b, m - side * w])
        nrm.extend([soft, soft + side * 0.6, soft, soft - side * 0.6])
        col.extend([c0, (c0 + c1) / 2, c1, (c0 + c1) / 2])
        tri.extend([(o, o + 1, o + 2), (o, o + 2, o + 3)])

    dark, mid, light = rgb(24, 34, 30), rgb(44, 60, 48), rgb(88, 104, 78)
    q = np.linspace(0, 1, 9)
    for t in range(tiers):
        f = t / (tiers - 1)
        y = y0 + h * (0.13 + 0.82 * (1 - (1 - f) ** 1.45))
        reach = h * (0.205 * (1 - f) ** 1.15 + 0.036) * (0.86 + 0.24 * (t % 2))
        n = int(round(9 - 3 * f))
        for i in range(n):
            a = TAU * i / n + t * 2.4 + g.uniform(-0.22, 0.22)
            L = reach * g.uniform(0.78, 1.18)
            d, side = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
            droop = 0.50 * (1 - 0.65 * f) + g.uniform(-0.06, 0.10)
            spine = lean(y) + UP * (y + g.uniform(-0.25, 0.25)) + np.outer(q * L, d) + np.outer(-L * droop * q**1.35 + L * 0.27 * np.maximum(q - 0.55, 0) ** 1.2, UP)
            at = lambda u: np.array([np.interp(u, q, spine[:, k]) for k in range(3)])
            tint = g.uniform(0.82, 1.15)
            m = max(5, int(6 + 5 * (1 - f)))
            for j in range(m):
                u = 0.10 + 0.90 * (j + 0.5) / m
                p = at(u)
                tan = at(min(u + 0.08, 1)) - at(u - 0.08)
                tan /= np.linalg.norm(tan)
                upv = np.cross(side, tan)
                upv = upv if upv[1] > 0 else -upv
                ln = L * (0.40 * np.sin(np.pi * (0.16 + 0.80 * u)) + 0.05)
                for sd in (-1, 1):
                    v = tan * 0.62 + side * sd * g.uniform(0.62, 0.95) - UP * g.uniform(0.22, 0.50)
                    v *= ln * g.uniform(0.8, 1.15) / np.linalg.norm(v)
                    blade(p, p + v, ln * 0.155, upv, dark * tint, (mid if u < 0.6 else light) * tint, ln * 0.05)
                    hang = tan * 0.35 + side * sd * 0.28 - UP  # needles below the twig give it depth
                    blade(p, p + hang / np.linalg.norm(hang) * ln * 0.62, ln * 0.12, upv * 0.4 + side * sd * 0.8, dark * 0.8 * tint, dark * 1.4 * tint, 0)
            if g.random() < 0.80:  # snow load: a soft pillow along the branch back
                a0, a1, nu, nv, o = g.uniform(0.12, 0.30), g.uniform(0.72, 0.98), 7, 6, len(sp)
                for iu in range(nu):
                    p = at(a0 + (a1 - a0) * iu / (nu - 1))
                    swell = np.sin(np.pi * (iu + 0.02) / (nu - 0.96)) ** 0.6
                    wid, hgt = L * 0.165 * swell * g.uniform(0.75, 1.2) + 0.01, L * 0.050 * swell * g.uniform(0.8, 1.3) + 0.004
                    for iv in range(nv):
                        e = -1 + 2 * iv / (nv - 1)
                        sp.append(p + side * e * wid + UP * (hgt * (1 - e * e) * 1.4 - abs(e) * wid * 0.42 + 0.03))
                        sn.append(UP + side * e * 0.9 + d * (iu / (nu - 1) - 0.4) * 0.8)
                        sc.append(rgb(214, 224, 236) if abs(e) > 0.7 else rgb(238, 243, 248))
                for iu in range(nu - 1):
                    for iv in range(nv - 1):
                        k = o + iu * nv + iv
                        st.extend([(k, k + 1, k + nv + 1), (k, k + nv + 1, k + nv)])
    blade(trunk[-3].astype(float), trunk[-1] + UP * h * 0.02, h * 0.008, np.array([0.0, 0, 1]), mid, light, 0)
    unit = lambda n: np.array(n, F) / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9).astype(F)
    p = np.array(pos, F)
    lit = 0.55 + 0.45 * clamp01(np.hypot(p[:, 0], p[:, 2]) / (h * 0.03 + 0.17 * (top - p[:, 1])))
    needles = Section("needle", p, unit(nrm), np.array(col, F) * lit[:, None], np.array(tri, np.int32))
    snow = Section("snow", np.array(sp, F), unit(sn), np.array(sc, F), np.array(st, np.int32))
    a, b, c = (snow.pos[snow.tri[:, k]] for k in range(3))
    flip = np.einsum("ij,ij->i", np.cross(b - a, c - a), snow.nrm[snow.tri[:, 0]]) < 0
    snow.tri[flip] = snow.tri[flip][:, ::-1]
    return [bark, needles, snow]


# ------------------------------------------------------------------- small things
def driftwood():
    """A stripped spruce, roots to -X."""
    body = curve([(-3.3, -0.05, 0.05), (-2.0, 0.12, 0.28), (-0.5, 0.05, 0.05), (1.1, 0.22, -0.40), (2.5, 0.40, -0.25), (3.55, 0.62, 0.15)], 26)
    rad = np.interp(np.linspace(0, 1, 26), [0, 0.12, 0.5, 1], [0.62, 0.45, 0.34, 0.10])
    limbs = [([(-0.6, 0.15, 0.0), (0.0, 0.62, 0.55), (0.55, 0.95, 1.05), (0.75, 1.35, 1.35)], 0.17), ([(1.0, 0.25, -0.4), (1.5, 0.75, -0.95), (2.2, 0.95, -1.35)], 0.13), ([(2.1, 0.35, -0.3), (2.7, 0.10, 0.45), (3.1, 0.12, 0.95)], 0.10),
             ([(-1.7, 0.30, 0.1), (-1.5, 0.95, -0.15), (-1.25, 1.18, -0.25)], 0.14), ([(-3.1, 0, 0), (-3.7, 0.55, 0.45), (-3.9, 1.05, 0.95), (-3.65, 1.45, 1.35)], 0.26), ([(-3.1, 0, 0), (-3.8, 0.35, -0.55), (-3.95, 0.75, -1.15), (-4.15, 0.70, -1.65)], 0.25),
             ([(-3.1, 0, 0), (-3.75, -0.35, 0.65), (-3.95, -0.62, 1.35)], 0.22), ([(-3.1, 0, 0), (-3.95, 0.60, -0.05), (-4.25, 1.15, 0.05), (-4.20, 1.55, -0.20)], 0.22), ([(-3.1, 0, 0), (-3.8, -0.30, -0.55), (-4.1, -0.62, -0.95)], 0.20)]

    def f(P):
        s = Carve(P)
        s.tube(body, rad, 0.05)
        for p, r in limbs:
            s.tube(curve(p, 10), np.linspace(r, r * 0.2, 10), 0.18)
        i = np.flatnonzero(np.abs(s.d) < 0.12)
        if len(i):  # grain that turns around the trunk
            p = P[i]
            a = np.arctan2(p[:, 1] - np.interp(p[:, 0], body[:, 0], body[:, 1]), p[:, 2] - np.interp(p[:, 0], body[:, 0], body[:, 2])) + p[:, 0] * 0.45
            s.d[i] += 0.032 * np.abs(np.sin(a * 6 + 1.4 * noise(p * [0.3, 1, 1], 2.5, 3))) ** 0.5 - 0.02 + 0.020 * noise(p * [0.2, 1, 1], 7, 5)
        return s.d
    lo, hi = (-4.5, -0.9, -1.85), (3.8, 1.75, 1.6)
    return [sculpt(f, lo, hi, 0.042, 6200, "wood", wood_col(rgb(142, 134, 122), 5, dirt=0.9, grain=(0.25, 2, 2)), ao_reach=0.35, eps=0.022),
            sculpt(_snow_on(f, 0.12, 0.0), lo, hi, 0.05, 1500, "snow", snow_col, specks=0.05)]


def fire_ring():
    """Soot-black beach stones, charred logs, an ash bed; ground at y=-0.4. The glowing coals stay as Parts."""
    g = np.random.default_rng(9)
    G = -0.4
    stones = []
    for i in range(11):
        a, s = TAU * i / 11 + g.uniform(-0.06, 0.06), g.uniform(0.88, 1.2)
        stones.append((np.array([np.cos(a) * 2.35, G + 0.22, np.sin(a) * 2.35], F), (0.62 * s, 0.42 * s, 0.50 * s), rot(g.uniform(-14, 14), -np.degrees(a) + 90 + g.uniform(-14, 14), g.uniform(-10, 10)), int(g.integers(1000))))
    logs = []
    for i in range(6):
        a = TAU * i / 6 + g.uniform(-0.16, 0.16)
        logs.append(((np.cos(a) * 1.75, G + 0.22, np.sin(a) * 1.75), (-np.cos(a) * 0.22, G + 1.78 + g.uniform(-0.1, 0.15), -np.sin(a) * 0.22), g.uniform(0.19, 0.25)))

    def ring(P):
        d = np.full(len(P), 9.0, F)
        for c, r, R, sd in stones:
            i = np.flatnonzero(np.linalg.norm(P - c, axis=1) < max(r) * 1.35)
            if len(i):
                d[i] = np.minimum(d[i], _boulder((P[i] - c) @ R, (0, 0, 0), r, sd, 9, 0.22) + 0.022 * fbm(P[i], 3.4, 3, sd % 7))
        return d

    def ring_col(P, N, ao):
        c = blend(paint(rgb(78, 80, 84), len(P)), rgb(128, 126, 122), clamp01(0.5 + 0.6 * fbm(P, 1.6, 3, 3)))
        return blend(c, rgb(24, 22, 22), 0.85 * sstep(2.45, 1.95, np.hypot(P[:, 0], P[:, 2]) + 0.15 * noise(P, 3, 4))) * (0.32 + 0.68 * ao)[:, None]

    def wood(P):
        d = np.full(len(P), 9.0, F)
        for a, b, r in logs:
            d = np.minimum(d, near(P, np.minimum(a, b), np.maximum(a, b), 0.4, lambda q: cylinder(q, a, b, r, 0.04) + 0.03 * noise(q, 3, 4)))
        return d + 0.035 * np.exp(-((noise(P, 5.5, 3) / 0.10) ** 2)) + 0.01 * noise(P, 12, 5)

    def wood_c(P, N, ao):
        up = sstep(G + 0.35, G + 0.95, P[:, 1] + 0.12 * noise(P, 3, 2))
        c = blend(paint(rgb(96, 76, 58), len(P)), rgb(26, 23, 22), up)
        c = blend(c, rgb(186, 176, 166), 0.45 * up * sstep(0.35, 0.8, noise(P, 7, 8))) * (0.35 + 0.65 * ao)[:, None]
        return blend(c, rgb(224, 92, 34), 0.85 * sstep(0.12, 0.02, np.abs(noise(P, 5.5, 3))) * up * sstep(G + 1.75, G + 1.1, P[:, 1]))

    ash = lambda P: smax(P[:, 1] - G - 0.10 - 0.16 * np.exp(-((np.hypot(P[:, 0], P[:, 2]) / 1.1) ** 2)) - 0.05 * fbm(P, 2.2, 4, 2), np.maximum(np.hypot(P[:, 0], P[:, 2]) - 2.15, G - 0.10 - P[:, 1]), 0.05)
    return [sculpt(ring, (-3.2, G - 0.42, -3.2), (3.2, G + 0.86, 3.2), 0.036, 7200, "stone", ring_col, ao=ash, ao_reach=0.3, eps=0.02),
            sculpt(wood, (-2.1, G - 0.05, -2.1), (2.1, G + 2.05, 2.1), 0.028, 5600, "bark", wood_c, ao=ash, ao_reach=0.25, eps=0.014),
            sculpt(ash, (-2.3, G - 0.14, -2.3), (2.3, G + 0.42, 2.3), 0.05, 1600, "stone", lambda P, N, ao: blend(paint(rgb(38, 35, 34), len(P)), rgb(142, 136, 130), clamp01(0.45 + 0.7 * fbm(P, 2.4, 4, 5))) * (0.4 + 0.6 * ao)[:, None], ao=wood, ao_reach=0.3)]


def registry():
    reg = {"axe": axe, "oar": oar, "oar_drowned": lambda: oar(True), "shield": shield, "prow_heron": prow_heron, "prow_spiral": prow_spiral, "runestone": runestone,
           "pine1": lambda: pine(5), "pine2": lambda: pine(18, tiers=15, bend=2.6), "driftwood": driftwood, "fire_ring": fire_ring}
    return {**reg, **{n: (lambda a=a: rock(*a)) for n, a in ROCKS.items()}}
