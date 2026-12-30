"""The shore itself: a 128x128 height and material map on Roblox's 4-stud voxel grid.

Studs throughout. Sea level is y=0, the sea lies toward -Z, cliffs toward +Z and the
path runs from the Landing (-X) past the Netmakers to the Shipgrave (+X).
"""
from __future__ import annotations

import base64
from functools import lru_cache

import numpy as np

N, CELL, HALF = 128, 4, 256
HEIGHT_OFFSET, HEIGHT_SCALE = 64, 256  # stored = (h + offset) * scale, as u16

ARENA = (180.0, -3.0)
ARENA_RADIUS = 42.0
ARENA_Y = 4.0  # on a voxel boundary, so the floor is truly flat
FIRES = {"Landing": (-176.0, 2.0), "Netmakers": (-32.0, 17.0), "Shipgrave": (99.0, 7.0)}
STREAM_X = 34.0

# x, z, height. The walk from the jetty to the boss.
PATH = [
    (-200, -26, 2.6), (-190, -12, 3.8), (-172, -3, 5.0), (-150, 10, 7.6), (-128, 15, 8.6), (-108, 6, 7.4),
    (-86, -6, 5.4), (-62, -5, 6.0), (-38, 7, 8.0), (-14, 12, 8.6), (8, 26, 11.2), (30, 32, 12.4),
    (52, 26, 11.2), (70, 8, 8.4), (86, -4, 6.6), (104, -5, 5.6), (122, -3, 4.6), (134, -3, 4.0), (180, -3, 4.0),
]
SHORE = [(-256, -20), (-215, -32), (-190, -31), (-160, -20), (-130, -20), (-100, -34), (-60, -34), (-20, -26),
         (20, -10), (55, -14), (85, -36), (110, -42), (130, -47), (180, -54), (225, -46), (256, -30)]
CLIFF = [(-256, 0), (-215, 24), (-180, 36), (-150, 46), (-118, 34), (-86, 38), (-50, 56), (-10, 62), (34, 66),
         (62, 52), (86, 36), (112, 30), (134, 44), (180, 56), (222, 42), (256, 10)]
STACKS = [(-120, -138, 9, 44), (-104, -150, 6, 26), (-36, -186, 13, 62), (-20, -170, 6, 22), (72, -150, 8, 36),
          (150, -190, 15, 74), (168, -176, 7, 34), (212, -140, 10, 46), (-196, -170, 11, 52)]

# index -> (Enum.Material name, terrain tint)
MATERIALS = [
    ("Sand", (74, 71, 67)), ("Mud", (57, 53, 50)), ("Ground", (76, 72, 68)), ("Snow", (205, 212, 222)),
    ("Rock", (92, 93, 96)), ("Slate", (82, 87, 94)), ("Basalt", (54, 57, 63)), ("Glacier", (176, 192, 202)),
    ("Ice", (118, 142, 156)),
]
SAND, MUD, GROUND, SNOW, ROCK, SLATE, BASALT, GLACIER, ICE = range(9)


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def spline(points, xs):
    """Smooth 1-d curve through (x, y) knots (monotone x)."""
    px, py = np.array(points, float).T
    d = np.gradient(py, px)
    i = np.clip(np.searchsorted(px, xs, "right") - 1, 0, len(px) - 2)
    w = px[i + 1] - px[i]
    t = np.clip((xs - px[i]) / w, 0, 1)
    return ((2 * t**3 - 3 * t**2 + 1) * py[i] + (t**3 - 2 * t**2 + t) * w * d[i]
            + (3 * t**2 - 2 * t**3) * py[i + 1] + (t**3 - t**2) * w * d[i + 1])


def value_noise(x, z, scale, seed):
    x, z = np.asarray(x, float) / scale, np.asarray(z, float) / scale
    ix, iz = np.floor(x).astype(np.int64), np.floor(z).astype(np.int64)
    fx, fz = x - ix, z - iz
    fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)

    def h(a, b):
        n = (a * 374761393 + b * 668265263 + seed * 2147483647) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 32767.5 - 1
    return ((h(ix, iz) * (1 - fx) + h(ix + 1, iz) * fx) * (1 - fz)
            + (h(ix, iz + 1) * (1 - fx) + h(ix + 1, iz + 1) * fx) * fz)


def fbm(x, z, scale, seed):
    return sum(value_noise(x, z, scale / 2**o, seed + o) * 0.5**o for o in range(3)) / 1.75


