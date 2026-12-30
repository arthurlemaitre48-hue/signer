"""Sculpting core: signed distance fields -> marching cubes -> decimation -> clean vertex data.

A Field is a function f(P) -> distance for points P (n,3). Shapes are added with
smooth unions and only touch points near their own box, so hundreds of locks of
hair stay cheap. After decimation every vertex is pushed back onto the true
surface and gets its normal from the field, so low triangle counts keep the
shading of the full sculpt.
"""
from __future__ import annotations

import zlib
from dataclasses import dataclass

import fast_simplification
import numpy as np
from scipy.ndimage import map_coordinates
from skimage.measure import marching_cubes

F = np.float32
FAR = 1e3


def v3(*a):
    return np.array(a, F)


def rot(rx=0.0, ry=0.0, rz=0.0):
    """Same order as Roblox CFrame.Angles, degrees."""
    a, b, c = np.radians([rx, ry, rz])
    X = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    Y = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    Z = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return (X @ Y @ Z).astype(F)


def clamp01(x):
    return np.clip(x, 0, 1)


def sstep(a, b, x):
    t = clamp01((x - a) / (b - a))
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------- noise
_LATTICE: dict[int, np.ndarray] = {}


def noise(P, scale=1.0, seed=0):
    """Smooth value noise in about [-1, 1]. scale: cells per unit, scalar or 3-vector."""
    lat = _LATTICE.get(seed)
    if lat is None:
        lat = _LATTICE[seed] = np.random.default_rng(seed + 71).uniform(-1, 1, (24, 24, 24)).astype(F)
    q = (P * np.asarray(scale, F) + 11.37 * (seed % 7 + 1)) % 24
    i = np.floor(q)
    t = q - i
    q = i + t * t * (3 - 2 * t)
    return map_coordinates(lat, q.T, order=1, mode="grid-wrap") * 1.5


def fbm(P, scale=1.0, octaves=4, seed=0, gain=0.5):
    out, amp, s = 0.0, 1.0, np.asarray(scale, F)
    for o in range(octaves):
        out = out + amp * noise(P, s, seed + o)
        amp *= gain
        s = s * 2.03
    return out / (2 - 2 * gain ** octaves) * (2 * (1 - gain) + 1) / 1.5


def ridge(P, scale=1.0, octaves=3, seed=0):
    """Sharp crests: 0..1."""
    out, amp, s = 0.0, 0.5, np.asarray(scale, F)
    for o in range(octaves):
        out = out + amp * (1 - np.abs(noise(P, s, seed + o)))
        amp *= 0.5
        s = s * 2.1
    return out


# ------------------------------------------------------------------- shapes
def ellipsoid(P, c, r, R=None):
    q = P - np.asarray(c, F)
    if R is not None:
        q = q @ R
    r = np.asarray(r, F)
    k0 = np.linalg.norm(q / r, axis=1)
    k1 = np.linalg.norm(q / (r * r), axis=1)
    return np.where(k0 < 1e-4, -r.min(), k0 * (k0 - 1) / np.maximum(k1, 1e-6))


def capsule(P, a, b, ra, rb=None, flat=1.0, up=None):
    """Tapered capsule. flat<1 squashes it along `up` (blades of hair, straps)."""
    a, b = np.asarray(a, F), np.asarray(b, F)
    rb = ra if rb is None else rb
    ab, pa = b - a, P - a
    t = clamp01(pa @ ab / max(float(ab @ ab), 1e-9))
    d = pa - t[:, None] * ab
    if up is not None and flat != 1.0:
        u = np.asarray(up, F)
        u = u - ab * (u @ ab) / max(float(ab @ ab), 1e-9)
        u = u / (np.linalg.norm(u) + 1e-9)
        d = d + np.outer(d @ u, u) * (1 / flat - 1)
        return (np.linalg.norm(d, axis=1) - (ra + (rb - ra) * t)) * max(flat, 0.45)
    return np.linalg.norm(d, axis=1) - (ra + (rb - ra) * t)


