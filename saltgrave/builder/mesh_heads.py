"""Heads for Saltgrave: Ylva, the drowned rowers, Hallvard. Original faces.

Authored in head units: chin y=-0.5, crown y=+0.5, eyes y=0, face toward -Z,
+X is the figure's right. `HEAD` turns that into studs around the neck joint.
"""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np

from .mesh_core import (Carve, F, Section, blend, box, capsule, clamp01, curve, cylinder, ellipsoid, fbm, gradient, grid_surface, join, noise, paint, polyline, rgb, ridge, rot,
                        sculpt, smax, smin, sstep, torus)

HEAD = 0.90  # studs, chin to crown
LIFT = 0.545  # head centre above the neck joint, in head units


@dataclass
class Face:
    seed: int = 1
    jaw: float = 0.0  # wider, heavier
    gaunt: float = 0.0  # hollow cheeks and temples
    age: float = 0.2  # lines
    nose: float = 1.0
    nose_bend: float = 0.0
    lips: float = 1.0
    brow: float = 1.0
    lid: float = 1.0  # how far the eyes are open
    mouth_open: float = 0.0
    ear: bool = True
    neck: float = 1.0
    sinew: float = 0.6


def mirror(P):
    q = P.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


EYE = np.array([0.121, 0.0, -0.262], F)
ER = 0.060


def flesh(c: Face):
    """Distance function of the bare head and neck."""

    def f(P):
        s = Carve(mirror(P))
        q = s.P
        # skull and face masses
        s.d = ellipsoid(q, (0, 0.15, 0.055), (0.302, 0.345, 0.385))
        s.add(ellipsoid(q, (0, 0.10, -0.12), (0.262, 0.30, 0.235)), 0.10)
        s.add(ellipsoid(q, (0, -0.17, -0.12), (0.196 + 0.035 * c.jaw, 0.29, 0.195)), 0.12)
        s.tube([(0.205 + 0.03 * c.jaw, -0.10, 0.02), (0.182 + 0.045 * c.jaw, -0.245, 0.0), (0.112 + 0.04 * c.jaw, -0.375, -0.13), (0.03, -0.445, -0.265)],
               [0.04, 0.058, 0.055, 0.05], 0.13)
        s.blob((0, -0.435, -0.275), (0.075 + 0.015 * c.jaw, 0.058, 0.062), 0.08)
        s.blob((0, -0.375, -0.325), (0.07, 0.025, 0.03), 0.04, cut=True)
        # neck: column, tendons, voice box
        w = c.neck
        s.add(capsule(q, (0, -0.28, 0.06), (0, -0.95, 0.11), 0.165 * w, 0.20 * w), 0.09)
        s.tube([(0.19, -0.17, 0.09), (0.14, -0.42, 0.01), (0.045, -0.80, -0.065)], np.array([0.032, 0.036, 0.026]) * (0.75 + 0.25 * c.sinew), 0.11)
        if c.sinew > 0.2:
            s.blob((0, -0.60, -0.092), (0.028, 0.045, 0.026 + 0.012 * c.sinew), 0.08)
        # brow, cheekbones, temples
        b = c.brow
        s.tube([(0.02, 0.088, -0.345), (0.10, 0.108, -0.338), (0.185, 0.092, -0.272), (0.235, 0.03, -0.17)], [0.026 * b, 0.034 * b, 0.034 * b, 0.02], 0.06)
        s.tube([(0.115, -0.112, -0.283), (0.185, -0.075, -0.225), (0.255, -0.02, -0.08)], [0.042, 0.044, 0.03], 0.09)
        s.blob((0.272, 0.10, -0.15), (0.034, 0.10, 0.10), 0.11, cut=True)
        if c.gaunt:
            s.blob((0.250, -0.20, -0.165), (0.03 + 0.05 * c.gaunt, 0.10, 0.10), 0.13, cut=True)
        # eye sockets, then ball-shaped lids with an almond opening
        s.blob((0.124, 0.004, -0.350), (0.078, 0.046, 0.056 + 0.012 * c.gaunt), 0.06, cut=True)
        s.blob((0.030, 0.02, -0.375), (0.022, 0.035, 0.035), 0.05, cut=True)
        # nose
        n, bx = c.nose, c.nose_bend
        s.tube([(0, 0.070, -0.335), (0, 0.0, -0.362), (bx * 0.012, -0.075, -0.388), (0, -0.138, -0.412)], [0.022, 0.0235 * n, 0.028 * n, 0.031 * n], 0.055)
        s.blob((0, -0.150, -0.410), (0.036 * n, 0.030, 0.036), 0.03)
        s.blob((0.045 * n, -0.166, -0.366), (0.024 * n, 0.026, 0.038), 0.026)
        s.tube([(0, -0.168, -0.402), (0, -0.192, -0.362)], [0.012, 0.014], 0.03)
        s.blob((0.025 * n, -0.190, -0.374), (0.0135 * n, 0.015, 0.024), 0.014, cut=True)
        # mouth: muzzle, lips, line between, corners, philtrum
        o = c.mouth_open
        l = c.lips
        s.add(ellipsoid(q, (0, -0.285, -0.262), (0.128, 0.105, 0.098)), 0.07)
        s.tube([(0, -0.268, -0.362), (0.022, -0.264, -0.361), (0.058, -0.279, -0.340), (0.094, -0.296 - 0.2 * o, -0.297)],
               [0.0175 * l, 0.019 * l, 0.0145 * l, 0.006], 0.022)
        s.tube([(0, -0.322 - o, -0.352), (0.036, -0.320 - o, -0.344), (0.088, -0.299 - 0.4 * o, -0.298)], [0.0235 * l, 0.0205 * l, 0.006], 0.022)
        s.tube([(0, -0.2965, -0.386), (0.030, -0.2945, -0.378), (0.062, -0.2985, -0.350), (0.092, -0.3015 - 0.2 * o, -0.312)], [0.0075, 0.007, 0.006, 0.003], 0.014, cut=True)
        if o:
            s.blob((0, -0.297 - o * 0.5, -0.36), (0.055, 0.006 + o * 0.42, 0.07), 0.012, cut=True)
        s.tube([(0, -0.215, -0.398), (0, -0.250, -0.380)], [0.0075, 0.009], 0.018, cut=True)
        s.tube([(0.0, -0.360 - o, -0.340), (0.05, -0.354 - o, -0.322)], [0.011, 0.007], 0.04, cut=True)
        # lines that a life leaves: shallow displacement, so they never break up
        g = c.age
        i = s._near((-0.01, -0.42, -0.5), (0.27, 0.33, -0.12), 0.0)
        if len(i):
            p = q[i]
            w = np.zeros(len(i), F)

            def fold(pts, width, depth):
                nonlocal w
                d = polyline(p, np.asarray(pts, F), np.zeros(len(pts), F))
                t = clamp01((p - np.asarray(pts[0], F)) @ (np.subtract(pts[-1], pts[0]) / np.sum(np.subtract(pts[-1], pts[0]) ** 2)).astype(F))
                w += depth * np.exp(-((d / width) ** 2)) * np.sin(np.pi * (0.12 + 0.76 * t))

            fold([(0.060, -0.160, -0.365), (0.092, -0.215, -0.335), (0.118, -0.275, -0.290), (0.122, -0.335, -0.262)], 0.016, 0.0045 + 0.010 * g)
            fold([(0.050, -0.034, -0.330), (0.105, -0.074, -0.318), (0.165, -0.066, -0.275)], 0.013, 0.0015 + 0.006 * g)
            wob = 0.010 * noise(P[i], 9, c.seed + 2)
            y = p[:, 1] + wob - 0.02 * np.cos(p[:, 0] * 11)
            side = sstep(0.21, 0.08, p[:, 0])
            for yy in (0.170, 0.212, 0.252):
                w += 0.0052 * g * side * np.exp(-(((y - yy) / 0.0085) ** 2))
            fold([(0.019, 0.055, -0.37), (0.016, 0.125, -0.362)], 0.008, 0.007 * g)
            for k in range(3):
                fold([(0.192, 0.004 - k * 0.010, -0.262), (0.236, 0.024 - k * 0.026, -0.19)], 0.006, 0.0045 * g)
            s.d[i] += w
        # lids
        i = s._near(EYE - 0.1, EYE + 0.1, 0.0)
        if len(i):
            r = q[i] - EYE
            rad = np.linalg.norm(r, axis=1)
            u, y = r[:, 0] / 0.0605, r[:, 1]
            # the upper lid hangs over the iris; the outer corner sits a hair higher
            up = 0.0225 * c.lid * (1 - np.abs(u + 0.10) ** 2.4) + 0.004 * u
            dn = -0.0185 * (1 - np.abs(u - 0.06) ** 2.4) + 0.004 * u
            lid = rad - (ER + 0.0125 + 0.0035 * np.exp(-(((y - up - 0.006) / 0.007) ** 2)) + 0.002 * np.exp(-(((y - dn + 0.006) / 0.006) ** 2))
                         - 0.0045 * np.exp(-(((y - up - 0.021) / 0.005) ** 2)) * sstep(1.1, 0.7, np.abs(u)))
            d = smin(s.d[i], lid, 0.022)
            hole = np.maximum(y - up, dn - y)
            hole = np.maximum(np.maximum(hole, r[:, 2] + 0.012), rad - ER - 0.06)
            s.d[i] = smax(d, -hole, 0.007)
        # ears
        if c.ear:
            R = rot(0, -22, 8)
            e = s._near((0.24, -0.16, -0.08), (0.42, 0.13, 0.13), 0.0)
            if len(e):
                r = (q[e] - np.array([0.318, -0.018, 0.028], F)) @ R
                rr = r.copy()
                lobe = clamp01(-r[:, 1] / 0.1)
                rr[:, 2] = rr[:, 2] * (1 + 0.45 * lobe) + 0.012 * lobe
                shell = ellipsoid(rr, (0, 0, 0), (0.021, 0.098, 0.058))
                dish = ellipsoid(rr, (0.022, 0.006, -0.004), (0.021, 0.072, 0.039))
                fold = np.abs(np.hypot(rr[:, 1] - 0.0, (rr[:, 2] + 0.004) * 1.55) - 0.052) - 0.0065
                fold = np.maximum(fold, np.abs(rr[:, 0] - 0.008) - 0.009)
                d = smax(shell, -dish, 0.012)
                d = smin(d, np.maximum(fold, -rr[:, 1] - 0.05), 0.010)
                d = smin(d, ellipsoid(rr, (0.006, -0.012, -0.044), (0.011, 0.018, 0.011)), 0.012)
                s.d[e] = smin(s.d[e], d, 0.022)
        # living asymmetry
        s.d += 0.0045 * noise(P, 6.0, c.seed) + 0.0016 * noise(P, 21.0, c.seed + 1)
        return s.d

    return f


