"""The outer shore of Chapter Two: height and material maps, same grid and format as terrain.py.

The land is rock; everything a person can stand on was opened in it. FLOORS are those openings.
Sea toward -Z. Aud's farm in the middle, Kaldvik west across an inlet, Hollowness north up its
valley, Ternholt east on a bare table of rock with a beach hidden under it.
"""
from __future__ import annotations

import math
from functools import lru_cache

import numpy as np

from . import terrain as T
from .terrain import CELL, HALF, N, fbm, smooth, value_noise

ARENA, ARENA_RADIUS, ARENA_Y = (178.0, -120.0), 42.0, 4.0
TABLE_Y = 34.0  # the top of Ternholt's rock
FIRES = {"AudsFarm": (4.0, -20.0), "Kaldvik": (-146.0, 20.0), "Hollowness": (2.0, 164.0), "Ternholt": (160.0, 22.0)}

SHORE = [(-256, -128), (-236, -120), (-216, -74), (-180, -66), (-130, -70), (-100, -84), (-60, -96), (0, -100), (50, -102),
         (84, -98), (100, -128), (124, -168), (146, -170), (210, -170), (228, -176), (256, -176)]
INLET = [(-92, -140), (-84, -70), (-82, -20), (-88, 18), (-86, 40)]
MATERIALS = [*T.MATERIALS, ("LeafyGrass", (92, 87, 64)), ("Pebble", (98, 97, 96))]
SAND, MUD, GROUND, SNOW, ROCK, SLATE, BASALT, GLACIER, ICE, GRASS, PEBBLE = range(11)

# name -> (x, z, height) knots. `short` roads run through the gates, `long` ones past the dead.
ROADS = {
    "landing": [(0, -98, 3.0), (0, -86, 4.6), (0, -60, 6.0), (0, -38, 7.2), (4, -12, 8.4)],
    "kaldvik_short": [(4, -12, 8.4), (-22, -14, 8.2), (-46, -20, 7.4), (-60, -20, 6.7)],
    "kaldvik_yard": [(-104, -20, 6.4), (-118, -12, 7.0), (-134, 6, 8.0), (-146, 20, 8.4), (-160, 20, 8.6)],
    "kaldvik_long": [(4, -12, 8.4), (-22, 4, 9.2), (-44, 26, 11.0), (-56, 52, 13.0), (-72, 74, 14.0), (-98, 80, 13.0), (-122, 68, 11.2), (-136, 46, 9.4), (-146, 20, 8.4)],
    "hollow_short": [(4, -12, 8.4), (8, 18, 10.5), (14, 48, 13.0), (16, 80, 17.0), (10, 112, 21.0), (4, 140, 24.0), (2, 164, 25.0)],
    "hollow_long": [(14, 40, 12.4), (40, 48, 13.4), (62, 66, 15.4), (74, 92, 19.0), (70, 120, 23.0), (50, 142, 26.0), (24, 154, 26.0), (2, 164, 25.0)],
    "beacon": [(-22, 170, 25.4), (-46, 158, 29.0), (-62, 138, 35.0), (-62, 116, 40.0)],
    "tern_short": [(4, -12, 8.4), (36, -14, 8.4), (66, -18, 8.8), (92, -14, 10.0), (138, -2, 34.0), (160, 14, 34.0)],
    "tern_long": [(30, -14, 8.4), (60, 6, 9.6), (92, 26, 12.0), (112, 54, 16.5), (138, 78, 22.0), (172, 84, 27.0), (202, 72, 31.0), (208, 50, 34.0), (190, 38, 34.0)],
    "beach": [(160, 14, 34.0), (152, -10, 33.0), (150, -34, 23.0), (164, -56, 11.5), (178, -72, 4.4), (178, -84, 4.0)],
}
# openings: road name -> half width, and wide places (x, z, radius)
WIDTH = dict(landing=16, kaldvik_short=16, kaldvik_yard=16, kaldvik_long=13, hollow_short=10, hollow_long=12, beacon=8, tern_short=9, tern_long=11, beach=7.5)
WIDE = [(-26, -50, 40), (26, -50, 40), (0, -20, 36), (-14, -80, 40), (30, -80, 36), (-60, -50, 36), (62, -60, 26), (62, -80, 22),
        (-190, 10, 42), (-170, -20, 40), (-150, 20, 34), (-172, 48, 34), (-200, -34, 26), (-134, -40, 34), (-98, 80, 17),
        (0, 188, 44), (-26, 184, 32), (28, 184, 30), (-62, 118, 13), (64, 100, 17), (142, 78, 14), (100, 38, 14)]