def box(P, c, half, r=0.0, R=None):
    q = P - np.asarray(c, F)
    if R is not None:
        q = q @ R
    q = np.abs(q) - (np.asarray(half, F) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r


def cylinder(P, a, b, r, edge=0.0):
    a, b = np.asarray(a, F), np.asarray(b, F)
    ab = b - a
    n = np.linalg.norm(ab)
    ax = ab / n
    pa = P - (a + b) / 2
    h = pa @ ax
    d = np.linalg.norm(pa - h[:, None] * ax, axis=1) - (r - edge)
    e = np.abs(h) - (n / 2 - edge)
    return np.sqrt(np.maximum(d, 0) ** 2 + np.maximum(e, 0) ** 2) + np.minimum(np.maximum(d, e), 0) - edge


def torus(P, c, R0, r, axis=1, squash=1.0):
    q = P - np.asarray(c, F)
    o = [i for i in range(3) if i != axis]
    return np.sqrt((np.sqrt(q[:, o[0]] ** 2 + q[:, o[1]] ** 2) - R0) ** 2 + (q[:, axis] / squash) ** 2) - r


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def smax(a, b, k):
    return -smin(-a, -b, k)


def polyline(P, pts, radii, flat=1.0, up=None, k=0.0):
    d = np.full(len(P), FAR, F)
    for i in range(len(pts) - 1):
        d = smin(d, capsule(P, pts[i], pts[i + 1], radii[i], radii[i + 1], flat, up), k)
    return d


def curve(pts, n):
    """Catmull-Rom through pts, n samples."""
    p = np.asarray(pts, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    t = np.linspace(0, len(p) - 3 - 1e-6, n)
    i = t.astype(int)
    u = (t - i)[:, None]
    a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]
    return (0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u**2 + (3 * b - a - 3 * c + d) * u**3)).astype(F)


class Carve:
    """Running distance at a set of points. Local shapes are only evaluated near themselves."""

    def __init__(self, P):
        self.P = P
        self.d = np.full(len(P), FAR, F)

    def _near(self, lo, hi, pad):
        lo, hi = np.asarray(lo, F) - pad, np.asarray(hi, F) + pad
        P = self.P
        return np.flatnonzero((P[:, 0] > lo[0]) & (P[:, 0] < hi[0]) & (P[:, 1] > lo[1]) & (P[:, 1] < hi[1]) & (P[:, 2] > lo[2]) & (P[:, 2] < hi[2]))

    def add(self, d, k=0.0):
        self.d = smin(self.d, d, k)
        return self

    def cut(self, d, k=0.0):
        self.d = smax(self.d, -d, k)
        return self

    def tube(self, pts, radii, k=0.0, cut=False, flat=1.0, up=None):
        """Union (or groove) of a tapered polyline."""
        pts = np.asarray(pts, F)
        radii = np.broadcast_to(np.asarray(radii, F), (len(pts),))
        pad = float(radii.max()) * (1 / flat if flat < 1 else 1) + k + 0.03 * float(np.ptp(pts, axis=0).max() + 0.3)
        i = self._near(pts.min(0), pts.max(0), pad)
        if len(i):
            d = polyline(self.P[i], pts, radii, flat, up)
            self.d[i] = smax(self.d[i], -d, k) if cut else smin(self.d[i], d, k)
        return self

    def blob(self, c, r, k=0.0, cut=False, R=None):
        m = float(np.max(r))
        i = self._near(np.asarray(c) - m, np.asarray(c) + m, k + 0.25 * m)
        if len(i):
            d = ellipsoid(self.P[i], c, r, R)
            self.d[i] = smax(self.d[i], -d, k) if cut else smin(self.d[i], d, k)
        return self


# ------------------------------------------------------------------- meshes
@dataclass
class Section:
    """One material of a hero mesh. Vertices in the mesh's own frame (studs)."""
    material: str
    pos: np.ndarray
    nrm: np.ndarray
    col: np.ndarray  # 0..1 sRGB
    tri: np.ndarray
    uv: np.ndarray | None = None

    def moved(self, scale=1.0, offset=(0, 0, 0), R=None):
        s = np.asarray(scale, F) * np.ones(3, F)
        p, n = self.pos * s, self.nrm / s
        if R is not None:
            p, n = p @ R.T, n @ R.T
        n = n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)
        return Section(self.material, p + np.asarray(offset, F), n, self.col, self.tri, self.uv)

    def mirrored(self):
        m = np.array([-1, 1, 1], F)
        return Section(self.material, self.pos * m, self.nrm * m, self.col, self.tri[:, ::-1], None)