@lru_cache(1)
def path_samples():
    """(n, 3) array of x, z, height every ~1.5 studs."""
    p = np.array(PATH, float)
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))])
    t = np.arange(0, s[-1], 1.5)
    return np.stack([spline(list(zip(s, p[:, k])), t) for k in range(3)], 1)


def path_distance(x, z):
    """-> distance to the path, path height at the nearest point."""
    p = path_samples()
    x, z = np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float))
    d2 = (x[..., None] - p[:, 0]) ** 2 + (z[..., None] - p[:, 1]) ** 2
    i = d2.argmin(-1)
    return np.sqrt(np.take_along_axis(d2, i[..., None], -1)[..., 0]), p[i, 2]


def shore_z(x):
    return spline(SHORE, np.asarray(x, float))


def cliff_z(x):
    return spline(CLIFF, np.asarray(x, float))


# x, z, radius, height: level ground for buildings and fires
PADS = [(*FIRES["Landing"], 9, 5.2), (*FIRES["Netmakers"], 11, 8.4), (*FIRES["Shipgrave"], 9, 5.8),
        (-66, 14, 11, 8.0), (-44, 32, 12, 10.0), (-8, 34, 12, 11.0), (-14, -4, 10, 7.0), (-206, 0, 10, 5.4)]


# Outcrops too big for parts: x, z, radius, height
OUTCROPS = [(-150, 30, 7, 6), (-128, -12, 6, 4), (-117, -22, 8, 9), (-121, -31, 6, 6), (-100, 25, 6, 5), (-88, 24, 7, 7), (-24, -20, 6, 4), (2, 46, 8, 7),
            (24, -14, 8, 8), (58, -12, 6, 4), (74, 36, 6, 6), (95, -46, 8, 8), (103, -54, 6, 5), (106, 25, 8, 8), (-182, 24, 7, 6), (-214, -24, 7, 6), (122, 24, 6, 6)]
# Cliff face: studs into the rock -> height. Risers are near vertical, treads hold snow.
STRATA = ([-60, 0, 3, 10, 13, 21, 24, 32, 35, 60, 400], [0, 0, 14, 16, 31, 33, 47, 49.5, 62, 67, 100])


def stack(h, X, Z, x, z, r, top):
    """Raise one sea stack out of the height map."""
    ang = np.arctan2(Z - z, X - x)
    lobes = 1 + 0.2 * np.sin(ang * 3 + x) + 0.13 * np.sin(ang * 5 + z)  # buttresses and cracks
    q = np.hypot(X - x, (Z - z) * 1.25) / (r * lobes) + fbm(X, Z, 7, 40) * 0.16
    crown = top * (0.84 + 0.03 * (X - x) - 0.02 * (Z - z)) + value_noise(X, Z, 5, int(x) & 63) * top * 0.17
    shelf = np.interp(q, [0, 0.55, 0.68, 1.0, 1.1, 1.3, 1.42, 1.7], [1, 0.95, 0.7, 0.62, 0.26, 0.2, 0.0, -1.2])
    body = np.where(shelf > 0, crown * shelf, shelf * 25)
    # one or two sides have fallen away and left a shoulder for the snow
    for turn, level in ((x * 0.7, 0.56), (x * 0.7 + 2.4, 0.34)):
        body = np.where((np.cos(ang - turn) > 0.3) & (q > 0.12), np.minimum(body, top * level + value_noise(X, Z, 6, 3) * 1.5), body)
    return np.maximum(h, body)