def skin_color(c: Face, base, flush, lipc, dark, grime=0.0, mottled=None, stubble=0.0):
    """Vertex paint: warm where blood is near, cold in the hollows, dirt in the creases."""

    def f(P, N, ao):
        q = mirror(P)
        n = len(P)
        col = paint(base, n)

        def spot(p, r, colr, amt):
            nonlocal col
            d = np.linalg.norm((q - np.asarray(p, F)) / np.asarray(r, F), axis=1)
            col = blend(col, colr, amt * (1 - sstep(0.35, 1.0, d)))

        spot((0.15, -0.10, -0.29), (0.12, 0.10, 0.14), flush, 0.36)
        spot((0, -0.155, -0.43), (0.075, 0.065, 0.09), flush, 0.45)
        spot((0.33, -0.02, 0.03), (0.07, 0.12, 0.10), flush, 0.55)
        spot((0, -0.44, -0.29), (0.10, 0.07, 0.09), flush, 0.25)
        spot((0.123, -0.02, -0.33), (0.09, 0.055, 0.09), dark, 0.30)
        spot((0.0, 0.05, -0.36), (0.05, 0.05, 0.06), dark, 0.2)
        # lips
        y0 = -0.2965 - 0.0055 * (q[:, 0] / 0.1) ** 2
        half = np.where(q[:, 1] > y0, 0.026, 0.040 + c.mouth_open) * np.sqrt(clamp01(1 - (q[:, 0] / 0.098) ** 2)) + 0.001
        inlip = (1 - sstep(0.75, 1.15, np.abs(q[:, 1] - y0) / half)) * (q[:, 2] < -0.27)
        col = blend(col, lipc, 0.8 * inlip)
        col = blend(col, lipc * 0.35, 0.8 * (1 - sstep(0.002, 0.007, np.abs(q[:, 1] - y0))) * (q[:, 0] < 0.1) * (q[:, 2] < -0.27))
        # lid rim and lash line
        r = np.linalg.norm(q - EYE, axis=1)
        rim = (1 - sstep(ER + 0.003, ER + 0.0105, r)) * (q[:, 2] < EYE[2])
        col = blend(col, dark * 0.45, 0.85 * rim)
        # shadow of the shaved beard and brow hair
        if stubble:
            m = sstep(-0.16, -0.27, q[:, 1]) * sstep(-0.56, -0.44, q[:, 1]) * sstep(0.10, -0.05, q[:, 2]) * (1 - inlip)
            col = blend(col, rgb(70, 62, 58), stubble * m * (0.75 + 0.25 * noise(P, 60, 5)))
        if mottled is not None:
            m = sstep(0.0, 0.75, fbm(P, 7.0, 4, c.seed + 9))
            col = blend(col, mottled, 0.6 * m)
            vein = sstep(0.90, 0.985, 1 - np.abs(noise(P + 0.05 * noise(P, 9, 3)[:, None], 8.5, c.seed + 4))) * sstep(-0.1, 0.5, noise(P, 3, 8))
            col = blend(col, mottled * np.array([0.6, 0.55, 0.75], F), 0.55 * vein)
        col = blend(col, col * np.array([0.62, 0.50, 0.46], F), (1 - ao) * 0.75)
        if grime:
            m = clamp01((1 - ao) * 1.3 + 0.35 * fbm(P, 5.0, 4, c.seed + 3) - 0.1)
            col = blend(col, rgb(52, 44, 38), grime * m)
        return col * (1 + 0.05 * noise(P, 28.0, c.seed + 6))[:, None] * (0.72 + 0.28 * ao)[:, None]

    return f


