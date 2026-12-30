"""Small building kit: parts in a local frame, muted palette, deterministic variation."""
from __future__ import annotations

import math
import random

from .rbxlx import CF, Inst, cf, look_at

TAR, OLDWOOD, GREYWOOD, WARMWOOD, PALEWOOD = (46, 41, 38), (76, 64, 54), (108, 101, 92), (100, 79, 60), (134, 118, 96)
SNOW, IRON, RUST, BONE, ROPE = (206, 213, 223), (66, 67, 72), (98, 69, 53), (172, 163, 144), (124, 110, 87)
STONE, DARKSTONE, BASALT, TURF = (98, 100, 104), (70, 73, 79), (55, 58, 64), (76, 73, 54)
RED, OCHRE, BLUE, SAIL = (92, 45, 39), (124, 98, 58), (60, 74, 86), (142, 134, 118)
ICE, DEEPICE, RUNE = (158, 184, 197), (118, 152, 172), (126, 58, 44)


def add(a, b, k=1.0):
    return tuple(a[i] + b[i] * k for i in range(3))


def sub(a, b):
    return tuple(a[i] - b[i] for i in range(3))


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def length(v):
    return math.sqrt(sum(c * c for c in v))


def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


class Kit:
    """Adds parts to one Model. `base` is the model's own frame."""

    def __init__(self, parent: Inst, name: str, base: CF, seed: int, cls="Model"):
        self.model = parent.add(Inst(cls, name))
        self.base = base
        self.rng = random.Random(seed)

    def sub(self, name, at, bounds=None, lift=None):
        """A Model of its own inside this one. `bounds` gives it an invisible PrimaryPart of that
        size standing on the frame's origin (or centred `lift` studs up), so a mesh can take its place."""
        k = Kit(self.model, name, self.base * at, self.rng.randrange(1 << 30))
        if bounds:
            k.bounds(bounds, cf(0, bounds[1] / 2 if lift is None else lift, 0))
        return k

    def bounds(self, size, at):
        b = self.part("Bounds", size, at, (120, 120, 120), "SmoothPlastic", shadow=False, alpha=1.0, vary=0)
        self.model["PrimaryPart"] = b
        return b

    def r(self, a, b):
        return self.rng.uniform(a, b)

    def tint(self, color, amount=8):
        d = self.rng.gauss(0, amount * 0.55)
        w = self.rng.gauss(0, amount * 0.16)
        return tuple(max(8, min(246, round(c + d + s * w))) for c, s in zip(color, (1, 0, -1)))

    def part(self, name, size, at, color, material="Wood", kind="Block", solid=False, shadow=None, alpha=0.0, vary=8, **props) -> Inst:
        s = sorted(size)
        if shadow is None:
            shadow = s[1] >= 0.42 and s[2] >= 1.5 and alpha == 0
        cls = {"Wedge": "WedgePart", "Corner": "CornerWedgePart"}.get(kind, "Part")
        p = Inst(cls, name, Anchored=True, Size=tuple(max(0.05, v) for v in size), CFrame=self.base * at,
                 Color=self.tint(color, vary) if vary else color, Material=material, CanCollide=solid, CanTouch=False,
                 CanQuery=solid, CastShadow=shadow, TopSurface="Smooth", BottomSurface="Smooth")
        if kind in ("Cylinder", "Ball"):
            p["Shape"] = kind
        if alpha:
            p["Transparency"] = alpha
        for k, v in props.items():
            p[k] = v
        self.model.add(p)
        return p

    def bar(self, name, a, b, w, h, color, material="Wood", kind="Block", up=(0, 1, 0), extra=0.0, roll=0.0, **kw):
        """Block (w wide, h high) or round pole (w thick) from local point a to b."""
        n = length(sub(b, a))
        if n < 1e-3:
            return None
        c = look_at(lerp(a, b, 0.5), b, up)
        if roll:
            c = c * cf(rz=roll)
        if kind == "Cylinder":
            return self.part(name, (n + extra, w, w), c * cf(ry=90), color, material, kind, **kw)
        return self.part(name, (w, h, n + extra), c, color, material, kind, **kw)

    def chain(self, name, pts, w0, w1, color, material="Wood", kind="Cylinder", **kw):
        """Tapering line of bars through points."""
        n = len(pts) - 1
        for i in range(n):
            w = w0 + (w1 - w0) * (i + 0.5) / n
            self.bar(name, pts[i], pts[i + 1], w, w, color, material, kind, extra=w * 0.25, **kw)

    def rope(self, a, b, sag=0.8, n=5, w=0.09, color=ROPE):
        pts = [add(lerp(a, b, i / n), (0, -sag * 4 * (i / n) * (1 - i / n), 0)) for i in range(n + 1)]
        self.chain("Rope", pts, w, w, color, "Fabric")
        return pts

    def hull(self, size, at, name="Collider"):
        """Invisible, simple collision."""
        return self.part(name, size, at, (120, 120, 120), "SmoothPlastic", solid=True, shadow=False, alpha=1.0, vary=0)

    def spike(self, name, size, at, color, material="Ice", **kw):
        """Four-sided-ish point, pointing down in its own frame (icicle, tooth, claw)."""
        return self.part(name, size, at * cf(rx=180), color, material, "Corner", **kw)

    def drift(self, at, r, n=3):
        """Soft humps of snow: spheres sunk so deep that only a low cap shows."""
        for i in range(n):
            q = r * self.r(0.8, 1.2) * (1 if i == 0 else 0.7)
            self.part("Snow", (q * 2.6,) * 3, at * cf(self.r(-0.7, 0.7) * r * min(i, 1), -q * 1.3 + q * self.r(0.22, 0.4), self.r(-0.7, 0.7) * r * min(i, 1)), SNOW, "Snow", "Ball", shadow=False, vary=4)

    def rock(self, at, size, color=STONE, material="Rock", snow=True, solid=True, bits=4):
        """A broken heap: sunk pieces of unlike size, leaning on each other."""
        w, h, d = size
        if w > 1.6:
            self = self.sub("Rock", at * cf(ry=self.r(0, 360)), size, h * 0.28)
            at = CF()
        for i in range(bits):
            f = 0.62 if i == 0 else self.r(0.2, 0.46)
            a, far = i * 2.4 + self.r(-0.5, 0.5), 0 if i == 0 else self.r(0.3, 0.5)
            s = (w * f * self.r(0.85, 1.2), h * f * self.r(0.9, 1.4), d * f * self.r(0.7, 1.1))
            c = at * cf(math.cos(a) * far * w, s[1] * self.r(0.0, 0.18), math.sin(a) * far * d, self.r(-34, 34), self.r(0, 180), self.r(-34, 34))
            self.part("Rock", s, c, color, material, solid=solid and i == 0, shadow=w > 1.6, vary=12)
            if i < 1:  # a second slab through the first breaks its flat faces
                self.part("Rock", (s[0] * 0.8, s[1] * 0.85, s[2] * 0.9), c * cf(0, 0, 0, self.r(25, 45), self.r(20, 60), self.r(20, 40)), color, material, shadow=w > 1.6, vary=12)
        if snow and w > 1.6:
            self.drift(at * cf(0, h * 0.34, 0), w * 0.24, 1)
            self.drift(at * cf(self.r(-0.4, 0.4) * w, 0.1, -d * 0.45), w * 0.34, 1)

    def contact(self, at, r, dark=(24, 24, 28), rings=1, strength=0.16):
        """Fake ambient occlusion: stacked faint dark discs, soft at the rim."""
        for i in range(rings):
            self.part("Contact", (0.06, r * 2 * (1 - i * 0.3), r * 2 * (1 - i * 0.3)), at * cf(0, 0.08 + i * 0.035, 0, rz=90), dark,
                      "SmoothPlastic", "Cylinder", alpha=1 - strength, vary=0, shadow=False)

    def attach(self, part, name, at=None):
        return part.add(Inst("Attachment", name, CFrame=at or CF()))