@lru_cache(1)
def maps():
    """-> heights, materials as [z][x] arrays sampled at voxel column centres."""
    c = np.arange(N) * CELL - HALF + CELL / 2
    X, Z = np.meshgrid(c, c)
    d = Z - shore_z(X) + fbm(X, Z, 26, 3) * 3
    pd, ph = path_distance(X, Z)
    rough = fbm(X, Z, 30, 11)

    beach = np.where(d > 0, 0.17 * d, np.where(d > -30, 0.2 * d, -6 - (-d - 30) * 0.55))
    beach = np.maximum(beach, -30 + rough * 2)
    land = ph + rough * 1.5 + np.maximum(pd - 9, 0) * 0.07 * np.where(Z > shore_z(X) + 20, 1, 0.2)
    h = beach + (land - beach) * smooth(6, 24, d)
    h = h + (ph - h) * (1 - smooth(4, 13, pd)) * smooth(-2, 10, d)

    for x, z, r, y in PADS:
        h = h + (y - h) * (1 - smooth(r, r + 9, np.hypot(X - x, Z - z)))

    # Cliffs: how far "into the rock" each column is, bitten by gullies and thickened by the icefall
    sx = STREAM_X + np.sin(Z / 13) * 5
    along = X + Z * 0.35
    gully = np.clip(1 - np.abs(value_noise(along, Z * 0.2, 19, 8)) * 4.2, 0, 1) ** 1.5 * 9 + np.clip(1 - np.abs(value_noise(along, Z * 0.2, 47, 9)) * 5, 0, 1) * 9
    fall = np.exp(-(((X - sx) / 8.5) ** 2)) * 9 * (Z > 30)
    wob = fbm(X, Z, 34, 21) * 9 + fbm(X, Z, 9, 5) * 4 - gully * (1 - np.clip(fall / 4, 0, 1)) + fall
    back = Z - cliff_z(X) + wob
    west = (-224 - X) + wob - np.maximum(-96 - Z, 0) * 0.7
    east = (X - 236) + wob - np.maximum(-84 - Z, 0) * 0.7
    into = np.maximum(np.maximum(back, west), east)
    talus = smooth(-15, 0, into) * 5
    # beds dip and thin along the shore, so no ledge runs level for long
    dip = fbm(X, Z * 0.3, 52, 60) * 0.32 + 1
    wall = np.interp(into, *STRATA) * dip + smooth(6, 40, into) * fbm(X, Z, 13, 33) * 5
    wall = np.maximum(wall, 0)
    keep = smooth(ARENA_RADIUS + 3, ARENA_RADIUS + 12, np.hypot(X - ARENA[0], Z - ARENA[1])) * smooth(5, 11, pd)
    h = h + (talus + wall) * keep
    h = np.where((into > 2) & (h < 30), np.maximum(h, wall * keep + np.minimum(h, 0) * (1 - smooth(2, 12, into))), h)

    for x, z, r, top in STACKS:
        h = stack(h, X, Z, x, z, r, top)
    bare = np.zeros((N, N), bool)
    for x, z, r, top in OUTCROPS:
        q = np.hypot((X - x) * (1 + 0.3 * np.sin(z)), Z - z) / r + fbm(X, Z, 8, 71) * 0.3
        h = h + top * np.interp(q, [0, 0.45, 0.75, 1.1, 1.35], [1, 0.9, 0.5, 0.14, 0]) * smooth(5, 9, pd)
        bare |= (q < 1.05) & (pd > 7)

    # Frozen stream, from the cliff to the sea
    stream = (np.abs(X - sx) < 4.5 + rough) & (Z > shore_z(X) - 10) & (Z < cliff_z(X) + 12)
    h = np.where(stream, h - 0.7, h)

    r = np.hypot(X - ARENA[0], Z - ARENA[1])
    h = h + (ARENA_Y - h) * (1 - smooth(ARENA_RADIUS + 3, ARENA_RADIUS + 14, r)) * smooth(-14, 6, d)
    h = np.where(r < ARENA_RADIUS + 3, ARENA_Y, h)
    h = np.clip(h, -34, 150)

    gz, gx = np.gradient(h, CELL)
    slope = np.degrees(np.arctan(np.hypot(gx, gz)))
    grit = fbm(X, Z, 14, 77)
    m = np.full((N, N), SNOW)
    m[d < 15 + grit * 5] = GROUND
    m[d < 9 + grit * 3] = SAND
    tread = grit * 1.4 + value_noise(X, Z, 6, 5) * 1.3
    m[pd < 3.0 + tread] = MUD
    m[(pd < 3.2) & (value_noise(X, Z, 7, 15) > 0.45)] = GROUND
    m[(pd >= 3.0 + tread) & (pd < 5.4 + tread * 1.6) & (value_noise(X, Z, 5, 25) > 0.1)] = GROUND
    m[(r < ARENA_RADIUS + 4) & (grit < 0.25)] = MUD
    m[(r < ARENA_RADIUS + 2) & (grit < -0.35)] = GROUND
    m[(r < ARENA_RADIUS + 4) & (grit >= 0.25)] = SNOW
    frost = fbm(X, Z, 17, 91)
    m[(r < ARENA_RADIUS + 1) & (frost > 0.12)] = ICE
    m[(r < ARENA_RADIUS + 4) & (r > ARENA_RADIUS - 9 + grit * 9) & (frost <= 0.12)] = SNOW
    m[h < -3] = MUD
    m[bare] = ROCK
    m[bare & (slope < 24) & (grit > -0.3) & (d > 10)] = SNOW
    bed = np.sin((h + fbm(X, Z, 40, 12) * 7) / 4.6)  # rock changes with height, in bands
    steep = (h > -28) & (slope > 33)
    m[steep] = ROCK
    m[steep & (slope > 44)] = SLATE
    m[steep & (slope > 44) & (bed > -0.1)] = BASALT
    m[(slope < 47 + grit * 6) & (h > 7) & ((into > 2) | (Z < shore_z(X) - 30))] = SNOW
    ice = (np.abs(X - sx) < 5 + 3.5 * smooth(20, -4, into) + fbm(X, Z, 7, 3) * 2) & (into > -5) & (into < 26) & (Z > 30)
    m[ice] = GLACIER
    m[ice & (value_noise(X, Z, 6, 2) > 0.35)] = SNOW
    m[stream & (h > -2) & (slope < 45)] = GLACIER
    for fx, fz in FIRES.values():
        m[np.hypot(X - fx, Z - fz) < 6] = MUD
    return h, m