def eyes(iris, rim, white, gaze=(0.0, 0.0), clouded=0.0):
    """Two balls with rings where the pupil, iris and white meet. The cornea bulges a little."""
    ang = np.radians([0, 8, 10.5, 16, 21, 25, 27.5, 31.5, 38, 46, 57, 70, 90, 112])
    out = []
    m = 32
    for side in (-1, 1):
        th = np.linspace(0, 2 * np.pi, m, endpoint=False)
        rad = ER * (1 + 0.055 * np.cos(np.clip(ang / np.radians(30), 0, 1) * np.pi / 2) ** 1.2)
        g = np.zeros((m, len(ang), 3), F)
        for j, (a, r) in enumerate(zip(ang, rad)):
            g[:, j] = np.stack([np.cos(th) * np.sin(a) * r, np.sin(th) * np.sin(a) * r, np.full(m, -np.cos(a) * r)], 1)
        g = g @ rot(gaze[1], gaze[0] - side * 1.5, 0).T

        def color(v, n):
            j = np.tile(np.arange(len(ang)), m)
            t = np.repeat(np.arange(m), len(ang))
            pupil = rgb(9, 9, 11)
            table = [pupil, pupil, iris * 0.55, iris * 1.05, iris * 1.2, iris * 0.85, rim, white * 0.92, white, white, white * 0.9, white * 0.7, white * 0.4, white * 0.3]
            c = np.stack([table[k] for k in j])
            f = 1 + 0.28 * np.sin(t * 5.3 + 2 * np.sin(t * 1.7)) * np.isin(j, (3, 4))
            red = np.isin(j, (9, 10, 11)) * 0.18
            c = c * f[:, None]
            c = blend(c, rgb(170, 90, 80), red)
            # shadow the upper lid throws on the ball
            c = c * (0.62 + 0.38 * sstep(0.045, -0.004, v[:, 1]))[:, None]
            return blend(c, rgb(168, 176, 172), clouded * np.isin(j, (0, 1, 2, 3, 4, 5, 6)) * 1.0)

        s = grid_surface(g[::-1], "eye", color, closed_u=True)
        if (s.nrm * s.pos).sum(1).mean() < 0:
            s = grid_surface(g, "eye", color, closed_u=True)
        s.pos = s.pos + EYE * np.array([side, 1, 1], F)
        out.append(s)
    return join(out)


def strand(P, seed, freq=46.0, along=2.2, axis_angle=None):
    """Fine grooves that follow a flow. axis_angle: coordinate across the strands."""
    w = axis_angle + 0.06 * noise(P, along * 1.8, seed)
    a = np.sin(w * freq + 1.8 * noise(P, along, seed + 1))
    b = np.sin(w * freq * 2.7 + 2.2 * noise(P, along * 1.7, seed + 2))
    return 0.6 * a + 0.4 * b


def lock(s: Carve, pts, r0, k=0.006, n=9, flat=0.6, up=None, tip=0.12):
    """One clump of hair: fat at the root third, thin at the tip."""
    p = curve(pts, n)
    t = np.linspace(0, 1, n)
    s.tube(p, r0 * (np.sin(np.pi * (0.18 + 0.82 * t) ** 0.8) * (1 - tip) + tip * (1 - t) + 0.02), k, flat=flat, up=up)


def on_face(f, x, y, z0=-0.55):
    """Depth of the surface when looking at the face from the front."""
    P = np.stack([np.asarray(x, F), np.asarray(y, F), np.full(len(x), z0, F)], 1)
    for _ in range(40):
        P[:, 2] += np.clip(f(P), -0.02, 0.05) * 0.8
    return P


def brows(f, thick=1.0, seed=3, n=44, drop=0.0, rows=3):
    """Short hairs that lie on the brow, as (points, radii)."""
    g = np.random.default_rng(seed)
    t = np.tile(np.linspace(0, 1, n), 2)
    sx = np.repeat([-1.0, 1.0], n)
    x = 0.034 + 0.165 * t
    row = g.integers(0, rows, len(t)) / max(rows - 1, 1) - 0.5
    y = 0.076 + 0.030 * np.sin(t * 2.3 + 0.2) + row * 0.017 * (1 - 0.6 * t) - drop * (1 - t)
    dx = 0.022 + 0.014 * t
    dy = 0.020 * (1 - 1.7 * t) - row * 0.012
    a = on_face(f, sx * x, y)
    m = on_face(f, sx * (x + dx * 0.5), y + dy * 0.6)
    e = on_face(f, sx * (x + dx), y + dy)
    a[:, 2] += 0.001
    m[:, 2] -= 0.0035 * thick
    e[:, 2] -= 0.0005
    return [(np.stack([a[i], m[i], e[i]]), np.array([0.0030, 0.0046, 0.0014], F) * thick) for i in range(len(t))]


def braid(s: Carve, path, r, turns, k=0.004, n=70, up=(0, 0, 1), taper=0.55):
    """Three strands woven around a path."""
    c = curve(path, n)
    t = np.linspace(0, 1, n)
    tan = np.gradient(c, axis=0)
    tan /= np.linalg.norm(tan, axis=1, keepdims=True)
    side = np.cross(tan, np.asarray(up, F))
    side /= np.linalg.norm(side, axis=1, keepdims=True) + 1e-9
    out = np.cross(side, tan)
    rr = r * (1 - (1 - taper) * t)
    for i in range(3):
        ph = 2 * np.pi * (t * turns + i / 3)
        p = c + side * (np.sin(ph) * rr * 0.95)[:, None] + out * (np.sin(2 * ph) * rr * 0.48)[:, None]
        s.tube(p.astype(F), rr * 0.62, k)
    return c


def head_scale(sections, neck=(0, 0, 0)):
    """Head units -> studs, origin at the neck joint."""
    return [x.moved(HEAD, (0, LIFT * HEAD, 0)) for x in sections]


# ------------------------------------------------------------------- Ylva
def shell_of(f, thick):
    return lambda P: f(P) - thick