TABLE = [(150, 24, 24), (166, 30, 30), (186, 18, 26), (188, 2, 14), (150, 4, 20), (196, 40, 18)]
# x, z, radius, height: level ground under houses
PADS = [(-196, 20, 34, 8.6), (-168, 60, 21, 8.8), (-206, -34, 9, 7.6), (-186, -34, 9, 7.6), (-166, -34, 9, 7.6), (-146, -34, 9, 7.6),
        (-28, 8, 13, 9.4), (4, -20, 8, 8.4), (-146, 20, 10, 8.4), (0, 206, 26, 25.4), (2, 164, 10, 25.0), (-40, 200, 11, 26.0), (40, 192, 11, 26.4), (-62, 116, 8, 40.0)]
FIELDS = [(-47, -56, -11, -30), (11, -56, 47, -30), (-47, -89, -11, -65), (11, -89, 47, -65)]  # x0, z0, x1, z1
STACKS = [(-150, -190, 10, 48), (-168, -206, 6, 24), (-70, -212, 12, 58), (-54, -200, 6, 20), (92, -206, 11, 54), (104, -220, 7, 30),
          (238, -222, 10, 44), (-226, -164, 9, 38)]
OUTCROPS = [(-62, 14, 7, 6), (-46, 2, 5, 4), (52, 22, 7, 7), (-118, 34, 8, 7), (-126, -56, 7, 5), (58, -34, 6, 5), (-112, 62, 6, 6), (60, 104, 7, 8), (76, 74, 6, 5),
            (-30, 156, 6, 5), (48, 170, 7, 7), (134, 92, 7, 7), (84, 34, 6, 6), (74, -84, 8, 7), (-64, -74, 6, 4), (-226, -58, 8, 7)]


def _spline(points, step=1.5):
    p = np.array(points, float)
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))])
    t = np.append(np.arange(0, s[-1], step), s[-1])
    out = np.stack([T.spline(list(zip(s, p[:, k])), t) for k in range(3)], 1)
    return out


@lru_cache(None)
def road(name):
    """(n, 3) array of x, z, height every ~1.5 studs."""
    return _spline(ROADS[name])


def distance(x, z, line):
    """-> distance to a sampled line and the index of its nearest sample. Row by row: the grid is large."""
    x, z = np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float))
    d2 = (x[..., None] - line[:, 0]) ** 2 + (z[..., None] - line[:, 1]) ** 2
    i = d2.argmin(-1)
    return np.sqrt(np.take_along_axis(d2, i[..., None], -1)[..., 0]), i


def road_distance(x, z):
    """Nearest road of all: distance only."""
    return np.min([distance(x, z, road(n))[0] for n in ROADS], 0)


def shore_z(x):
    return np.interp(np.asarray(x, float), *np.array(SHORE, float).T)


@lru_cache(1)
def inlet():
    return _spline([(x, z, 0) for x, z in INLET])


def discs(X, Z, items):
    """Distance outside a union of discs (negative within)."""
    return np.min([np.hypot(X - x, Z - z) - r for x, z, r in items], 0)


