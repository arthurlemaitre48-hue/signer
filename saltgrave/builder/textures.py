"""Procedural, seamless PBR texture sets for Saltgrave.

Everything lives on a torus: noise is shaped in Fourier space, lookups wrap and
shapes are stamped with wrapped indices. So every map tiles by construction.

Height fields are in pixels at 1024. Normals are OpenGL style (+Y up, as Roblox
expects). Only worn_iron has a metalness map; no map means "not metal".
"""
from __future__ import annotations

import struct
import zlib
from pathlib import Path

import numpy as np

N = 1024
TAU = 2 * np.pi
Y, X = np.mgrid[0:N, 0:N].astype(np.float32)
U, V = X / N, Y / N
_FX = (np.fft.rfftfreq(N) * N).astype(np.float32)[None, :]
_FY = (np.fft.fftfreq(N) * N).astype(np.float32)[:, None]


# ---------------------------------------------------------------- toolkit
class Rng:
    def __init__(self, name):
        self.g = np.random.Generator(np.random.PCG64(zlib.crc32(name.encode())))

    def noise(self, lo=1.0, hi=N / 2, beta=1.8, ax=1.0, ay=1.0):
        """Fractal noise, mean 0, std 1. lo/hi: cycles per tile. ax>1 stretches
        features along x by that much, ay along y."""
        f = np.sqrt((_FX * ax) ** 2 + (_FY * ay) ** 2)
        f[0, 0] = 1
        amp = f ** (-beta / 2 - 0.5) / (1 + (lo / f) ** 6) / (1 + (f / hi) ** 6)
        amp[0, 0] = 0
        w = np.fft.rfft2(self.g.standard_normal((N, N), dtype=np.float32))
        out = np.fft.irfft2(w * amp, s=(N, N)).astype(np.float32)
        return out / (out.std() + 1e-9)

    def cells(self, n, jitter=0.9, m=None):
        """Wrapped Voronoi, n x m cells -> F1, F2 (cell units), cell index, dx, dy, edge distance."""
        m = m or n
        jx = (self.g.random((m, n)) - 0.5) * jitter + 0.5
        jy = (self.g.random((m, n)) - 0.5) * jitter + 0.5

        def at(px, py):
            gx, gy = np.floor(px).astype(int), np.floor(py).astype(int)
            best = np.full(px.shape, 1e9, np.float32)
            second = best.copy()
            idx = np.zeros(px.shape, np.int32)
            bx, by = np.zeros_like(px), np.zeros_like(px)
            ring = [(i, j) for j in range(-2, 3) for i in range(-2, 3) if abs(i) + abs(j) < 4]
            for i, j in ring:
                cx, cy = (gx + i) % n, (gy + j) % m
                dx = px - (gx + i + jx[cy, cx])
                dy = py - (gy + j + jy[cy, cx])
                d = dx * dx + dy * dy
                near = d < best
                second = np.where(near, best, np.minimum(second, d))
                idx = np.where(near, cy * n + cx, idx)
                bx, by = np.where(near, dx, bx), np.where(near, dy, by)
                best = np.where(near, d, best)
            edge = np.full(px.shape, 1e9, np.float32)
            for i, j in ring:
                cx, cy = (gx + i) % n, (gy + j) % m
                dx = px - (gx + i + jx[cy, cx])
                dy = py - (gy + j + jy[cy, cx])
                ex, ey = bx - dx, by - dy
                ln = np.sqrt(ex * ex + ey * ey)
                e = np.where(ln > 1e-4, (dx * dx + dy * dy - best) / (2 * np.maximum(ln, 1e-4)), 1e9)
                edge = np.minimum(edge, e)
            return np.sqrt(best), np.sqrt(second), idx, bx, by, edge.astype(np.float32)

        return at


def sample(a, x, y):
    """Wrapped bilinear lookup, pixel coordinates."""
    x0, y0 = np.floor(x), np.floor(y)
    fx, fy = (x - x0).astype(np.float32), (y - y0).astype(np.float32)
    x0, y0 = x0.astype(int) % N, y0.astype(int) % N
    x1, y1 = (x0 + 1) % N, (y0 + 1) % N
    return (a[y0, x0] * (1 - fx) + a[y0, x1] * fx) * (1 - fy) + (a[y1, x0] * (1 - fx) + a[y1, x1] * fx) * fy


def warp(a, dx, dy):
    return sample(a, X + dx, Y + dy)


def blur(a, sigma):
    g = np.exp(-2 * (np.pi * sigma / N) ** 2 * (_FX ** 2 + _FY ** 2))
    return np.fft.irfft2(np.fft.rfft2(a) * g, s=(N, N)).astype(np.float32)