def ylva():
    """Thirty-odd winters, wind-burnt, one scar through the left brow. Hood up, hair tucked away."""
    c = Face(seed=3, jaw=-0.35, gaunt=0.22, age=0.34, nose=0.90, nose_bend=0.5, lips=1.02, brow=0.72, lid=0.70, neck=0.84, sinew=0.1)
    fl = flesh(c)
    cut = [(-0.150, 0.170, -0.36), (-0.172, 0.06, -0.33), (-0.196, -0.115, -0.275)]
    hairs = brows(fl, 1.25, 5, 60, rows=4)

    def face(P):
        d = fl(P)
        i = np.flatnonzero(np.abs(d) < 0.03)
        if len(i):
            q = polyline(P[i] * [1, 1, 0.15], np.array(cut, F) * [1, 1, 0.15], np.zeros(3, F))
            d[i] += 0.0035 * np.exp(-((q / 0.005) ** 2)) * (P[i, 2] < -0.2)
        return d

    # hair: parted in the middle, swept back under the hood
    g = np.random.default_rng(12)
    locks = []
    for sx in (-1, 1):
        for k in range(15):
            u = k / 14
            x0, y0 = 0.008 + 0.205 * u, 0.292 - 0.045 * u**2 + g.uniform(-0.006, 0.006)
            a = on_face(fl, np.array([sx * x0]), np.array([y0]))[0]
            b = np.array([sx * (0.10 + 0.17 * u + 0.02), 0.37 - 0.13 * u, -0.215 + 0.03 * u]) + g.normal(0, 0.006, 3)
            e = np.array([sx * 0.31, 0.16 - 0.10 * u, -0.10 + 0.05 * u])
            h = np.array([sx * 0.325, -0.02 - 0.12 * u, 0.02])
            locks.append(([a + [0, 0, 0.012], a * 0.5 + b * 0.5 + [0, 0.018, -0.022], b + [0, 0.012, -0.012], e, h], 0.0165 + 0.004 * g.random()))
        for k in range(4):  # strands the wind has pulled free
            y0 = 0.27 - 0.03 * k
            w = g.uniform(-0.02, 0.02, 6)
            locks.append(([(sx * 0.205, y0, -0.245), (sx * (0.262 + w[0] * 0.4), 0.13 + w[1], -0.262), (sx * (0.268 + w[2] * 0.6), -0.05 + w[3], -0.240), (sx * (0.246 + w[4]), -0.20 - 0.05 * k + w[5], -0.235)], 0.0055))

    def hair(P):
        s = Carve(P)
        q = mirror(P)
        cap = smax(ellipsoid(P, (0, 0.15, 0.055), (0.318, 0.360, 0.392)), -(P[:, 2] + 0.12), 0.02)
        s.d = smax(cap, -(q[:, 1] - 0.02), 0.02)
        s.add(smax(ellipsoid(P, (0, 0.17, 0.0), (0.305, 0.315, 0.372)), -(q[:, 1] - 0.325 + 0.45 * q[:, 0] ** 1.5), 0.01), 0.01)
        for p, r in locks:
            lock(s, p, r, 0.005, 10, 0.62, up=(0, 0.3, -1), tip=0.3)
        for p, r in hairs:
            s.tube(p, r, 0.002)
        i = np.flatnonzero(np.abs(s.d) < 0.025)
        if len(i):
            p = P[i]
            lane = np.arctan2(p[:, 1] - 0.05, np.abs(p[:, 0]) + 0.05) * 1.0 - p[:, 2] * 1.4
            s.d[i] += 0.0016 * np.sin(lane * 170 + 3 * noise(p, 8, 6)) * (p[:, 1] > 0.12)
        return s.d

    def hair_col(P, N, ao):
        v = 0.5 + 0.35 * noise(P * [1, 0.5, 1], 38, 2) + 0.3 * noise(P, 9, 3)
        col = blend(paint(rgb(92, 68, 46), len(P)), rgb(156, 124, 84), clamp01(v))
        col = blend(col, rgb(172, 166, 156), 0.6 * sstep(0.55, 0.85, noise(P, 17, 31)))  # first grey
        brow = (P[:, 2] < -0.25) & (P[:, 1] < 0.17) & (np.abs(P[:, 0]) < 0.24) & (P[:, 1] > 0.03)
        col[brow] = rgb(94, 70, 50)
        return col * (0.30 + 0.70 * ao)[:, None]

    skin = skin_color(c, rgb(214, 170, 144), rgb(198, 112, 94), rgb(166, 94, 84), rgb(140, 92, 82), grime=0.28)

    def painted(P, N, ao):
        col = skin(P, N, ao)
        fre = sstep(0.62, 0.85, noise(P, 52, 13)) * (np.abs(P[:, 0]) < 0.24) * sstep(-0.24, -0.12, P[:, 1]) * sstep(0.05, -0.03, P[:, 1]) * (P[:, 2] < -0.18)
        col = blend(col, rgb(146, 92, 66), 0.4 * fre)
        d = polyline(P * [1, 1, 0.15], np.array(cut, F) * [1, 1, 0.15], np.zeros(3, F))
        return blend(col, rgb(232, 188, 172), 0.8 * np.exp(-((d / 0.006) ** 2)) * (P[:, 2] < -0.2))

    # Hood: wool shell with a rolled edge, folds falling from the crown and gathering at the throat.
    R = rot(-8, 0, 0)

    def edge(P):
        """<0 inside the face opening."""
        q = mirror(P)
        y = q[:, 1]
        w = 0.292 - 0.10 * sstep(0.12, 0.44, y) - 0.20 * sstep(-0.28, -0.62, y)
        return np.maximum(q[:, 0] - w, y - 0.435)

    def hood(P):
        q = mirror(P)
        p = P @ R
        o = ellipsoid(p, (0, 0.10, 0.075), (0.405, 0.475, 0.500))
        o = smin(o, ellipsoid(p, (0, 0.33, 0.33), (0.15, 0.19, 0.24)), 0.20)  # peak that slumps back
        o = smin(o, capsule(q, (0, -0.30, 0.04), (0.06, -0.72, 0.06), 0.33, 0.44), 0.16)
        # folds
        th = np.arctan2(P[:, 0], -(P[:, 2] - 0.05))
        low = sstep(-0.05, -0.5, P[:, 1])
        o += 0.016 * low * np.sin(th * 9 + 2.2 * noise(P, 2.6, 4)) + 0.012 * noise(P * [1, 0.45, 1], 7, 5) + 0.007 * np.sin(p[:, 1] * 30 + 7 * np.abs(th) + 2 * noise(P, 4, 7)) * sstep(0.9, 2.2, np.abs(th))
        th0 = 0.026
        e = edge(P)
        front = smax(e, P[:, 2] + 0.02, 0.05)  # <0 in the opening, which only exists at the front
        d = np.maximum(o, -(o + 2 * th0))
        d = smax(d, -front, 0.012)
        roll = np.hypot(front, o + th0) - 0.030 - 0.004 * noise(P, 13, 8)
        roll = np.where(P[:, 2] < 0.0, roll, 1.0)
        d = smin(d, roll, 0.02)
        return smax(d, -(P[:, 1] + 0.66 + 0.03 * noise(P, 5, 3)), 0.02)

    def hood_col(P, N, ao):
        col = blend(paint(rgb(88, 86, 80), len(P)), rgb(118, 112, 100), clamp01(0.4 + 0.5 * fbm(P, 3.4, 4, 6)))
        e = np.exp(-((edge(P) / 0.05) ** 2)) * (P[:, 2] < 0)
        col = blend(col, rgb(136, 126, 108), 0.35 * e)
        col = blend(col, rgb(168, 172, 172), 0.35 * sstep(0.35, 0.95, N[:, 1]) * sstep(-0.2, 0.5, fbm(P, 6, 3, 2)))  # salt dried into the wool
        return col * (0.28 + 0.72 * ao)[:, None]

    parts = [
        sculpt(face, (-0.40, -0.80, -0.48), (0.40, 0.44, 0.10), 0.0060, 8800, "skin", painted, ao=lambda P: np.minimum(hair(P), hood(P)), ao_reach=0.10, eps=0.0035),
        sculpt(hair, (-0.37, -0.36, -0.44), (0.37, 0.52, 0.14), 0.0056, 5600, "hair", hair_col, ao=lambda P: np.minimum(fl(P), hood(P)), ao_reach=0.05, eps=0.003, specks=0.0005),
        sculpt(hood, (-0.62, -0.74, -0.52), (0.62, 0.68, 0.72), 0.0125, 6000, "wool", hood_col, ao=fl, ao_reach=0.12, eps=0.009),
        eyes(rgb(104, 122, 122), rgb(44, 50, 52), rgb(198, 192, 184)),
    ]
    return head_scale(parts)