def flame(host: Inst, size=5.0, heat=8.0, light=2.2, reach=22.0, shadows=False, smoke=True):
    """Fire, sparks, smoke and a warm light on one part."""
    host.add(Inst("Fire", "Flame", Size=size, Heat=heat, Color=(236, 124, 44), SecondaryColor=(120, 44, 24)))
    host.add(Inst("ParticleEmitter", "Sparks", Texture="rbxasset://textures/particles/fire_sparks_main.dds", Rate=size * 1.6, Lifetime=(0.8, 2.0),
                  Speed=(3, 7), SpreadAngle=(24, 24), Size=[(0, 0.22), (1, 0)], LightEmission=1.0, Color=(255, 160, 80), Drag=1.0,
                  Acceleration=(1.5, 2.0, 0.5), Transparency=[(0, 0), (0.8, 0.2), (1, 1)]))
    if smoke:
        host.add(Inst("ParticleEmitter", "Smoke", Texture="rbxasset://textures/particles/smoke_main.dds", Rate=5, Lifetime=(3, 6), Speed=(3, 5),
                      SpreadAngle=(9, 9), Size=[(0, size * 0.35), (1, size * 1.7)], RotSpeed=(-20, 20), Rotation=(0, 360), Color=(70, 72, 78),
                      Transparency=[(0, 1), (0.15, 0.8), (1, 1)], Acceleration=(1.6, 0.6, 0.6), LightInfluence=1.0))
    p = host.add(Inst("PointLight", "Glow", Color=(255, 158, 84), Brightness=light, Range=reach, Shadows=shadows))
    host.tags.append("Flicker")
    return p