def gradient(f, P, e):
    g = np.stack([f(P + d) - f(P - d) for d in np.eye(3, dtype=F) * e], 1)
    return g / (np.linalg.norm(g, axis=1, keepdims=True) + 1e-9)


def drop_specks(v, t, keep):
    """Removes loose crumbs smaller than `keep` of the largest piece's triangles."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    n = len(v)
    e = np.concatenate([t[:, :2], t[:, 1:]])
    _, lab = connected_components(coo_matrix((np.ones(len(e), bool), (e[:, 0], e[:, 1])), (n, n)), directed=False)
    size = np.bincount(lab[t[:, 0]], minlength=lab.max() + 1)
    t = t[size[lab[t[:, 0]]] >= keep * size.max()]
    used, inv = np.unique(t, return_inverse=True)
    return v[used], inv.reshape(-1, 3)


def sculpt(f, lo, hi, step, tris, material, color, ao=None, ao_reach=None, eps=None, specks=0.01, agg=5, sharp=False) -> Section:
    """f -> Section. color(P, N, ao) -> (n,3) in 0..1 or a constant. ao: extra field that also shades it."""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.maximum(np.ceil((hi - lo) / step).astype(int) + 1, 4)
    axes = [np.arange(k, dtype=F) * step + l for k, l in zip(n, lo)]
    vol = np.empty(n, F)
    slab = max(1, int(900_000 // (n[1] * n[2])))
    gy, gz = np.meshgrid(axes[1], axes[2], indexing="ij")
    for i in range(0, n[0], slab):
        xs = axes[0][i:i + slab]
        P = np.empty((len(xs), n[1], n[2], 3), F)
        P[..., 0], P[..., 1], P[..., 2] = xs[:, None, None], gy, gz
        vol[i:i + slab] = f(P.reshape(-1, 3)).reshape(len(xs), n[1], n[2])
    # close the surface at the box so nothing is open
    for ax in range(3):
        for e in (0, -1):
            s = [slice(None)] * 3
            s[ax] = e
            vol[tuple(s)] = np.maximum(vol[tuple(s)], step * 0.5)
    v, t, _, _ = marching_cubes(vol, 0.0, spacing=(step,) * 3, gradient_direction="ascent")
    v = v.astype(F) + lo.astype(F)
    v, t = drop_specks(v, t, specks)
    if len(t) > tris:
        v, t = fast_simplification.simplify(v.astype(F), t.astype(np.int64), target_count=tris, agg=agg)
        v = v.astype(F)
    e = eps or step * 0.75
    for _ in range(2):
        g = gradient(f, v, step * 0.5)
        v = v - g * np.clip(f(v), -step, step)[:, None] * 0.8
    nrm = gradient(f, v, e)
    a, b, c = (v[t[:, k]] for k in range(3))
    fn = np.cross(b - a, c - a)
    if (np.einsum("ij,ij->i", fn, nrm[t].mean(1)) < 0).mean() > 0.5:
        t = t[:, ::-1]
        fn = -fn
    # where the field lies (thin or creased places) trust the triangles
    vn = np.zeros_like(v)
    for k in range(3):
        np.add.at(vn, t[:, k], fn)
    vn /= np.linalg.norm(vn, axis=1, keepdims=True) + 1e-12
    bad = np.einsum("ij,ij->i", vn, nrm) < 0.35
    nrm[bad] = vn[bad]
    fields = [f] if ao is None else [f, ao]
    reach = ao_reach or float(np.max(hi - lo)) * 0.12
    occ = np.zeros(len(v), F)
    for h, w in ((0.12, 0.2), (0.3, 0.25), (0.6, 0.3), (1.0, 0.25)):
        q = v + nrm * (h * reach)
        d = np.minimum.reduce([g(q) for g in fields])
        occ += w * clamp01(1 - d / (h * reach))
    shade = clamp01(1 - occ * 0.85)
    rgb = color(v, nrm, shade) if callable(color) else np.broadcast_to(np.asarray(color, F), v.shape)
    s = Section(material, v, nrm.astype(F), np.clip(rgb, 0, 1).astype(F), t.astype(np.int32))
    return s


def join(parts):
    """Several sections of one material -> one."""
    o, pos, nrm, col, tri, uv = 0, [], [], [], [], []
    for p in parts:
        pos.append(p.pos), nrm.append(p.nrm), col.append(p.col), tri.append(p.tri + o)
        uv.append(p.uv)
        o += len(p.pos)
    u = None if any(x is None for x in uv) else np.concatenate(uv)
    return Section(parts[0].material, np.concatenate(pos), np.concatenate(nrm), np.concatenate(col), np.concatenate(tri), u)


def grid_surface(pos, material, color, closed_u=False, double=False):
    """(m,n,3) grid -> Section with averaged normals. Faces look along du x dv."""
    m, n = pos.shape[:2]
    idx = np.arange(m * n).reshape(m, n)
    iu = np.arange(m if closed_u else m - 1)
    a = idx[iu][:, :-1].ravel()
    b = idx[(iu + 1) % m][:, :-1].ravel()
    c = idx[(iu + 1) % m][:, 1:].ravel()
    d = idx[iu][:, 1:].ravel()
    t = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])
    v = pos.reshape(-1, 3).astype(F)
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    ok = np.linalg.norm(fn, axis=1) > 1e-12
    t, fn = t[ok], fn[ok]
    nrm = np.zeros_like(v)
    for k in range(3):
        np.add.at(nrm, t[:, k], fn)
    nrm /= np.linalg.norm(nrm, axis=1, keepdims=True) + 1e-12
    rgb = color(v, nrm) if callable(color) else np.broadcast_to(np.asarray(color, F), v.shape)
    s = Section(material, v, nrm, np.clip(rgb, 0, 1).astype(F), t.astype(np.int32))
    if double:
        s = join([s, Section(material, v, -nrm, s.col, t[:, ::-1].astype(np.int32))])
    return s


def rgb(*c):
    return np.array(c, F) / 255


def blend(a, b, t):
    t = np.asarray(t, F)
    return a + (np.asarray(b, F) - a) * (t[:, None] if t.ndim == 1 else t)


def paint(base, n):
    return np.broadcast_to(np.asarray(base, F), (n, 3)).copy()


def seed_of(name):
    return zlib.crc32(name.encode()) % 10_000


# ------------------------------------------------------------------- export
UV_SCALE = {"skin": 5.5, "hair": 2.2, "wool": 2.4, "leather": 2.9, "iron": 1.3, "mail": 2.4, "wood": 0.75, "stone": 0.33, "snow": 0.5, "eye": 1.0, "bark": 0.6, "needle": 1.2, "bone": 2.0}


@dataclass
class Packed:
    material: str
    center: np.ndarray
    size: np.ndarray
    tint: np.ndarray
    pos: np.ndarray  # u16, 0..4095
    oct: np.ndarray  # u8
    chart: np.ndarray  # u8, axis * 2 + side
    col: np.ndarray  # u8
    tri: np.ndarray  # u16
    long: int  # axis the texture's v follows
    uv_scale: float


def oct_encode(n):
    n = n / (np.abs(n).sum(1, keepdims=True) + 1e-12)
    x, y = n[:, 0].copy(), n[:, 1].copy()
    lower = n[:, 2] < 0
    sx, sy = np.where(x >= 0, 1, -1), np.where(y >= 0, 1, -1)
    x2, y2 = (1 - np.abs(y)) * sx, (1 - np.abs(x)) * sy
    x, y = np.where(lower, x2, x), np.where(lower, y2, y)
    return np.round((np.stack([x, y], 1) * 0.5 + 0.5) * 255).astype(np.uint8)


def long_axis(s: Section) -> int:
    return int(np.argmax(np.ptp(s.pos, axis=0))) if s.material in ("wood", "bark", "hair") else 1


def box_uv(p, chart, long, scale):
    """UV of a point on one side of the box. MeshCodec.luau does the same sum."""
    uv = np.zeros((len(p), 2), F)
    for axis in range(3):
        v = long if long != axis else (1 if axis != 1 else 2)
        u = 3 - axis - v
        even = 1 if (v - u) % 3 == 1 else -1  # right-handed frames, so normal maps never flip
        for sg in (0, 1):
            m = chart == axis * 2 + sg
            uv[m, 0] = p[m, u] * even * (1 if sg else -1)
            uv[m, 1] = -p[m, v]
    return uv * scale


def split_charts(s: Section):
    """Each triangle takes its main axis; vertices are doubled where charts meet."""
    a, b, c = (s.pos[s.tri[:, k]] for k in range(3))
    fn = np.cross(b - a, c - a)
    ax = np.argmax(np.abs(fn), axis=1)
    chart = ax * 2 + (fn[np.arange(len(fn)), ax] >= 0)
    # let small islands join their neighbours: fewer seams, fewer vertices
    from scipy.sparse import coo_matrix
    n = len(s.pos)
    for _ in range(3):
        votes = np.stack([np.bincount(s.tri.ravel(), np.repeat(chart == k, 3).astype(float), n)[s.tri].sum(1) for k in range(6)], 1)
        face = np.abs(fn) / (np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12)
        votes *= np.repeat(face, 2, 1) > 0.42
        votes[np.arange(len(chart)), chart] += 1.5
        # never the far side of the box
        votes *= np.stack([fn[:, k // 2] * (1 if k % 2 else -1) > 0 for k in range(6)], 1)
        chart = np.where(votes.max(1) > 0, votes.argmax(1), chart)
    uniq, inv = np.unique(s.tri.astype(np.int64) * 6 + chart[:, None], return_inverse=True)
    vi = uniq // 6
    return Section(s.material, s.pos[vi], s.nrm[vi], s.col[vi], inv.reshape(-1, 3).astype(np.int32)), (uniq % 6).astype(np.uint8)


def unwrap(s: Section) -> Section:
    q, chart = split_charts(s)
    q.uv = box_uv(q.pos, chart, long_axis(s), UV_SCALE[s.material])
    return q


def tidy(tri, n):
    """Triangles in neighbour order, so that indices point a short way back."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import reverse_cuthill_mckee
    m = len(tri)
    inc = coo_matrix((np.ones(m * 3, np.int32), (np.repeat(np.arange(m), 3), tri.ravel())), (m, n)).tocsr()
    adj = (inc @ inc.T).tocsr()
    adj.data[:] = adj.data >= 2
    adj.eliminate_zeros()
    return tri[reverse_cuthill_mckee(adj, symmetric_mode=True)]