# ------------------------------------------------------------------- the drowned
DEAD_SKIN, DEAD_FLUSH, DEAD_LIP, DEAD_DARK = rgb(128, 137, 127), rgb(120, 124, 128), rgb(92, 94, 104), rgb(62, 66, 72)


def barnacles(s: Carve, f, spots, r, seed, n=5):
    """Clusters of little open cones sitting on the surface."""
    g = np.random.default_rng(seed)
    for c in spots:
        for _ in range(n):
            p = np.asarray(c, F) + g.normal(0, r * 1.5, 3).astype(F)
            for _ in range(8):
                p = p - gradient(f, p[None], 0.004)[0] * f(p[None])[0] * 0.9
            nn = gradient(f, p[None], 0.01)[0]
            q = r * g.uniform(0.6, 1.15)
            s.tube([p - nn * q * 0.3, p + nn * q * 0.95], [q, q * 0.55], 0.004)
            s.tube([p + nn * q * 0.6, p + nn * q * 1.6], [q * 0.18, q * 0.42], 0.002, cut=True)


def barnacle_col(P, N, ao):
    col = blend(paint(rgb(150, 146, 130), len(P)), rgb(204, 200, 184), clamp01(0.5 + 0.7 * noise(P, 40, 5)))
    return col * (0.25 + 0.75 * ao)[:, None]


def dead_locks(fl, seed, n, length, front=0.29, spread=1.0):
    """Lank wet hair: long clumps from the crown, hugging the skull, then hanging."""
    g = np.random.default_rng(seed)
    out = []
    for k in range(n):
        a = -2.55 + 5.1 * (k + g.uniform(-0.3, 0.3)) / (n - 1)  # 0 = back, +-pi = front
        sx, cz = np.sin(a), np.cos(a)
        ln = length * g.uniform(0.6, 1.15) * (0.55 if abs(a) > 2.1 else 1)
        crown = np.array([0.05 * sx, 0.492, 0.02 + 0.04 * cz])
        p1 = np.array([0.235 * sx, 0.425, 0.05 + 0.29 * cz])
        p2 = np.array([0.325 * sx, 0.21, 0.05 + 0.405 * cz])
        p3 = np.array([0.345 * sx * spread, -0.04, 0.05 + 0.40 * cz])
        p4 = p3 * [1.0, 1, 0.94] + np.array([g.normal(0, 0.03), -ln * 0.5, g.normal(0, 0.02)])
        p5 = p4 * [0.95, 1, 0.9] + np.array([g.normal(0, 0.035), -ln * 0.5, g.normal(0, 0.02)])
        out.append(([crown, p1, p2, p3, p4, p5], g.uniform(0.022, 0.034)))
    return out


def wet_hair_col(a, b, seed):
    def f(P, N, ao):
        v = 0.45 + 0.45 * noise(P * [1, 0.25, 1], 34, seed) + 0.25 * noise(P, 8, seed + 1)
        col = blend(paint(a, len(P)), b, clamp01(v))
        return col * (0.25 + 0.75 * ao)[:, None]
    return f


def grooves(P, d, freq=150, amp=0.0022, seed=6, lo=-9.0, band=0.03):
    """Hair lines that run mostly downward."""
    i = np.flatnonzero(np.abs(d) < band)
    if len(i):
        p = P[i]
        th = np.arctan2(p[:, 0], p[:, 2] - 0.05)
        d[i] += amp * (np.sin(th * freq * 0.3 + 4 * noise(p, 5, seed)) * 0.6 + 0.4 * np.sin(th * freq * 0.71 + 5 * noise(p, 7, seed + 1))) * (p[:, 1] > lo)
    return d


def teeth(o):
    def f(P):
        q = mirror(P)
        arc = np.hypot(q[:, 0], q[:, 2] + 0.245) - 0.088
        d = np.maximum(np.abs(arc) - 0.007, np.abs(np.abs(P[:, 1] + 0.300 + o * 0.5) - 0.010 - o * 0.42) - 0.013)
        ang = np.arctan2(P[:, 0], -(P[:, 2] + 0.245))
        return np.maximum(d + 0.004 * (np.abs(np.sin(ang * 9.5)) < 0.16), P[:, 2] + 0.24)
    return f


def rower():
    """A drowned oarsman. Hollow, patient, slack-jawed; weed in his hair, one cheek gone to barnacles."""
    c = Face(seed=23, jaw=0.15, gaunt=0.85, age=0.95, nose=1.0, nose_bend=-1.2, lips=0.55, brow=1.2, lid=0.62, mouth_open=0.045, neck=0.80, sinew=1.5)
    fl = flesh(c)
    crust = Carve(np.zeros((0, 3), F))
    spots = [(0.24, -0.12, -0.22), (0.27, 0.02, -0.16), (0.24, 0.25, -0.20)]

    def face(P):
        d = fl(P)
        i = np.flatnonzero(np.abs(d) < 0.04)
        if len(i):  # water-worn: pits and slack folds
            p = P[i]
            d[i] += 0.005 * sstep(0.35, 0.9, noise(p, 15, 41)) + 0.0035 * np.sin(p[:, 1] * 70 + 4 * noise(p, 5, 3)) * sstep(-0.12, -0.3, p[:, 1]) * (np.abs(p[:, 0]) > 0.09)
        return d

    locks = dead_locks(fl, 31, 40, 0.52)
    g = np.random.default_rng(8)
    beard = []
    for k in range(26):
        u = -1 + 2 * k / 25
        a = np.array([0.175 * u, -0.335 - 0.085 * (1 - u * u), -0.315 + 0.165 * u * u])
        a = on_face(fl, a[:1], a[1:2])[0]
        beard.append(([a + [0, 0.01, 0.01], a + [0.01 * u, -0.05, -0.012], a + [g.normal(0, 0.015), -0.13 - 0.05 * g.random(), 0.01], a + [g.normal(0, 0.025), -0.20 - 0.10 * g.random() * (1 - abs(u)), 0.03]], 0.0125))
    hairs = brows(fl, 1.2, 9, 34)

    def hair(P):
        s = Carve(P)
        q = mirror(P)
        s.d = smax(ellipsoid(P, (0, 0.155, 0.055), (0.312, 0.352, 0.392)), -(q[:, 1] - 0.275 + 0.6 * np.maximum(P[:, 2] + 0.12, 0) - 0.02 * noise(P, 14, 3)), 0.03)
        for p, r in locks:
            lock(s, p, r, 0.012, 12, 0.5, up=(p[2][0], 0, p[2][2]), tip=0.25)
        for p, r in beard:
            lock(s, p, r, 0.006, 8, 0.7, tip=0.2)
        for p, r in hairs:
            s.tube(p, r, 0.002)
        return grooves(P, s.d)

    def weed(P):
        s = Carve(P)
        for p in ([(-0.20, 0.44, 0.0), (-0.335, 0.20, -0.02), (-0.372, -0.10, 0.03), (-0.35, -0.42, 0.02), (-0.38, -0.66, 0.05)], [(0.05, 0.50, 0.12), (0.12, 0.34, 0.415), (0.17, 0.0, 0.465), (0.15, -0.38, 0.40)]):
            k = curve(p, 26)
            k[:, 0] += 0.012 * np.sin(np.arange(26) * 1.3)
            s.tube(k, np.linspace(0.030, 0.012, 26), 0.004, flat=0.28, up=(k[8][0], 0, k[8][2]))
        return s.d

    def shells(P):
        s = Carve(P)
        barnacles(s, fl, spots, 0.021, 4, 7)
        return s.d

    skin = skin_color(c, DEAD_SKIN, DEAD_FLUSH, DEAD_LIP, DEAD_DARK, grime=0.5, mottled=rgb(104, 122, 118))
    allhair = lambda P: np.minimum(hair(P), weed(P))
    parts = [
        sculpt(face, (-0.40, -0.80, -0.48), (0.40, 0.44, 0.34), 0.0066, 7600, "skin", skin, ao=allhair, ao_reach=0.10, eps=0.0035),
        sculpt(hair, (-0.44, -0.84, -0.46), (0.44, 0.56, 0.52), 0.0075, 8200, "hair", wet_hair_col(rgb(34, 35, 29), rgb(78, 76, 62), 3), ao=fl, ao_reach=0.07, eps=0.004, specks=0.001),
        sculpt(weed, (-0.46, -0.72, -0.12), (0.26, 0.56, 0.54), 0.0085, 900, "leather", lambda P, N, ao: blend(paint(rgb(44, 58, 34), len(P)), rgb(88, 94, 46), clamp01(0.5 + noise(P, 12, 2))) * (0.4 + 0.6 * ao)[:, None], specks=0),
        sculpt(shells, (0.08, -0.30, -0.42), (0.40, 0.40, 0.0), 0.0052, 1500, "bone", barnacle_col, ao=fl, ao_reach=0.03, specks=0.001),
        sculpt(teeth(0.045), (-0.12, -0.40, -0.36), (0.12, -0.24, -0.22), 0.004, 700, "bone", lambda P, N, ao: blend(paint(rgb(150, 138, 108), len(P)), rgb(92, 84, 64), clamp01(0.5 + noise(P, 40, 1))) * (0.35 + 0.65 * ao)[:, None], specks=0),
        eyes(rgb(148, 172, 176), rgb(96, 116, 122), rgb(172, 180, 172), clouded=0.72),
    ]
    return head_scale(parts)