def height_at(x: float, z: float, h=None) -> float:
    """Surface height, bilinear between voxel columns, as Roblox smooths it (about). `h`: another world's height map."""
    h = maps()[0] if h is None else h
    u = min(max((x + HALF - CELL / 2) / CELL, 0), N - 1.001)
    v = min(max((z + HALF - CELL / 2) / CELL, 0), N - 1.001)
    i, j = int(u), int(v)
    a, b = u - i, v - j
    return float((h[j, i] * (1 - a) + h[j, i + 1] * a) * (1 - b) + (h[j + 1, i] * (1 - a) + h[j + 1, i + 1] * a) * b)


def slope_at(x: float, z: float) -> float:
    e = 2.0
    gx = (height_at(x + e, z) - height_at(x - e, z)) / (2 * e)
    gz = (height_at(x, z + e) - height_at(x, z - e)) / (2 * e)
    return float(np.degrees(np.arctan(np.hypot(gx, gz))))


def module_source(data=None, materials=None, maker="builder/terrain.py") -> str:
    """The TerrainData module: chapter one by default, or another world's (heights, material indices)."""
    h, m = maps() if data is None else data
    raw = np.round((h + HEIGHT_OFFSET) * HEIGHT_SCALE).astype("<u2").tobytes() + m.astype("u1").tobytes()
    # 3000 bytes is a multiple of 3, so every chunk decodes on its own
    chunks = [base64.b64encode(raw[i:i + 3000]).decode() for i in range(0, len(raw), 3000)]
    out = ["--!strict", f"-- Generated by {maker}. Do not edit.",
           "-- Data: u16 heights (z rows of x), then u8 material index (0-based), base64 in chunks.",
           "return {", f"\tcolumns = {N},", f"\tcell = {CELL},", f"\torigin = {-HALF},",
           f"\theightOffset = {HEIGHT_OFFSET},", f"\theightScale = {HEIGHT_SCALE},", "\tmaterials = {"]
    out += [f"\t\t{{ material = Enum.Material.{n}, color = Color3.fromRGB({c[0]}, {c[1]}, {c[2]}) }}," for n, c in materials or MATERIALS]
    out += ["\t},", "\tchunks = {"] + [f'\t\t"{c}",' for c in chunks] + ["\t},", "}", ""]
    return "\n".join(out)


def map_image(path):
    """Debug map: python -m builder.terrain out.ppm"""
    h, m = maps()
    col = np.array([c for _, c in MATERIALS])[m].astype(float)
    gz, gx = np.gradient(h, CELL)
    col *= np.clip(0.9 + gx * 0.3 + gz * 0.2, 0.4, 1.4)[..., None]
    col[h < 0] = col[h < 0] * 0.3 + np.array([30, 55, 70]) * 0.7
    img = np.clip(np.kron(col[::-1], np.ones((6, 6, 1))), 0, 255).astype("u1")
    with open(path, "wb") as f:
        f.write(f"P6 {N * 6} {N * 6} 255\n".encode() + img.tobytes())


if __name__ == "__main__":
    import sys
    map_image(sys.argv[1])
    print(len(module_source()), "chars", maps()[0].min(), maps()[0].max())
