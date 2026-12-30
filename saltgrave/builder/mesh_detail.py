"""Small tiling detail sets for the hero meshes: one 8-bit height map each.

The client turns a height map into a normal and a roughness image, so 256x256
costs 64 KB instead of three pictures. Same maths here (for the preview) and in
MeshCodec.luau. Tiling is exact: noise is shaped in Fourier space on a torus.
"""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np

N = 256


@dataclass(frozen=True)
class Set:
    bump: float  # height range in pixels
    rough_low: float  # roughness where the height is 0
    rough_high: float  # and where it is 1
    metal: float = 0.0


SETS = {
    "skin": Set(0.8, 0.60, 0.46),
    "eye": Set(0.0, 0.08, 0.08),
    "hair": Set(3.6, 0.78, 0.50),
    "wool": Set(3.0, 1.0, 0.88),
    "leather": Set(2.0, 0.86, 0.58),
    "iron": Set(1.7, 0.74, 0.42, 1.0),
    "mail": Set(9.0, 0.85, 0.38, 1.0),
    "wood": Set(5.0, 0.95, 0.66),
    "bark": Set(9.0, 1.0, 0.85),
    "stone": Set(6.5, 0.96, 0.74),
    "snow": Set(2.4, 0.85, 0.62),
    "needle": Set(5.0, 0.9, 0.6),
    "bone": Set(2.5, 0.75, 0.5),
}


def _noise(seed, lo, hi, beta=1.8, ax=1.0, ay=1.0):
    fx, fy = np.fft.rfftfreq(N)[None] * N * ax, np.fft.fftfreq(N)[:, None] * N * ay
    f = np.sqrt(fx**2 + fy**2)
    f[0, 0] = 1
    amp = f ** (-beta / 2 - 0.5) / (1 + (lo / f) ** 6) / (1 + (f / hi) ** 6)
    amp[0, 0] = 0
    w = np.fft.rfft2(np.random.default_rng(seed).standard_normal((N, N)))
    o = np.fft.irfft2(w * amp, s=(N, N))
    return o / o.std()


def _cells(seed, n, m=None):
    """Distance to the cell border on a wrapped Voronoi."""
    m = m or n
    g = np.random.default_rng(seed)
    y, x = (np.mgrid[0:N, 0:N] + 0.5) / N
    px, py = x * n, y * m
    jx, jy = g.random((m, n)), g.random((m, n))
    f1 = np.full((N, N), 9.0)
    f2 = f1.copy()
    for j in range(-2, 3):
        for i in range(-2, 3):
            cx, cy = np.floor(px).astype(int) + i, np.floor(py).astype(int) + j
            d = np.hypot(px - cx - jx[cy % m, cx % n], py - cy - jy[cy % m, cx % n])
            f2 = np.where(d < f1, f1, np.minimum(f2, d))
            f1 = np.minimum(f1, d)
    return f2 - f1


def height(kind) -> np.ndarray:
    """uint8 (N,N), row 0 is v = 0."""
    y, x = (np.mgrid[0:N, 0:N]) / N
    tau = 2 * np.pi
    if kind == "skin":
        h = 0.75 * np.tanh(_cells(1, 34) * 4) + 0.1 * _noise(2, 4, 60) - 0.12 * np.maximum(_noise(3, 40, 90), 0)
    elif kind == "eye":
        h = np.full((N, N), 0.5)
    elif kind == "hair":
        h = 0.5 * _noise(4, 14, 90, 0.9, ax=1, ay=14) + 0.35 * _noise(5, 5, 30, 1.2, ax=1, ay=9)
    elif kind == "wool":
        wob = 0.0035 * _noise(6, 2, 8)
        u, v = (x + wob) * 28, (y + 0.0035 * _noise(7, 2, 8)) * 28
        twill = np.abs(np.sin(tau / 2 * (u + v))) * 0.7 + 0.3 * np.abs(np.sin(tau / 2 * (u * 1 - v * 3)))
        h = twill + 0.16 * _noise(8, 10, 100, 0.9) + 0.12 * _noise(9, 2, 9)
    elif kind == "leather":
        h = np.tanh(_cells(10, 26) * 3.2) + 0.25 * np.tanh(_cells(11, 9) * 3) + 0.14 * _noise(12, 3, 50) - 0.3 * np.maximum(_noise(13, 6, 60, 1.5, ay=6) - 1.6, 0)
    elif kind == "iron":
        pits = np.maximum(_noise(14, 24, 100, 1.0) - 1.3, 0)
        dents = np.tanh(_cells(15, 9) * 1.4)
        scr = np.maximum(_noise(16, 20, 100, 0.8, ax=1, ay=12) - 1.7, 0)
        h = 0.5 * dents + 0.12 * _noise(17, 3, 40) - 0.35 * pits - 0.3 * scr
    elif kind == "mail":  # rows of linked rings, every other row turned
        h = np.zeros((N, N))
        for lay, (ox, oy, tilt) in enumerate(((0, 0, 1), (0.5, 0.5, -1))):
            u, v = x * 12 + ox, y * 12 + oy
            fu, fv = u - np.round(u), v - np.round(v)
            r = np.hypot(fu, fv * 1.05)
            ring = np.sqrt(np.maximum(0, 1 - ((r - 0.43) / 0.135) ** 2))
            h = np.maximum(h, ring * (0.72 + 0.4 * tilt * fv))
        h = h + 0.03 * _noise(33, 8, 60)
    elif kind == "wood":
        warp = 0.035 * _noise(18, 1, 5, 2.2, ay=2)
        rings = np.sin(tau * (x * 7 + warp * 9))
        h = 0.35 * rings + 0.42 * _noise(19, 10, 90, 0.8, ay=12) - 0.9 * np.maximum(_noise(20, 6, 60, 1.0, ay=14) - 1.35, 0)
    elif kind == "bark":
        c = np.tanh(_cells(21, 9, 4) * 2.4)
        h = c + 0.25 * _noise(22, 6, 70, 1.2, ay=4)
    elif kind == "stone":
        crack = np.tanh(_cells(23, 5) * 9)
        h = 0.32 * _noise(24, 2, 90, 1.7) + 0.45 * crack - 0.3 * np.maximum(_noise(25, 20, 90, 0.8) - 1.2, 0)
    elif kind == "snow":
        h = 0.6 * _noise(26, 2, 20, 2.2) + 0.2 * _noise(27, 40, 110, 0.4)
    elif kind == "needle":
        h = _noise(28, 14, 90, 0.8, ax=1, ay=5)
    elif kind == "bone":
        h = _noise(29, 4, 60, 1.6, ay=3) - 0.5 * np.maximum(_noise(30, 20, 80, 1.0) - 1.4, 0)
    lo, hi = np.percentile(h, [0.5, 99.5])
    return np.round(np.clip((h - lo) / (hi - lo + 1e-9), 0, 1) * 255).astype(np.uint8)


_CACHE: dict = {}


def maps(kind):
    """-> normal (N,N,3) uint8, OpenGL style; roughness (N,N) uint8. Image row 0 is the top."""
    if kind not in _CACHE:
        s, raw = SETS[kind], height(kind)
        h = raw.astype(np.float64) / 255 * s.bump
        dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
        dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
        k = 1 / np.sqrt(dx * dx + dy * dy + 1)
        n = np.stack([-dx * k, dy * k, k], 2)
        rough = s.rough_low + (s.rough_high - s.rough_low) * raw / 255
        _CACHE[kind] = (np.clip(np.floor(n * 127 + 127 + 0.5), 0, 255).astype(np.uint8), np.floor(rough * 255 + 0.5).astype(np.uint8))
    return _CACHE[kind]