def rust_col(base, seed, edge=0.6):
    def f(P, N, ao):
        r = clamp01(0.5 + 0.9 * fbm(P, 6, 4, seed))
        col = blend(paint(base, len(P)), rgb(112, 72, 48), sstep(0.45, 0.95, r) * 0.75)
        col = blend(col, rgb(62, 50, 44), (1 - ao) * 0.8)
        col = blend(col, rgb(158, 160, 162), edge * sstep(0.93, 1.0, ao) * sstep(0.35, 0.75, noise(P, 18, seed + 3)))
        return col * (0.35 + 0.65 * ao)[:, None]
    return f


def shieldman():
    """The same drowned sort, better kept: banded iron cap, nose guard, ring curtain, square beard."""
    c = Face(seed=37, jaw=0.75, gaunt=0.5, age=0.9, nose=1.15, lips=0.7, brow=1.3, lid=0.58, neck=1.0, sinew=1.0, ear=False)
    fl = flesh(c)
    g = np.random.default_rng(19)
    beard = []
    for row in range(3):
        for k in range(15):
            u = -1 + 2 * (k + 0.5 * (row % 2)) / 14.5
            y = -0.23 - 0.10 * (1 - u * u) - 0.05 * row
            a = np.array([0.205 * u * (1 - 0.12 * row), y, 0])
            a = on_face(fl, a[:1], a[1:2])[0]
            if a[2] > 0.2:
                continue
            ln = 0.24 * g.uniform(0.75, 1.1) * (1 - 0.35 * abs(u))
            beard.append(([a + [0, 0.012, 0.012], a + [0.016 * u, -0.05, -0.028], a + [0.012 * u + g.normal(0, 0.01), -ln * 0.6, -0.022], a + [g.normal(0, 0.014) - 0.02 * u, -ln, 0.005]], 0.0205))
    for sx in (-1, 1):
        for k in range(5):
            y = -0.238 - 0.004 * k
            beard.append(([(sx * 0.012, y + 0.006, -0.395), (sx * 0.07, y - 0.014 - 0.004 * k, -0.375 + 0.004 * k), (sx * 0.125, y - 0.075, -0.322), (sx * 0.145, y - 0.15 - 0.012 * k, -0.296)], 0.0135))
    hairs = brows(fl, 1.4, 9, 40)

    def hair(P):
        s = Carve(P)
        for p, r in beard:
            lock(s, p, r, 0.010, 9, 0.7, tip=0.35)
        for p, r in hairs:
            s.tube(p, r, 0.002)
        return grooves(P, s.d, 190, 0.0020)

    C = np.array([0, 0.150, 0.045], F)

    def bowl(P):
        return smin(ellipsoid(P, C, (0.352, 0.405, 0.432)), ellipsoid(P, (0, 0.36, 0.045), (0.17, 0.24, 0.20)), 0.16)

    def helm(P):
        o = bowl(P) + 0.006 * noise(P, 7, 5)
        cap = smax(np.maximum(o, -(o + 0.024)), -(P[:, 1] - 0.150), 0.004)
        r = P - C
        th = np.arctan2(r[:, 0], -r[:, 2])
        band = smax(np.maximum(o - 0.014, -(o + 0.02)), np.abs(P[:, 1] - 0.178) - 0.036, 0.006)
        ribs = np.minimum(np.abs(P[:, 0]), np.abs(r[:, 2])) - 0.030
        ribs = smax(smax(o - 0.013, ribs, 0.006), -(P[:, 1] - 0.16), 0.005)
        d = np.minimum(np.minimum(cap, band), ribs)
        d = smin(d, ellipsoid(P, (0, 0.602, 0.045), (0.045, 0.032, 0.045)), 0.012)
        # nose guard, flared at the foot
        w = 0.027 + 0.018 * sstep(0.02, -0.13, P[:, 1])
        guard = np.maximum(np.abs(P[:, 0]) - w, np.abs(P[:, 1] - 0.02) - 0.155)
        guard = smax(guard, np.abs(P[:, 2] + 0.425 + 0.13 * (0.15 - P[:, 1]) - 0.35 * P[:, 0] ** 2 / 0.05 * 0.05) - 0.010, 0.008)
        d = smin(d, guard, 0.012)
        # brow plates above the eyes
        q = mirror(P)
        d = smin(d, polyline(q, curve([(0.02, 0.135, -0.418), (0.12, 0.150, -0.385), (0.235, 0.135, -0.285)], 8), np.linspace(0.017, 0.013, 8)), 0.012)
        # rivets
        i = np.flatnonzero(np.abs(P[:, 1] - 0.178) < 0.06)
        if len(i):
            a = (th[i] * 16 / (2 * np.pi) + 0.5) % 1 - 0.5
            dd = np.sqrt((a * 2 * np.pi / 16 * 0.38) ** 2 + (P[i, 1] - 0.178) ** 2 + np.maximum(np.abs(o[i] - 0.014), 0) ** 2) - 0.0125
            d[i] = smin(d[i], dd, 0.003)
        # a dent and a cut that did not kill him
        return smax(d, -capsule(P, (0.16, 0.52, -0.30), (0.30, 0.33, -0.30), 0.010), 0.008)

    def curtain(P):
        """Ring mail hanging from the rim, open at the face."""
        r = P - C
        th = np.arctan2(r[:, 0], -r[:, 2])
        y = P[:, 1]
        rad = 0.375 + 0.10 * sstep(0.10, -0.55, y) + 0.012 * np.sin(th * 11 + 2 * noise(P, 3, 2)) * sstep(0.1, -0.4, y)
        o = np.hypot(r[:, 0] * 1.10, r[:, 2] * 0.94) - rad
        d = np.abs(o) - 0.010
        d = np.maximum(d, np.maximum(y - 0.155, -(y + 0.60 + 0.02 * np.sin(th * 5))))
        d = np.maximum(d, 0.98 - np.abs(th) + 0.25 * sstep(-0.2, -0.6, y))
        return d

    skin = skin_color(c, rgb(132, 137, 127), DEAD_FLUSH, DEAD_LIP, DEAD_DARK, grime=0.6, mottled=rgb(112, 124, 120))
    iron = lambda P: np.minimum(helm(P), curtain(P))
    shells = lambda P: (lambda s: (barnacles(s, bowl, [(0.24, 0.40, -0.18), (0.31, 0.30, -0.10)], 0.020, 14, 6), s.d)[1])(Carve(P))
    parts = [
        sculpt(fl, (-0.40, -0.80, -0.48), (0.40, 0.26, 0.24), 0.0068, 5200, "skin", skin, ao=lambda P: np.minimum(hair(P), iron(P)), ao_reach=0.10, eps=0.0035),
        sculpt(hair, (-0.30, -0.66, -0.50), (0.30, 0.20, 0.10), 0.0064, 5200, "hair", wet_hair_col(rgb(58, 52, 42), rgb(122, 112, 92), 5), ao=lambda P: np.minimum(fl(P), iron(P)), ao_reach=0.06, eps=0.0035, specks=0.001),
        sculpt(helm, (-0.42, -0.18, -0.52), (0.42, 0.66, 0.52), 0.0085, 5200, "iron", rust_col(rgb(116, 116, 120), 7), ao=fl, ao_reach=0.08, eps=0.004),
        sculpt(curtain, (-0.52, -0.66, -0.44), (0.52, 0.18, 0.60), 0.0095, 4200, "mail", rust_col(rgb(120, 118, 120), 12, 0.3), ao=iron, ao_reach=0.05, eps=0.004),
        sculpt(shells, (0.12, 0.18, -0.36), (0.44, 0.55, 0.04), 0.0055, 900, "bone", barnacle_col, ao=helm, ao_reach=0.03, specks=0.001),
        eyes(rgb(148, 172, 176), rgb(96, 116, 122), rgb(172, 180, 172), clouded=0.72),
    ]
    return head_scale(parts)