def step(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    if np.ndim(t) == 2 and (np.ndim(a) in (1, 3)):
        t = t[..., None]
    return a + (b - a) * t


def rgb(*c):
    """0-255 sRGB; all colour work is done in sRGB space."""
    return np.array(c, np.float32) / 255


def cavity(h, sigma):
    """<0 in hollows, >0 on ridges, about unit range."""
    d = h - blur(h, sigma)
    return np.clip(d / (2.2 * d.std() + 1e-6), -1, 1)


def normal(h, strength=1.0):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength  # row grows downwards
    n = np.stack([-gx, gy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def shade(c, k):
    return c * np.asarray(k)[..., None]


# ------------------------------------------------------------------- wood
def _oak(r: Rng, rings, wander, knots=()):
    """Grain along x -> (height, darkness 0..1, pores 0..1)."""
    w = r.noise(1, 10, 2.6, ax=5) * wander + r.noise(3, 60, 2.2, ax=9) * wander * 0.12
    coord = V * rings + w
    for kx, ky, size, push in knots:
        dx = ((U - kx + 0.5) % 1 - 0.5) / (size * 2.6)
        dy = ((V - ky + 0.5) % 1 - 0.5) / size
        coord = coord + push * np.sign(dy) * np.exp(-(dx * dx + dy * dy)) * np.minimum(np.abs(dy) * 3, 1)
    phase = coord % 1
    late = step(phase, 0.35, 0.93) * (1 - step(phase, 0.93, 1.0))
    fibre = r.noise(20, 512, 0.9, ax=26)
    streak = r.noise(4, 90, 1.4, ax=22)
    pores = step(r.noise(70, 420, 0.6, ax=11), 1.25, 2.3) * (1 - 0.75 * late)
    dark = np.clip(0.42 * late + 0.13 * streak + 0.09 * fibre + 0.28, 0, 1)
    h = 1.1 * late + 0.38 * fibre + 0.3 * streak - 1.5 * pores
    return h, dark, pores


def _checks(r: Rng, amount):
    """Long drying cracks along x, 0..1."""
    line = np.abs(warp(r.noise(3, 40, 1.8, ax=14), 0, r.noise(4, 60, 2, ax=3) * 3))
    where = step(r.noise(1, 7, 2, ax=3), 2.1 - amount, 2.7 - amount)
    return (1 - step(line, 0.0, 0.055)) * where


def _knotwork(top, height, cols, rows):
    """Interlaced band as a ribbon distance field. A plait on a lattice where some
    crossings are cut open, which is how real knotwork panels were laid out.
    -> (distance to ribbon centre line in cells, crossing shadow, cell size)."""
    cx, cy = N / cols, height / rows
    dist = np.full((N, N), 9.0, np.float32)
    under = np.zeros((N, N), np.float32)
    t = np.linspace(0, 1, 40)[:, None]

    def arc(a, b):
        a, b = np.array(a), np.array(b)
        k = 0.30
        ca, cb = a * k, b * k  # tangents aim at the crossing, so arcs meet smoothly
        return (1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * ca + 3 * (1 - t) * t * t * cb + t ** 3 * b

    nw, ne, sw, se = (-0.5, -0.5), (0.5, -0.5), (-0.5, 0.5), (0.5, 0.5)
    pad = 1.0
    ry, rx = int(np.ceil(cy * pad)), int(np.ceil(cx * pad))
    for j in range(rows + 1):
        for i in range(cols):
            if (i + j) % 2 == 0:
                continue
            px, py = i * cx, top + j * cy
            ix = np.arange(int(px) - rx, int(px) + rx + 1)
            iy = np.arange(int(py) - ry, int(py) + ry + 1)
            gx, gy = np.meshgrid((ix - px) / cx, (iy - py) / cy)

            def d_to(curve):
                d = np.full(gx.shape, 9.0)
                for qx, qy in curve:
                    d = np.minimum(d, (gx - qx) ** 2 + (gy - qy) ** 2)
                return np.sqrt(d)

            period = i % 8
            if j == 0:
                arcs, kind = [arc(sw, se)], "open"
            elif j == rows:
                arcs, kind = [arc(nw, ne)], "open"
            elif j == rows // 2 and period == (1 if (rows // 2) % 2 == 0 else 0):
                arcs, kind = [arc(nw, sw), arc(ne, se)], "open"
            elif j in (rows // 2 - 1, rows // 2 + 1) and period in (4, 5) and rows > 4:
                arcs, kind = [arc(nw, ne), arc(sw, se)], "open"
            else:
                arcs, kind = [arc(nw, se), arc(ne, sw)], "cross"
            sel = np.ix_(iy % N, ix % N)
            ds = [d_to(a) for a in arcs]
            near = np.minimum.reduce(ds)
            if kind == "cross":
                over, below = (ds[0], ds[1]) if j % 2 == 0 else (ds[1], ds[0])
                core = np.maximum(np.abs(gx), np.abs(gy)) < 0.5
                hide = core & (over < 0.345)
                near = np.where(hide, over, near)
                dip = np.where(core & ~hide, np.clip(1 - (over - 0.345) / 0.16, 0, 1), 0)
                dist[sel] = np.where(core, near, np.minimum(dist[sel], near))
                under[sel] = np.maximum(under[sel], dip)
            else:
                dist[sel] = np.minimum(dist[sel], near)
    return dist, under, (cx + cy) / 2


def carved_wood():
    r = Rng("carved_wood")
    gh, dark, pores = _oak(r, 13, 0.75)
    top, height, rows, cols = 312.0, 400.0, 6, 16
    wob = r.noise(2, 14, 2.4) * 1.1
    d, under, cell = _knotwork(top, height, cols, rows)
    d = warp(d, wob, r.noise(2, 14, 2.4) * 1.1)
    under = warp(under, wob, wob * 0)
    w = 0.30
    ribbon = 1 - step(d, w - 0.055, w + 0.055)
    dome = np.sqrt(np.clip(1 - (d / (w * 1.25)) ** 2, 0, 1))
    line = np.exp(-(d / 0.055) ** 2)  # incised centre line
    vy = Y + r.noise(1, 9, 2.4, ax=2) * 1.4
    pane = step(vy, top - 40, top - 32) * (1 - step(vy, top + height + 32, top + height + 40))
    tool = r.noise(14, 70, 1.5, ax=0.6) * 0.7  # chisel marks in the sunk ground
    carve = -13 + tool + ribbon * (3.5 + 9 * dome - 4.0 * line - 3.0 * under)
    face = r.noise(2, 12, 2.4, ax=3) * 1.3
    h = mix(face, carve, pane)
    groove = np.zeros_like(h)
    for g in (top - 62, top - 52, top + height + 52, top + height + 62):
        groove += np.exp(-((vy - g) / 2.7) ** 2)
    # a row of small punched triangles outside the grooves
    for g, s in ((top - 84, 1), (top + height + 84, -1)):
        fx, fy = np.abs((U * 32) % 1 - 0.5) * 32, (vy - g) * s
        tri = step(10 - fy * 0.9 - fx, -0.5, 2) * step(fy, -6, -4)
        groove += 1.1 * tri * (fy < 14)
    groove = np.clip(groove, 0, 1.2)
    crack = _checks(r, 0.55)
    wear = 1 - 0.55 * pane * (1 - ribbon)
    h = h - 5 * groove + gh * 0.9 * wear - 6 * crack
    cav = cavity(h, 9)
    c = mix(rgb(104, 76, 52), rgb(46, 31, 22), dark)
    c = mix(c, rgb(96, 74, 56), 0.35 * step(r.noise(1, 8, 2.2), 0, 2))
    c = mix(c, rgb(24, 15, 11), np.clip(0.72 * pane * (1 - ribbon) + 0.6 * groove + 0.38 * under * ribbon * pane, 0, 0.88))
    c = mix(c, rgb(26, 16, 11), np.clip(0.55 * pores + 0.85 * crack, 0, 1))
    c = shade(c, 1 + 0.32 * cav + 0.05 * r.noise(60, 500, 0.6))
    c = mix(c, rgb(146, 114, 82), 0.40 * step(cav, 0.3, 1) * (0.35 + 0.65 * pane))  # hands wore the high places
    rough = 0.66 - 0.14 * step(cav, 0.2, 1) + 0.16 * step(-cav, 0.1, 1) + 0.04 * r.noise(20, 400, 0.8, ax=6)
    return dict(color=c, height=h, strength=0.62, rough=rough)


def old_planks():
    r = Rng("old_planks")
    count = 5
    edges = np.array([0, 0.215, 0.405, 0.61, 0.795, 1.0]) * N
    yy = Y + r.noise(1, 14, 2.2, ax=4) * 1.6
    k = np.clip(np.searchsorted(edges, yy % N, side="right") - 1, 0, count - 1)
    lo, hi = edges[k], edges[k + 1]
    inside = np.minimum(yy % N - lo, hi - yy % N)
    joint = np.array([0.18, 0.71, 0.42, 0.93, 0.57])[k] * N
    jx = (X - joint + r.noise(2, 40, 2) * 1.2 + N / 2) % N - N / 2
    board = k  # one board per row and tile; its two ends meet at the joint
    gh, dark, pores = _oak(r, 24, 1.3, [(0.30, 0.10, 0.030, 2.4), (0.84, 0.51, 0.036, 2.8), (0.08, 0.71, 0.024, 2.0)])
    off = np.array([0, 210, 470, 640, 880])[k]
    slide = lambda a: sample(a, X + off, Y + off * 0)  # each board gets its own stretch of tree
    gh, dark, pores = slide(gh), slide(dark), slide(pores)
    crack = np.clip(slide(_checks(r, 0.95)), 0, 1)
    near_end = np.exp(-np.abs(jx) / 70)
    split = (1 - step(np.abs(r.noise(6, 60, 1.6, ax=45)), 0, 0.10)) * step(near_end, 0.35, 0.8)
    crack = np.maximum(crack, split)
    gap = 1 - step(inside, 1.5, 5.5)
    butt = 1 - step(np.abs(jx), 1.0, 3.6)
    seam = np.maximum(gap, butt)
    rnd = r.g.random((3, count * 2 + 2)).astype(np.float32)
    cup = ((yy % N - (lo + hi) / 2) / (hi - lo) * 2) ** 2
    h = gh * 1.9 + cup * 3.2 + (rnd[0][board] - 0.5) * 5 - 5 * crack
    h -= 3.5 * np.exp(-inside / 7) + 3.0 * np.exp(-np.abs(jx) / 7)
    h = mix(h, -17 + r.noise(8, 100, 1.5), seam)
    c = mix(rgb(150, 141, 128), rgb(84, 75, 66), dark)
    warmth = np.clip(0.30 + 0.30 * r.noise(1, 14, 2.0, ax=4) + (rnd[1][board] - 0.5) * 0.5, 0, 0.7)
    c = mix(c, mix(rgb(124, 103, 80), rgb(60, 46, 36), dark), warmth)
    c = shade(c, 0.80 + 0.36 * rnd[2][board])
    damp = step(r.noise(1, 12, 2.2, ax=3) - 0.9 * (1 - step(inside, 0, 26)) + 0.2, -2.2, -0.7)
    c = shade(c, 0.68 + 0.32 * damp)
    c = mix(c, rgb(98, 104, 78), 0.35 * step(r.noise(3, 120, 1.6), 1.0, 2.4) * (1 - damp * 0.6))
    nail = np.zeros_like(h)
    rust = np.zeros_like(h)
    for b in range(count):
        for side in (-24, 24):
            for f in (0.24, 0.76):
                nx = (np.array([0.18, 0.71, 0.42, 0.93, 0.57])[b] * N + side + r.g.uniform(-3, 3)) % N
                ny = edges[b] + f * (edges[b + 1] - edges[b]) + r.g.uniform(-4, 4)
                dx = (X - nx + N / 2) % N - N / 2
                dy = (Y - ny + N / 2) % N - N / 2
                rr = np.maximum(np.abs(dx + dy * 0.2), np.abs(dy - dx * 0.2)) * 0.5 + 0.5 * np.hypot(dx, dy)
                nail = np.maximum(nail, 1 - step(rr, 5.4, 6.8))
                rust = np.maximum(rust, np.exp(-np.hypot(dx / 3.2, dy) / 8.5))
                h = mix(h, h - 4, np.exp(-(np.hypot(dx, dy) / 10) ** 2))
    rust = np.clip(rust * (1.0 + 0.35 * r.noise(10, 200, 1.4, ax=8)), 0, 1)
    c = mix(c, rgb(74, 42, 26), 0.75 * rust)
    c = shade(c, 1 + 0.30 * cavity(h, 6) + 0.05 * r.noise(60, 500, 0.6))
    c = mix(c, rgb(28, 23, 20), np.clip(0.75 * pores + 0.85 * crack, 0, 1))
    c = mix(c, rgb(16, 13, 11), seam * 0.92)
    c = mix(c, shade(np.broadcast_to(rgb(66, 50, 42), c.shape), 1 + 0.18 * r.noise(20, 300, 1)), nail)
    h = mix(h, blur(h, 6) + 2.5 + r.noise(20, 200, 1.2) * 0.35, nail)
    rough = 0.86 - 0.16 * (1 - damp) + 0.05 * r.noise(20, 400, 0.8, ax=6) - 0.22 * nail
    return dict(color=c, height=h, strength=0.55, rough=rough)


# ------------------------------------------------------------------- iron
def worn_iron():
    r = Rng("worn_iron")
    dents = np.zeros((N, N), np.float32)
    for n, amp in ((9, 5.0), (14, 3.0)):  # hammer faces: overlapping shallow bowls
        f1, _, _, _, _, _ = r.cells(n)(U * n + r.noise(1, 8, 2.4) * 0.10, V * n + r.noise(1, 8, 2.4) * 0.10)
        dents += amp * np.minimum(f1, 1.0) ** 2
    dents = blur(dents, 3.0)
    grit = r.noise(50, 512, 0.7)
    mask = r.noise(2, 260, 1.55)
    mask = warp(mask, r.noise(2, 40, 2) * 9, r.noise(2, 40, 2) * 9) - 0.30 * cavity(dents, 30)
    rust = step(mask, 0.42, 1.0)
    edge = step(mask, 0.0, 0.55) * (1 - rust)
    pits = step(r.noise(30, 220, 1.0), 1.5, 2.5)
    flakes = r.noise(12, 400, 1.35)
    scr = np.zeros_like(dents)
    for _ in range(210):
        a, ln = r.g.uniform(0, np.pi), r.g.uniform(30, 260)
        n = int(ln * 2)
        t = np.linspace(-0.5, 0.5, n)
        bend = r.g.uniform(-14, 14)
        px = r.g.uniform(0, N) + t * ln * np.cos(a) - bend * t * t * np.sin(a)
        py = r.g.uniform(0, N) + t * ln * np.sin(a) + bend * t * t * np.cos(a)
        s = r.g.uniform(0.25, 1.0) * (1 - (2 * t) ** 2)
        x0, y0 = np.floor(px), np.floor(py)
        for i in (0, 1):
            for j in (0, 1):
                wt = (1 - np.abs(px - x0 - i)) * (1 - np.abs(py - y0 - j)) * s
                np.maximum.at(scr, ((y0 + j).astype(int) % N, (x0 + i).astype(int) % N), wt.astype(np.float32))
    h = dents * 3.0 + 0.16 * grit - 1.8 * pits - 1.4 * scr * (1 - rust) + rust * (1.9 + 1.25 * flakes) + 0.25 * r.noise(8, 100, 1.5)
    cav = cavity(dents, 18)
    c = mix(rgb(112, 111, 112), rgb(140, 138, 136), step(cav + 0.6 * r.noise(4, 300, 1.2), -1.3, 1.5))
    # forge scale worn through: broad cloudy patches, only a hint of filing along x
    scale = warp(r.noise(5, 300, 1.7), r.noise(2, 30, 2) * 14, r.noise(2, 30, 2) * 14)
    brushed = 0.5 * r.noise(20, 512, 0.8, ax=5) + 0.9 * scale
    c = shade(c, 1 + 0.03 * grit + 0.075 * brushed)
    c = mix(c, rgb(62, 62, 66), 0.45 * step(scale, 0.2, 1.4))
    c = mix(c, rgb(184, 182, 178), 0.55 * scr)
    c = mix(c, rgb(74, 62, 56), 0.72 * edge)
    tone = np.clip(0.5 + 0.30 * r.noise(4, 300, 1.4), 0, 1)
    ox = mix(rgb(56, 36, 28), rgb(108, 68, 45), tone)
    ox = mix(ox, rgb(140, 92, 58), 0.45 * step(r.noise(12, 300, 1.1), 1.2, 2.4))
    ox = shade(ox, 1 + 0.20 * np.clip(flakes, -2, 2))
    c = mix(c, ox, rust)
    c = mix(c, rgb(34, 26, 23), 0.75 * pits)
    metal = np.clip((1 - rust) * (1 - 0.55 * edge) * (1 - 0.8 * pits), 0, 1)
    rough = mix(0.40 - 0.09 * step(cav, 0, 1) + 0.03 * grit + 0.035 * brushed + 0.05 * r.noise(3, 50, 1.8) - 0.08 * scr, 0.88 + 0.04 * flakes, rust)
    rough = rough + 0.20 * edge + 0.2 * pits
    return dict(color=c, height=h, strength=0.55, rough=rough, metal=metal)


# ------------------------------------------------------------------- snow
def wind_snow():
    r = Rng("wind_snow")
    dx, dy = r.noise(1, 9, 2.6) * 40, r.noise(1, 9, 2.6) * 26
    ph = V * 13 + 1.05 * r.noise(1, 7, 2.6, ax=2.2) + 0.12 * r.noise(4, 30, 2.2)
    p = ph % 1
    ripple = np.where(p < 0.66, step(p, 0, 0.66), 1 - step(p, 0.66, 1.0))  # long back, short lee face
    ripple = blur(ripple.astype(np.float32), 3.5)
    amp = np.clip(0.55 + 0.45 * r.noise(1, 6, 2.2), 0.05, 1.5)
    tongues = warp(r.noise(2, 60, 2.1, ax=3.2), dx, dy)
    crust = step(warp(r.noise(2, 60, 2.3, ax=3), dx, dy), 0.6, 1.0)  # scoured edges
    grain = r.noise(140, 512, 0.2)
    clump = r.noise(24, 200, 1.2)
    h = 17 * ripple * amp + 6.5 * blur(tongues, 3) + 2.6 * blur(crust, 1.6) + 0.42 * grain + 0.45 * clump
    cav = cavity(h, 14)
    c = mix(rgb(208, 219, 233), rgb(243, 245, 247), step(cav, -1.0, 0.55))
    c = mix(c, rgb(222, 224, 224), 0.35 * step(r.noise(1, 20, 2), 0.3, 2.0))
    c = shade(c, 1 + 0.012 * grain + 0.010 * clump)
    c = mix(c, rgb(150, 148, 146), 0.5 * step(r.noise(120, 512, 0.1), 3.5, 4.2))  # blown grit
    glint = step(r.noise(200, 512, 0.0), 2.6, 3.3)
    rough = 0.80 - 0.10 * crust + 0.035 * grain - 0.45 * glint
    return dict(color=c, height=h, strength=0.40, rough=rough)


# ----------------------------------------------------------------- stones
def wet_pebbles():
    r = Rng("wet_pebbles")
    wx, wy = r.noise(3, 26, 2.2) * 0.075, r.noise(3, 26, 2.2) * 0.075
    h = r.noise(20, 400, 1.0) * 0.7 - 16  # sand
    base = np.broadcast_to(rgb(74, 66, 57), (N, N, 3)) * (1 + 0.16 * r.noise(60, 512, 0.5))[..., None]
    c = base.astype(np.float32)
    rough = np.full((N, N), 0.52, np.float32) + 0.05 * r.noise(60, 512, 0.5)
    pal = np.stack([rgb(*p) for p in ((86, 90, 95), (62, 66, 72), (110, 107, 101), (98, 82, 68), (72, 82, 78), (128, 121, 110), (52, 52, 56), (104, 78, 70))])
    speck, vein0 = r.noise(70, 512, 0.6), r.noise(4, 30, 2.0)
    soft = r.noise(6, 90, 1.6)
    # small stones first, big ones lie on top
    for n, keep, size, lift in ((27, 0.95, 0.46, 0.0), (15, 0.72, 0.47, 5.0), (8, 0.50, 0.47, 10.0)):
        f1, f2, idx, dx, dy, edge = r.cells(n, 0.72)(U * n + wx * n / 9, V * n + wy * n / 9)
        cnt = n * n
        rnd = r.g.random((7, cnt)).astype(np.float32)
        ang, ecc = rnd[0] * np.pi, 0.62 + 0.36 * rnd[1]
        ca, sa = np.cos(ang)[idx], np.sin(ang)[idx]
        ex, ey = dx * ca + dy * sa, (-dx * sa + dy * ca) / ecc[idx]
        p = 2.5
        ell = (np.abs(ex) ** p + np.abs(ey) ** p) ** (1 / p)
        rad = size * (0.78 + 0.34 * rnd[2][idx])
        # rounded superellipse, trimmed by the neighbours so stones never cut through each other
        q = np.maximum(ell / rad, 1 - edge / (0.13))
        q = np.where(edge < 0.13, np.maximum(ell / rad, 1 - 0.55 * edge / 0.13), ell / rad)
        on = (rnd[3][idx] < keep)
        dome = np.clip(1 - np.clip(q, 0, 1) ** 2.6, 0, 1) ** 0.55
        px = N / n
        top = lift + dome * px * 0.34 + (rnd[4][idx] - 0.5) * 6 + (ex * (rnd[5][idx] - 0.5)) * px * 0.35 - 11
        mask = on & (q < 1) & (top > h - 1)
        m = blur(mask.astype(np.float32), 0.7) if n else mask
        col = pal[(rnd[6] * len(pal)).astype(int) % len(pal)][idx]
        col = mix(col.mean(-1, keepdims=True), col, 0.5)  # wet stone is mostly grey
        col = shade(col, 0.74 + 0.5 * rnd[4][idx])
        col = shade(col, 1 + 0.10 * speck * (0.4 + rnd[2][idx]) + 0.09 * soft)
        band = np.abs(((ex * 3.1 + 0.35 * vein0 + rnd[1][idx] * 9) % 1) - 0.5)
        col = mix(col, rgb(172, 168, 158), 0.65 * (1 - step(band, 0.02, 0.055)) * (rnd[5][idx] > 0.80))
        col = shade(col, 0.52 + 0.48 * step(dome, 0.05, 0.75))
        # contact shadow on whatever lies below
        sh = blur((on & (q < 1)).astype(np.float32), 7)
        c = shade(c, 1 - 0.50 * sh)
        c = mix(c, col, m)
        h = mix(h, top + soft * 0.35 + speck * 0.10, m)
        wetness = step(r.noise(2, 20, 2) + dome * 0.3, -1.6, 0.6)
        rough = mix(rough, 0.34 - 0.17 * wetness + 0.03 * speck + 0.12 * (rnd[0][idx] - 0.5), m)
    c = shade(c, 1 + 0.10 * cavity(h, 16))
    return dict(color=c, height=h, strength=0.62, rough=rough)


def basalt():
    r = Rng("basalt")
    wx, wy = r.noise(1, 90, 1.9), r.noise(1, 90, 1.9)
    h = np.zeros((N, N), np.float32)
    crack = np.zeros_like(h)
    tone = np.zeros_like(h)
    for n, m, amp, wob in ((4, 5, 34, 0.13), (10, 12, 13, 0.19), (24, 28, 4.5, 0.30)):
        f1, f2, idx, dx, dy, edge = r.cells(n, 0.95, m)(U * n + wx * wob, V * m + wy * wob)
        t = r.g.uniform(-1, 1, (4, n * m)).astype(np.float32)
        facet = t[0][idx] * 0.55 + dx * t[1][idx] * 1.1 + dy * t[2][idx] * 1.1  # tilted break faces
        h += amp * facet
        tone += t[3][idx] * (0.5 if n < 5 else 0.35)
        open_ = 1 - step(edge, 0.0, 0.045 if n < 5 else 0.05)
        crack = np.maximum(crack, open_ * step(t[0][idx] + 0.5 * r.noise(2, 12, 2), -0.1 if n < 12 else 1.0, 1.4))
    h = blur(h, 1.3)
    rough_n = r.noise(6, 512, 1.55)
    ridged = -np.abs(warp(r.noise(4, 120, 1.7), wx * 8, wy * 8))
    grain = r.noise(130, 512, 0.3)
    f1, _, idx, _, _, _ = r.cells(56, 1.0)(U * 56 + 0.5 * wx + 0.09 * grain, V * 56 + 0.5 * wy + 0.09 * rough_n)
    vr = r.g.random(56 * 56).astype(np.float32)[idx]
    ves = (1 - step(f1, -0.05 + 0.34 * (vr - 0.62), 0.03 + 0.80 * (vr - 0.62))) * (vr > 0.62) * step(r.noise(1, 9, 2), -0.4, 0.8)
    h += 3.4 * rough_n + 3.0 * ridged + 0.55 * grain - 8 * crack - 4.2 * ves
    cav = cavity(h, 12)
    c = mix(rgb(50, 51, 55), rgb(92, 92, 93), np.clip(0.42 + 0.30 * tone + 0.13 * rough_n, 0, 1))
    c = mix(c, rgb(94, 80, 68), 0.30 * step(r.noise(1, 40, 2.0), 0.5, 2.0))
    c = shade(c, 1 + 0.36 * cav + 0.075 * grain)
    c = mix(c, rgb(142, 140, 134), 0.38 * step(cav + 0.25 * rough_n, 0.75, 1.5))  # chipped edges
    lich = step(warp(r.noise(6, 200, 1.7), wx * 6, wy * 6) + 0.8 * r.noise(1, 5, 2), 2.0, 2.5)
    c = mix(c, shade(np.broadcast_to(rgb(136, 136, 126), c.shape), 1 + 0.12 * grain), 0.72 * lich)
    c = mix(c, rgb(18, 18, 21), np.clip(0.85 * crack + 0.75 * ves, 0, 1))
    h += lich * 0.9
    rough = 0.76 - 0.13 * step(r.noise(1, 14, 2.2), 0, 1.6) + 0.05 * grain + 0.10 * lich + 0.08 * crack
    return dict(color=c, height=h, strength=0.42, rough=rough)


# ------------------------------------------------------------------- wool
def wool_cloth():
    r = Rng("wool_cloth")
    ny = 64  # yarns per tile each way, 2/2 twill
    wx, wy = r.noise(2, 50, 1.8) * 1.6, r.noise(2, 50, 1.8) * 1.6
    u, v = (X + wx) / N * ny, (Y + wy) / N * ny
    iu, iv = np.floor(u).astype(int) % ny, np.floor(v).astype(int) % ny
    fu, fv = u % 1 - 0.5, v % 1 - 0.5
    wv = r.g.random((4, ny)).astype(np.float32)

    def yarn(across, along, idx):
        """One thread lying over two others: along runs 0..2 on the float."""
        width = 0.47 + 0.07 * wv[0][idx]
        prof = np.sqrt(np.clip(1 - (across / width) ** 2, 0, 1))
        rise = np.sin(np.pi * np.clip(along / 2, 0, 1)) ** 0.55
        fib = np.sin(TAU * (along * 1.7 + across * 1.6 + wv[1][idx] * 5))
        return (0.30 + 0.70 * rise) * (0.25 + 0.75 * prof), prof, fib

    lum = r.noise(40, 512, 0.6)
    warp_up = (iv - iu) % 4 < 2
    hw, pw, tw = yarn(fu, (v - iu) % 4, iu)
    hf, pf, tf = yarn(fv, (u - iv + 3) % 4, iv)
    hh = np.where(warp_up, hw, hf)
    prof = np.where(warp_up, pw, pf)
    fib = np.where(warp_up, tw, tf)
    hair_a = r.noise(60, 512, 0.7, ax=7)
    hair_b = r.noise(60, 512, 0.7, ay=7)
    hair_c = warp(r.noise(50, 400, 0.6, ax=10), wy * 12, wx * 12)
    fuzz = step(np.maximum(np.maximum(hair_a, hair_b), hair_c), 1.4, 3.0)
    slub = r.noise(3, 60, 1.6)
    h = 6.0 * hh + 0.55 * fib * prof + 0.6 * lum + 1.8 * fuzz + 1.1 * slub
    a, b = rgb(112, 101, 87), rgb(84, 80, 77)  # undyed brown over grey sheep
    ca = shade(np.broadcast_to(a, (N, N, 3)), 0.86 + 0.28 * wv[2][iu])
    cb = shade(np.broadcast_to(b, (N, N, 3)), 0.86 + 0.28 * wv[3][iv])
    c = np.where(warp_up[..., None], ca, cb)
    c = shade(c, (0.42 + 0.58 * step(hh, 0.12, 0.85)) * (1 + 0.09 * fib * prof + 0.10 * lum))
    c = mix(c, rgb(150, 138, 122), 0.36 * fuzz)
    c = shade(c, 1 + 0.05 * r.noise(1, 20, 1.8))
    c = mix(c, rgb(66, 56, 47), 0.22 * step(r.noise(1, 12, 2), 0.6, 2.0))
    rough = 0.93 + 0.03 * lum - 0.03 * fuzz
    return dict(color=c, height=h, strength=0.36, rough=rough)


# ------------------------------------------------------------------- turf
def turf():
    r = Rng("turf")
    g, S = r.g, N * 2
    soil = r.noise(4, 400, 1.6)
    tuft = r.noise(3, 14, 1.6)
    lean = r.noise(1, 5, 2.4) * 1.1 + 0.6
    z = np.repeat(np.repeat(soil * 2.0 - 14, 2, 0), 2, 1)
    owner = np.full((S, S), -1, np.int32)
    along = np.zeros((S, S), np.float32)
    side = np.zeros((S, S), np.float32)
    layers = 6
    per = 15000
    cols = []
    for layer in range(layers):
        x0, y0 = g.uniform(0, N, per * 2), g.uniform(0, N, per * 2)
        keep = tuft[y0.astype(int) % N, x0.astype(int) % N] + g.normal(0, 0.8, per * 2) > (-1.6 if layer < 2 else -0.6) + 0.1 * layer
        x0, y0 = x0[keep][:per], y0[keep][:per]
        n = len(x0)
        ln = g.uniform(20, 56, n) * (0.8 + 0.06 * layer)
        an = lean[y0.astype(int) % N, x0.astype(int) % N] + g.normal(0, 0.85, n)
        bend = g.normal(0, 0.9, n)
        wd = g.uniform(1.0, 2.1, n)
        t = np.linspace(0, 1, 96, dtype=np.float32)[None, :]
        a = an[:, None] + bend[:, None] * t
        dl = ln[:, None] / 96
        px = x0[:, None] + np.cumsum(np.cos(a), 1) * dl
        py = y0[:, None] + np.cumsum(np.sin(a), 1) * dl
        rise = layer * 2.0 - 8 + g.uniform(-1.5, 1.5, n)[:, None] + 11 * np.sin(np.pi * np.minimum(t * 0.72, 1))
        ids = np.arange(n)[:, None] + sum(len(q) for q in cols)
        for s in np.linspace(-1, 1, 7):
            ww = wd[:, None] * (1 - t ** 2.2) * s
            qx = (px - np.sin(a) * ww) * 2
            qy = (py + np.cos(a) * ww) * 2
            hz = rise - 1.3 * abs(s) ** 2 + 0.9 * abs(s)
            fx, fy = np.floor(qx).astype(int).ravel() % S, np.floor(qy).astype(int).ravel() % S
            flat = fy * S + fx
            hz = np.broadcast_to(hz, px.shape).ravel().astype(np.float32)
            order = np.argsort(hz, kind="stable")  # highest written last wins
            flat, hz = flat[order], hz[order]
            zf = z.ravel()
            ok = hz > zf[flat]
            fl, sel = flat[ok], order[ok]
            zf[fl] = hz[ok]
            owner.ravel()[fl] = np.broadcast_to(ids, px.shape).ravel()[sel]
            along.ravel()[fl] = np.broadcast_to(t, px.shape).ravel()[sel]
            side.ravel()[fl] = s
        pick = g.random(n)[:, None]
        q = np.where(pick < 0.34, rgb(90, 94, 54), np.where(pick < 0.72, rgb(134, 119, 80), np.where(pick < 0.90, rgb(66, 78, 42), rgb(158, 142, 104))))
        cols.append((q * g.uniform(0.72, 1.18, n)[:, None]).astype(np.float32))
    table = np.concatenate(cols + [np.zeros((1, 3), np.float32)])
    big = table[owner]
    big = big * (0.62 + 0.50 * along + 0.10 * np.abs(side))[..., None]
    big = mix(big, rgb(168, 150, 112), 0.45 * step(along, 0.72, 1.0) * (owner % 3 == 0))
    big = mix(big, rgb(210, 216, 220), 0.40 * step(along, 0.55, 1.0) * (owner % 7 == 0))  # frost
    sc = shade(np.broadcast_to(rgb(54, 43, 33), (N, N, 3)), 1 + 0.25 * soil)
    big = np.where(owner[..., None] < 0, np.repeat(np.repeat(sc, 2, 0), 2, 1), big)
    down = lambda a: (a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2]) / 4
    c, h = down(big), down(z)
    occ = np.clip((h - blur(h, 7)) / 11, -1, 1)
    c = shade(c, np.clip(0.84 + 0.55 * occ, 0.22, 1.35) * (1 + 0.07 * r.noise(1, 10, 2)))
    h = h + 4 * tuft
    rough = 0.82 - 0.12 * step(down(along), 0.4, 1) - 0.10 * step(occ, 0, 1) + 0.1 * (down((owner < 0).astype(np.float32)))
    return dict(color=c, height=h, strength=0.34, rough=rough)


SETS = {f.__name__: f for f in (carved_wood, old_planks, worn_iron, wind_snow, wet_pebbles, basalt, wool_cloth, turf)}


# ----------------------------------------------------------------- output
def _u8(a):
    return (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)


def _coarse(a, s):
    """Round to multiples of s: invisible under real detail, and PNG packs it far better."""
    return np.clip(np.round(a.astype(np.float32) / s) * s, 0, 255).astype(np.uint8)


def _half(a):
    return (a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2]) / 4


def render(name) -> dict[str, np.ndarray]:
    """-> {map: uint8 array}. color and normal 1024, roughness and metalness 512."""
    s = SETS[name]()
    n = normal(s["height"], s["strength"])
    out = {
        "color": _coarse(_u8(s["color"]), 3 if name == "wind_snow" else 4),
        # multiples of 4 around 128 keep the angle error near one degree
        "normal": np.clip(np.round(n * 127.5 / 4) * 4 + 128, 0, 255).astype(np.uint8),
        "roughness": _coarse(_u8(_half(np.clip(s["rough"], 0.05, 1))), 2),
    }
    if "metal" in s:
        out["metalness"] = _coarse(_u8(_half(s["metal"])), 3)
    return out


def save_png(a, path):
    """PNG with one filter for the whole image, the best of four. The usual per-row
    guess is about 20% worse on rounded noise."""
    h, w = a.shape[:2]
    i = a.reshape(h, w, -1).astype(np.int16)
    left, up, both = np.zeros_like(i), np.zeros_like(i), np.zeros_like(i)
    left[:, 1:], up[1:], both[1:, 1:] = i[:, :-1], i[:-1], i[:-1, :-1]
    guess = left + up - both
    pa, pb, pc = abs(guess - left), abs(guess - up), abs(guess - both)
    paeth = np.where((pa <= pb) & (pa <= pc), left, np.where(pb <= pc, up, both))
    best = None
    for kind, pred in ((0, 0), (1, left), (2, up), (4, paeth)):
        rows = (i - pred).astype(np.uint8).reshape(h, -1)
        raw = np.concatenate([np.full((h, 1), kind, np.uint8), rows], 1).tobytes()
        for strategy in (0, 1):
            z = zlib.compressobj(9, 8, 15, 9, strategy)
            data = z.compress(raw) + z.flush()
            if best is None or len(data) < len(best):
                best = data
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    head = struct.pack(">IIBBBBB", w, h, 8, 2 if a.ndim == 3 else 0, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head) + chunk(b"IDAT", best) + chunk(b"IEND", b""))


def write_all(folder: Path, names=None) -> list[Path]:
    folder.mkdir(parents=True, exist_ok=True)
    done = []
    for name in names or SETS:
        for kind, a in render(name).items():
            p = folder / f"{name}_{kind}.png"
            save_png(a, p)
            done.append(p)
    return done