@lru_cache(1)
def maps():
    """-> heights, materials as [z][x] arrays sampled at voxel column centres."""
    c = np.arange(N) * CELL - HALF + CELL / 2
    X, Z = np.meshgrid(c, c)
    rough, wob, fine = fbm(X, Z, 30, 111), fbm(X, Z, 34, 121), fbm(X, Z, 10, 105)
    d = Z - shore_z(X) + fbm(X, Z, 26, 103) * 3
    inl = distance(X, Z, inlet())[0] - (13 + 3 * fbm(X, Z, 22, 140) + 9 * smooth(-60, -120, Z))
    d = np.minimum(d, inl)  # studs to salt water, along the open coast and up the inlet

    near = {n: distance(X, Z, road(n)) for n in ROADS}
    # Lie of the land: each road lifts the ground around it to its own height
    wsum, hsum = 0, 0
    for n, (dist, i) in near.items():
        w = 1 / (dist + 5) ** 4
        wsum, hsum = wsum + w, hsum + w * road(n)[i, 2]
    lie = hsum / wsum + rough * 1.3
    beach = np.where(d > 0, 0.17 * d, np.where(d > -26, 0.24 * d, -6.2 - (-d - 26) * 0.5))
    beach = np.where(inl < 0, np.minimum(beach, -9.5 * smooth(1, -9, inl)), beach)  # too deep to wade
    beach = np.maximum(beach, -30 + rough * 2)
    h = beach + (lie - beach) * smooth(4, 24, d)

    # Rock wherever nobody ever cleared a way
    out = discs(X, Z, WIDE)
    for n, (dist, _) in near.items():
        if n != "beach":
            out = np.minimum(out, dist - WIDTH[n])
    out = np.minimum(out, inl - 6)
    gully = np.clip(1 - np.abs(value_noise(X + Z * 0.4, Z * 0.3 - X * 0.2, 21, 108)) * 4, 0, 1) ** 1.5 * 4
    into = np.minimum(out + wob * 5 + fine * 3 - gully * smooth(4, 14, out), d - 5)
    far = np.maximum.reduce([smooth(82, 190, Z), smooth(-214, -246, X), smooth(208, 246, X) * smooth(-190, -120, Z)])
    dip = fbm(X, Z * 0.3, 52, 160) * 0.3 + 1
    low = np.interp(into, [0, 3.5, 11, 15, 40], [0, 13, 15, 20, 24]) * (1 + 0.2 * rough)
    high = np.interp(into, *T.STRATA)
    wall = (low + (high - low) * far) * dip + smooth(6, 40, into) * fbm(X, Z, 13, 133) * 4 * (0.4 + far)
    h = h + np.maximum(wall, 0) + smooth(-14, 0, into) * 2.5

    # Ternholt's table: bare rock standing by itself
    rim = discs(X, Z, TABLE) + fine * 3 + wob * 3
    drop = np.interp(rim, [-6, 0, 3, 7, 10, 18, 22, 34], [0, -0.6, -9, -11.5, -22, -24.5, -36, -46]) * (1 + 0.1 * wob)
    table = TABLE_Y + drop + np.clip(-rim, 0, 4) * 0.0 + rough * 0.5 * (rim < 0)
    h = np.where(rim < 44, np.maximum(np.minimum(h, np.interp(rim, [0, 30, 44], [TABLE_Y - 1, 26, 90])), table), h)

    # The hidden beach, cliffs on three sides
    r = np.hypot(X - ARENA[0], Z - ARENA[1])
    behind = r - (ARENA_RADIUS + 5) + fine * 3 + wob * 2
    cliff = ARENA_Y + np.interp(behind, [0, 4, 9, 13, 24], [0, 13, 15, 27, 31]) * (1 + 0.12 * wob)
    h = np.where((d > 3) & (behind > 0) & (behind < 26) & (X > 118), np.maximum(h, np.minimum(cliff, 33)), h)
    h = h + (ARENA_Y - h) * (1 - smooth(ARENA_RADIUS + 3, ARENA_RADIUS + 9, r)) * smooth(-14, 6, d + 6)
    h = np.where(r < ARENA_RADIUS + 3, ARENA_Y, h)

    # A shelf below Orm's hall, so its legs show from the beach
    low = 14 + 2.5 * fine + 1.5 * rough
    dip = 1 - smooth(0.75, 1.1, np.hypot((X - 196) / 25, (Z + 46) / 31) + 0.1 * fine)
    h = np.where(d > 3, h + (np.minimum(h, low) - h) * dip, h)
    h = np.where(r < ARENA_RADIUS + 3, ARENA_Y, h)

    # Roads last: they are cut into whatever was there
    for n, (dist, i) in near.items():
        a, b = (3.4, 9.5) if n == "beach" else (4, 10) if n == "tern_short" else (4.5, 13)
        k = 1 - smooth(a, b, dist)
        if n == "beach":
            k = k * smooth(ARENA_RADIUS + 1, ARENA_RADIUS + 3, r)
        h = h + (road(n)[i, 2] + 0.25 * rough - h) * k * smooth(-6, 6, d)
    for x, z, rad, y in PADS:
        h = h + (y - h) * (1 - smooth(rad, rad + 8, np.hypot(X - x, Z - z)))
    pd = np.min([dist for dist, _ in near.values()], 0)

    bare = np.zeros((N, N), bool)
    for x, z, rad, top in OUTCROPS:
        q = np.hypot((X - x) * (1 + 0.3 * math.sin(z)), Z - z) / rad + fbm(X, Z, 8, 171) * 0.3
        h = h + top * np.interp(q, [0, 0.45, 0.75, 1.1, 1.35], [1, 0.9, 0.5, 0.14, 0]) * smooth(6, 11, pd)
        bare |= (q < 1.05) & (pd > 8)
    for x, z, rad, top in STACKS:
        h = T.stack(h, X, Z, x, z, rad, top)
    h = np.clip(h, -34, 150)

    # Late winter: snow keeps to the shade, the hollows and the high ground; the farm is showing through
    gz, gx = np.gradient(h, CELL)
    slope = np.degrees(np.arctan(np.hypot(gx, gz)))
    grit, patch = fbm(X, Z, 14, 177), fbm(X, Z, 24, 190)
    cold = smooth(40, 150, Z) * 0.95 + patch + 0.25 * smooth(-14, 2, gz * 30) - 0.1
    m = np.full((N, N), SNOW)
    m[cold < 0.24] = GRASS
    m[(cold < 0.24) & (grit < -0.1)] = GROUND
    tilled = np.any([(X > a) & (X < c) & (Z > b) & (Z < e) for a, b, c, e in FIELDS], 0)
    m[tilled] = GROUND
    m[tilled & (grit > 0.22)] = SNOW
    m[d < 14 + grit * 5] = PEBBLE
    m[d < 8 + grit * 3] = SAND
    tread = grit * 1.4 + value_noise(X, Z, 6, 105) * 1.2
    m[(pd < 5.6 + tread * 1.5) & (value_noise(X, Z, 5, 125) > 0.0)] = GROUND
    m[pd < 3.2 + tread] = MUD
    yard = np.hypot(X + 158, Z - 14)
    m[(yard < 24 + grit * 8)] = MUD  # Kaldvik's yard is swept
    m[rim < 1] = ROCK
    m[(rim < 1) & (patch > 0.2)] = SNOW
    m[(rim < 1) & (grit < -0.2)] = SLATE
    m[bare] = ROCK
    m[bare & (slope < 24) & (grit > 0)] = SNOW
    m[h < -2.5] = MUD
    bed = np.sin((h + fbm(X, Z, 40, 112) * 7) / 4.6)
    steep = (h > -28) & (slope > 34)
    m[steep] = ROCK
    m[steep & (slope > 45)] = SLATE
    m[steep & (slope > 45) & (bed > -0.1)] = BASALT
    m[(slope < 44 + grit * 6) & (h > 12) & (into > 3) & (rim > 3) & (grit > -0.25)] = SNOW
    m[(h > 3) & (d < -20) & (slope < 48)] = SNOW
    frost = fbm(X, Z, 17, 191)
    m[r < ARENA_RADIUS + 3] = PEBBLE
    m[(r < ARENA_RADIUS + 3) & (frost > 0.0)] = SAND
    m[(r < ARENA_RADIUS + 3) & (frost < -0.28)] = MUD
    m[(r < ARENA_RADIUS + 3) & (r > ARENA_RADIUS - 6 + grit * 8) & (Z > ARENA[1] - 12)] = SNOW
    for fx, fz in FIRES.values():
        m[np.hypot(X - fx, Z - fz) < 6] = MUD
    return h, m


def height_at(x: float, z: float) -> float:
    return T.height_at(x, z, maps()[0])


def slope_at(x: float, z: float) -> float:
    e = 2.0
    return math.degrees(math.atan(math.hypot(height_at(x + e, z) - height_at(x - e, z), height_at(x, z + e) - height_at(x, z - e)) / (2 * e)))


def module_source() -> str:
    return T.module_source(maps(), MATERIALS, "builder/halls_land.py")


def map_image(path):
    """Debug map, north (+Z) up: python -m builder.halls_land out.png"""
    from PIL import Image
    h, m = maps()
    col = np.array([c for _, c in MATERIALS])[m].astype(float)
    gz, gx = np.gradient(h, CELL)
    col *= np.clip(0.9 + gx * 0.3 + gz * 0.2, 0.4, 1.4)[..., None]
    col[h < 0] = col[h < 0] * 0.3 + np.array([30, 55, 70]) * 0.7
    Image.fromarray(np.clip(np.kron(col[::-1], np.ones((7, 7, 1))), 0, 255).astype("u1")).save(path)


if __name__ == "__main__":
    import sys
    map_image(sys.argv[1])
    print(len(module_source()), "chars", maps()[0].min(), maps()[0].max())