def hallvard():
    """First at the Oar. Broad, tired, sorry. Rime in the beard, helm torn open over the left eye."""
    c = Face(seed=51, jaw=0.95, gaunt=0.35, age=1.05, nose=1.25, nose_bend=1.0, lips=0.8, brow=1.45, lid=0.60, neck=1.15, sinew=1.0)
    fl = flesh(c)
    g = np.random.default_rng(77)
    beard, ice = [], []
    for row in range(4):
        n = 17 - row * 2
        for k in range(n):
            u = -1 + 2 * k / (n - 1) + g.uniform(-0.04, 0.04)
            y = -0.20 - 0.115 * (1 - u * u) - 0.045 * row
            a = on_face(fl, np.array([0.225 * u * (1 - 0.13 * row)]), np.array([y]))[0]
            if a[2] > 0.2:
                continue
            ln = (0.34 + 0.44 * max(0.0, 1 - abs(u)) ** 0.8) * g.uniform(0.8, 1.1)
            sway = 0.05 * np.sin(k * 1.7 + row)
            tip = a + [0.02 * u + sway * 0.5 - 0.05 * u, -ln, 0.03 - 0.02 * row]
            beard.append(([a + [0, 0.014, 0.014], a + [0.035 * u, -0.05, -0.050], a + [0.045 * u + sway, -ln * 0.45, -0.075], a + [0.03 * u - sway * 0.4, -ln * 0.75, -0.045], tip], 0.0265))
            if ln > 0.42 and row in (1, 3):
                ice.append(tip)
    for sx in (-1, 1):
        for k in range(7):
            y = -0.232 - 0.004 * k
            beard.append(([(sx * 0.010, y + 0.008, -0.402), (sx * 0.075, y - 0.010, -0.390 + 0.003 * k), (sx * (0.150 + 0.006 * k), y - 0.085 - 0.010 * k, -0.335), (sx * (0.185 + 0.004 * k), y - 0.21 - 0.02 * k, -0.300), (sx * (0.165 + 0.01 * k), y - 0.33 - 0.02 * k, -0.30)], 0.018))
    side = []
    for k in range(22):
        a = -2.0 + 4.0 * k / 21
        sx, cz = np.sin(a), np.cos(a)
        ln = g.uniform(0.38, 0.62)
        side.append(([(0.29 * sx, 0.16, 0.05 + 0.36 * cz), (0.345 * sx, -0.02, 0.05 + 0.40 * cz), (0.37 * sx, -0.25, 0.05 + 0.40 * cz), (0.355 * sx + g.normal(0, 0.03), -0.05 - ln, 0.05 + 0.37 * cz)], g.uniform(0.028, 0.040)))
    top = []
    for k in range(13):  # hair through the hole in the helm, over the left brow (-X)
        u = k / 12
        top.append(([(-0.05 - 0.10 * u, 0.47 - 0.05 * u, -0.12 + 0.12 * u), (-0.14 - 0.10 * u, 0.39 - 0.03 * u, -0.265 + 0.16 * u), (-0.22 - 0.07 * u, 0.20 + g.normal(0, 0.02), -0.295 + 0.20 * u), (-0.27 - 0.05 * u, 0.02 - 0.15 * g.random(), -0.265 + 0.22 * u)], 0.022))
    hairs = brows(fl, 2.0, 9, 46, drop=0.004)

    def hair(P):
        s = Carve(P)
        q = P
        s.d = smax(ellipsoid(q, (0, 0.15, 0.055), (0.310, 0.350, 0.392)), -(P[:, 1] - 0.235 + 0.7 * np.maximum(P[:, 2] + 0.10, 0)), 0.03)
        for p, r in beard:
            lock(s, p, r, 0.010, 11, 0.7, tip=0.22)
        for p, r in side + top:
            lock(s, p, r, 0.012, 9, 0.55, up=(p[1][0], 0, p[1][2]), tip=0.25)
        for p, r in hairs:
            s.tube(p, r, 0.002)
        return grooves(P, s.d, 170, 0.0026)

    def rime(P):
        s = Carve(P)
        for t in ice:
            t = np.asarray(t)
            s.tube([t + [0, 0.10, -0.004], t + [0, 0.02, -0.008], t + [0.003, -0.05, 0], t + [0.004, -0.13, 0.004]], [0.012, 0.021, 0.012, 0.0015], 0.012)
        d = s.d
        # frost crust on the upper side of beard and brows
        i = np.flatnonzero(np.abs(P[:, 1] + 0.30) < 0.20)
        if len(i):
            h = hair(P[i])
            crust = h - 0.0045 * sstep(0.35, 0.8, noise(P[i], 11, 8) + 0.5 * noise(P[i], 40, 3))
            d[i] = np.minimum(d[i], np.where(noise(P[i], 11, 8) + 0.5 * noise(P[i], 40, 3) - 1.2 * np.maximum(np.abs(P[i, 0]) - 0.16, 0) * 8 > 0.38, np.maximum(crust, -(h + 0.012)), 1.0))
        return d

    C = np.array([0, 0.150, 0.04], F)

    def bowl(P):
        return ellipsoid(P, C, (0.366, 0.402, 0.450))

    def tear(P):
        """<0 where the helm is gone: a ragged wedge over the left eye up to the crown."""
        r = P - C
        a = np.arctan2(-r[:, 0], -r[:, 2])  # 0 front, +pi/2 his left
        el = np.arctan2(r[:, 1], np.hypot(r[:, 0], r[:, 2]))
        jag = 0.10 * noise(P, 9, 6) + 0.05 * noise(P, 24, 2)
        return np.maximum(np.abs(a - 0.72) - (0.46 - 0.26 * el) + jag, el - 1.02 + jag) * 0.33

    def helm(P):
        dent = 0.022 * np.exp(-(((P - np.array([0.24, 0.40, -0.10], F)) / 0.10) ** 2).sum(1))
        o = bowl(P) + 0.007 * noise(P, 6, 5) + dent
        r = P - C
        th = np.arctan2(r[:, 0], -r[:, 2])
        lip = tear(P)
        curl = 0.020 * np.exp(-((lip / 0.030) ** 2)) * (P[:, 1] > 0.2)  # metal bent outward along the tear
        o = o - curl
        cap = smax(np.maximum(o, -(o + 0.026)), -(P[:, 1] - 0.145), 0.004)
        band = smax(np.maximum(o - 0.017, -(o + 0.02)), np.abs(P[:, 1] - 0.180) - 0.042, 0.007)
        crest = smax(smax(o - 0.022, np.abs(P[:, 0]) - 0.034, 0.008), -(P[:, 1] - 0.16), 0.006)
        # a plain wave cut along the crest and band
        crest = crest + 0.006 * np.exp(-(((P[:, 0] - 0.014 * np.sin(np.arctan2(r[:, 1], -r[:, 2]) * 22)) / 0.006) ** 2))
        band = band + 0.006 * np.exp(-(((P[:, 1] - 0.180 - 0.016 * np.sin(th * 20)) / 0.007) ** 2))
        d = np.minimum(np.minimum(cap, band), crest)
        # eye rings: whole on his right, broken off on his left
        ring = torus((P - np.array([0.128, 0.018, -0.372], F)) @ rot(0, -20, 0), (0, 0, 0), 0.098, 0.017, 2, 0.8)
        d = smin(d, smax(ring, P[:, 1] - 0.19, 0.01), 0.012)
        w = 0.026 + 0.014 * sstep(0.02, -0.12, P[:, 1])
        guard = np.maximum(np.abs(P[:, 0] - 0.004) - w, np.abs(P[:, 1] - 0.025) - 0.150)
        guard = smax(guard, np.abs(P[:, 2] + 0.440 + 0.09 * (0.15 - P[:, 1])) - 0.011, 0.008)
        d = smin(d, guard, 0.012)
        # one cheek plate, on his right
        q = P - np.array([0.315, -0.075, -0.13], F)
        wid = 0.120 - 0.35 * np.maximum(-q[:, 1] - 0.02, 0)
        plate = np.maximum(np.maximum(np.abs(q[:, 2] + 0.12 * q[:, 1]) - wid, np.abs(q[:, 1]) - 0.225), np.abs(q[:, 0] + 1.1 * q[:, 2] ** 2 + 0.16 * np.minimum(q[:, 1], 0) * -1 * 0.6) - 0.011)
        d = smin(d, plate, 0.010)
        i = np.flatnonzero(np.abs(P[:, 1] - 0.180) < 0.07)
        if len(i):
            a = (th[i] * 14 / (2 * np.pi)) % 1 - 0.5
            dd = np.sqrt((a * 2 * np.pi / 14 * 0.40) ** 2 + (P[i, 1] - 0.212) ** 2 + (o[i] - 0.015) ** 2) - 0.0125
            d[i] = smin(d[i], dd, 0.003)
        return smax(d, -lip, 0.004)

    skin = skin_color(c, rgb(124, 134, 130), rgb(126, 122, 126), rgb(100, 96, 104), rgb(66, 70, 78), grime=0.45, mottled=rgb(104, 120, 122))

    def hair_col(P, N, ao):
        v = 0.5 + 0.4 * noise(P * [1, 0.3, 1], 30, 4) + 0.25 * noise(P, 7, 5)
        col = blend(paint(rgb(98, 100, 98), len(P)), rgb(176, 178, 172), clamp01(v))
        col = blend(col, rgb(206, 214, 218), 0.55 * sstep(-0.35, -0.95, P[:, 1]))
        return col * (0.25 + 0.75 * ao)[:, None]

    shells = lambda P: (lambda s: (barnacles(s, bowl, [(0.30, 0.34, -0.16), (0.345, 0.24, -0.02), (0.28, 0.42, 0.06)], 0.021, 14, 7), s.d)[1])(Carve(P))
    parts = [
        sculpt(fl, (-0.40, -0.80, -0.48), (0.40, 0.42, 0.24), 0.0068, 6400, "skin", skin, ao=lambda P: np.minimum(hair(P), helm(P)), ao_reach=0.10, eps=0.0035),
        sculpt(hair, (-0.46, -1.22, -0.58), (0.46, 0.54, 0.54), 0.0082, 12500, "hair", hair_col, ao=lambda P: np.minimum(fl(P), helm(P)), ao_reach=0.08, eps=0.0042, specks=0.001),
        sculpt(rime, (-0.30, -1.34, -0.56), (0.30, -0.08, -0.06), 0.0078, 3200, "snow", lambda P, N, ao: blend(paint(rgb(196, 212, 222), len(P)), rgb(236, 242, 246), clamp01(0.5 + noise(P, 20, 3))) * (0.55 + 0.45 * ao)[:, None], ao=hair, ao_reach=0.05, specks=0.004),
        sculpt(helm, (-0.45, -0.34, -0.54), (0.45, 0.62, 0.54), 0.0080, 7600, "iron", rust_col(rgb(120, 122, 126), 27), ao=fl, ao_reach=0.09, eps=0.004),
        sculpt(shells, (0.14, 0.12, -0.34), (0.45, 0.56, 0.20), 0.0058, 1300, "bone", barnacle_col, ao=helm, ao_reach=0.03, specks=0.001),
        eyes(rgb(150, 178, 184), rgb(96, 118, 126), rgb(178, 186, 180), clouded=0.55),
    ]
    # he carries his head forward, above the fur
    return [s.moved(1, (0, 0.13, -0.13)) for s in head_scale(parts)]