def pack(s: Section) -> Packed:
    long = long_axis(s)
    s, chart = split_charts(s)
    t = s.tri[(s.tri[:, 0] != s.tri[:, 1]) & (s.tri[:, 1] != s.tri[:, 2]) & (s.tri[:, 0] != s.tri[:, 2])]
    t = tidy(t, len(s.pos))
    used, first = np.unique(t.ravel(), return_index=True)
    order = used[np.argsort(first)]
    back = np.full(len(s.pos), -1)
    back[order] = np.arange(len(order))
    t = back[t]
    pos, nrm, col = s.pos[order], s.nrm[order], s.col[order]
    if len(pos) >= 60_000 or len(t) > 20_000:
        raise ValueError(f"{s.material}: {len(pos)} vertices, {len(t)} triangles is over the EditableMesh limit")
    lo, hi = pos.min(0), pos.max(0)
    size = np.maximum(hi - lo, 1e-3)
    tint = np.maximum(np.percentile(col, 99, axis=0), 0.02)
    return Packed(s.material, (lo + hi) / 2, size, tint, np.round((pos - lo) / size * 4095).astype("<u2"), oct_encode(nrm), chart[order],
                  np.round(np.clip(col / tint, 0, 1) * 255).astype(np.uint8), t.astype("<u2"), long, UV_SCALE[s.material])
