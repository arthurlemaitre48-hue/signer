"""Lays out the outer shore of Chapter Two. `build()` returns its World folder, `module_source()` its terrain.

Every marker's position is a point on the ground (feet); camera markers are the eye itself.
Anything named WalkDeck is a collider people walk on top of (jetty, bridge, Orm's floor).
"""
from __future__ import annotations

import math
import random

from . import halls_build as B
from . import halls_land as L
from . import world as shore
from .halls_land import height_at, module_source  # noqa: F401
from .lighting import SUN
from .rbxlx import CF, Inst, cf, look_at
from .world_kit import *  # noqa: F403
from .world_kit import add, length, lerp, mix, sub  # noqa: F401
from .world_props import barrel, driftwood, fence, pine, runestone, shorefire, torch
from .world_ships import Hull, oar, ship

HALLS = ("Kaldvik", "Hollowness", "Ternholt")
TALKERS = {"Asgrim": "Kaldvik", "Thyra": "Hollowness", "Orm": "Ternholt", "Aud": None}
PAIRS = [("Row_1A", "Row_1B"), ("Row_2A", "Row_2B"), ("BossCam_A", "BossCam_B"), ("End2_1A", "End2_1B"), ("End2_2A", "End2_2B")]
TALKCAMS = [f"TalkCam_{n}" for n in TALKERS]
CAMERAS = [n for p in PAIRS for n in p] + TALKCAMS
JETTY_Y, BRIDGE_Y = 3.4, 6.9
AX, AZ = L.ARENA
FERRY = cf(9.4, -1.0, -140, 0, 180, 0)
# hall frames: door at local -Z, origin at the middle of the floor
FRAMES = {"Kaldvik": cf(-196, 8.7, 20, 0, -90, 0), "Hollowness": cf(0, 25.5, 206), "Ternholt": cf(190, 34.2, 2, 0, 180, 0)}
STAND = {"Asgrim": (1.0, 0.15, 13.0), "Thyra": (0.6, 0.15, 15.0), "Orm": (1.0, 0.2, 10.0)}
FIELDS = L.FIELDS


class Site:
    def __init__(self):
        self.root = Inst("Folder", "World")
        self.props, self.fires, self.markers, self.lights = (self.root.add(Inst("Folder", n)) for n in ("Props", "Fires", "Markers", "Lights"))
        self.rng = random.Random(9027)
        self.taken: list[tuple[float, float, float]] = []
        self.count = 0

    # placement -----------------------------------------------------------
    def ground(self, x, z, yaw=0.0, sink=0.0, align=0.0) -> CF:
        c = cf(x, height_at(x, z) - sink, z)
        if align:
            gx, gz = ((height_at(x + 2, z) - height_at(x - 2, z)) / 4, (height_at(x, z + 2) - height_at(x, z - 2)) / 4)
            c = c * cf(rx=-math.degrees(math.atan(gz * align)), rz=math.degrees(math.atan(gx * align)))
        return c * cf(ry=yaw)

    def kit(self, name, base=None, seed=None) -> Kit:
        self.count += 1
        return Kit(self.props, name, base or CF(), seed if seed is not None else 3000 + self.count * 11)

    def claim(self, x, z, r):
        self.taken.append((x, z, r))

    def free(self, x, z, r, path=5.0):
        return (float(L.road_distance(x, z)[0]) > path + r * 0.6 and math.hypot(x - AX, z - AZ) > L.ARENA_RADIUS + 2 + r
                and all(math.hypot(x - a, z - b) > r + q for a, b, q in self.taken))

    def marker(self, name, at: CF, size=(1, 1, 1), solid=False, **attrs):
        p = self.markers.add(Inst("Part", name, Anchored=True, CanCollide=solid, CanQuery=solid, CanTouch=False, CastShadow=False, Transparency=1.0, Size=size, CFrame=at))
        p.attrs.update(attrs)

    def camera(self, name, eye, target):
        self.marker(name, look_at(eye, target))

    # the farm ------------------------------------------------------------
    def jetty(self):
        k = self.kit("Jetty")
        z0, z1, z = -97.0, -151.0, -97.0
        while z > z1:
            w = k.r(1.3, 1.8)
            k.part("Plank", (k.r(6.6, 7.4), 0.24, w * 0.95), cf(k.r(-0.2, 0.2), JETTY_Y - 0.12, z - w / 2, k.r(-1, 1), k.r(-1.6, 1.6), k.r(-0.8, 0.8)), mix(GREYWOOD, OLDWOOD, k.r(0, 1)), "WoodPlanks", shadow=True)
            z -= w
        k.hull((7.0, 0.5, z0 - z1), cf(0, JETTY_Y - 0.26, (z0 + z1) / 2), "WalkDeck")
        for x in (-1, 1):
            k.bar("Beam", (x * 2.7, JETTY_Y - 0.55, z0), (x * 2.7, JETTY_Y - 0.55, z1), 0.6, 0.6, TAR, shadow=True)
            last = None
            for i in range(6):
                pz, px, top = z0 - 3 - i * 9.6, x * 3.6, JETTY_Y + (2.9 if i % 2 else 1.4) + k.r(-0.3, 0.3)
                k.bar("Pile", (px + x * 0.3, max(height_at(px, pz) - 1, -20), pz), (px, top, pz), 0.8, 0.8, mix(OLDWOOD, TAR, 0.4), kind="Cylinder", solid=True, shadow=True)
                if last and i not in (4, 5):
                    k.rope(last, (px, top - 0.3, pz), 0.6)
                last = (px, top - 0.3, pz)
        torch(k.sub("Lamp", cf(-2.9, JETTY_Y, -147)), 5.4)
        barrel(k, cf(-2.3, JETTY_Y, -109, 0, 10, 0), 0.9)
        for i in range(4):
            k.part("Coil", (0.2, 1.7 - i * 0.14, 1.7 - i * 0.14), cf(-2.2, JETTY_Y + 0.12 + i * 0.16, -131, rz=90), ROPE, "Fabric", "Cylinder")
        self.claim(0, -97, 8)

        k = self.kit("Boat_Ferry", FERRY)
        ship(k, Hull(28, 3.7, 3.3, 1.2, 1.9), strakes=4, segs=7, wood=mix(WARMWOOD, TAR, 0.3), prow="spiral", stern="spiral", tall=3.2, ribs=6, benches=3, deck=1.25, snow=0, solid=False, carve=False)
        k.hull((4.6, 0.4, 19), cf(0, 1.1, 0))
        for x in (-1, 1):
            k.hull((0.5, 3.4, 20), cf(x * 3.4, 2.2, 0))
        k.part("NameStick", (0.16, 0.16, 2.6), cf(0.6, 2.42, 5.2, 0, 78, 0), PALEWOOD)
        k.rope((3.4, 3.6, -7), (5.8, 5.4, -8), 0.5)

    def farm(self):
        k = self.kit("FieldWalls")
        for f, (x0, z0, x1, z1) in enumerate(FIELDS):
            gap = (x1 if x1 < 0 else x0)  # every field opens on the lane
            for a, b in (((x0, z0), (x1, z0)), ((x0, z1), (x1, z1)), ((x0, z0), (x0, z1)), ((x1, z0), (x1, z1))):
                L_ = math.hypot(b[0] - a[0], b[1] - a[1])
                n = round(L_ / 5.8)
                for i in range(n):
                    p, q = lerp((*a, 0), (*b, 0), i / n), lerp((*a, 0), (*b, 0), (i + 1) / n)
                    m = lerp(p, q, 0.5)
                    if abs(p[0] - gap) < 0.1 and abs(q[0] - gap) < 0.1 and i in (n // 2, n // 2 + (f < 2)):
                        continue
                    ruined = (f, i) in ((1, 6), (2, 3))  # frost heaves a wall down every winter
                    c = look_at((p[0], height_at(p[0], p[1]), p[1]), (q[0], height_at(q[0], q[1]), q[1]))
                    self.wall_piece(k, c, L_ / n, 1.0 if ruined else 2.6 + k.r(-0.2, 0.2))
                    self.claim(m[0], m[1], 2)
        k = self.kit("Furrows")
        for x0, z0, x1, z1 in FIELDS:
            for i in range(9):
                x = x0 + 4 + i * (x1 - x0 - 8) / 8
                for j in range(2):
                    a, b = z0 + 2.5 + j * (z1 - z0 - 5) / 2, z0 + 2.5 + (j + 1) * (z1 - z0 - 5) / 2
                    k.bar("Furrow", (x + k.r(-0.2, 0.2), height_at(x, a) - 0.2, a), (x, height_at(x, b) - 0.2, b), 1.9, 0.8, mix((74, 66, 58), (88, 80, 68), k.r(0, 1)), "Ground", extra=0.4, roll=k.r(-8, 8), shadow=False)
            x, z = x0 + (6 if x0 < 0 else 30), z0 + 5  # stones carried off the field, by hand
            for q in range(9):
                a, r = q * 2.4, 0.5 + 0.25 * q
                s = k.r(1.0, 1.8)
                k.part("FieldStone", (s, s * 0.7, s * 0.85), cf(x + math.cos(a) * r, height_at(x, z) + max(0.1, 1.3 - r * 0.5), z + math.sin(a) * r, k.r(-20, 20), k.r(0, 180), k.r(-20, 20)), mix(STONE, DARKSTONE, k.r(0, 1)), "Slate", shadow=True)
        # the gate. Somebody finished it, once.
        y = height_at(0, -90)
        k = self.kit("AudsGate", cf(0, y, -90))
        for x in (-1, 1):
            k.bar("GatePost", (x * 5.2, -1.4, 0), (x * 5.2, 6.4, 0), 1.05, 1.05, OLDWOOD, solid=True, shadow=True)
            k.part("PostCap", (1.4, 0.35, 1.4), cf(x * 5.2, 6.5, 0), PALEWOOD, "Wood", shadow=True)
            B.dry_wall(k, (x * 6.0, -0.5, 0), (x * 11.6, -0.5, 1.0), 3.2, 1.8, 3, 2.0)
        g = k.sub("GateLeaf", cf(-4.7, 0, 0.1, 0, -70, 0))
        for i in range(4):
            g.part("GateRail", (8.8, 0.42, 0.26), cf(4.5, 1.1 + i * 1.1, 0), mix(WARMWOOD, PALEWOOD, 0.35), "Wood", shadow=True)
        for x in (0.3, 4.5, 8.7):
            g.part("GateStile", (0.42, 4.3, 0.34), cf(x, 2.7, 0.05), mix(WARMWOOD, PALEWOOD, 0.2), "Wood", shadow=True)
        g.bar("GateBrace", (0.3, 1.0, -0.2), (8.7, 4.5, -0.2), 0.3, 0.46, mix(WARMWOOD, PALEWOOD, 0.3), shadow=True)
        for h in (1.4, 4.1):
            g.part("Hinge", (1.9, 0.3, 0.12), cf(0.7, h, -0.24), IRON, "Metal")
        # Aud's own house, byre-end to the wind
        h = self.kit("House_Aud", self.ground(-28, 8, 142, 0.1))
        B.turf_hut(h, 12, 15, 4.8, 4.6, lit=True)
        self.claim(-28, 8, 13)
        k = self.kit("MendingPlace", self.ground(-14, -3, 20, 0))
        for i in range(6):
            k.bar("Stake", (i * 0.55, 0.3 + (i % 2) * 0.4, -2.4), (i * 0.55 + 0.2, 0.3 + (i % 2) * 0.4, 2.6 + k.r(-0.4, 0.4)), 0.42, 0.42, mix(GREYWOOD, PALEWOOD, k.r(0, 1)), kind="Cylinder", shadow=True)
        self.claim(-14, -3, 4)

    def wall_piece(self, k, c, n, h):
        """One stretch of field wall: two courses and a few cap stones."""
        rows = 2 if h > 1.5 else 1
        for r in range(rows):
            m = 3 if r == 0 else 2
            for q in range(m):
                s = n / m * k.r(0.85, 1.35)
                k.part("WallStone", (k.r(1.2, 1.9) - r * 0.2, h / rows * k.r(0.75, 1.3), s), c * cf(k.r(-0.2, 0.2), (r + 0.42) * h / rows, -(q + 0.5 + k.r(-0.12, 0.12)) * n / m, k.r(-14, 14), k.r(-15, 15), k.r(-16, 16)),
                       mix(STONE, k.rng.choice((DARKSTONE, (98, 92, 82), BASALT)), k.r(0, 1)), k.rng.choice(("Slate", "Rock", "Granite")), k.rng.choice(("Block", "Wedge")) if r else "Block", shadow=True, vary=13)
        if rows == 2 and k.rng.random() < 0.35:
            k.part("Snow", (k.r(0.8, 1.2), 0.3, n * k.r(0.4, 0.9)), c * cf(0, h * 1.03, -n / 2, 0, k.r(-6, 6), 0), SNOW, "Snow", shadow=False, vary=4)
        if rows == 2:
            k.hull((1.7, 3.2, n), c * cf(0, 1.5, -n / 2))

    # gates ---------------------------------------------------------------
    def gate(self, hall, at: CF, opening, wing, color, wood, high=11.0, foot=None):
        """Timber gate across a road. Local -Z is the side a visitor comes from."""
        k = self.kit(f"HallGate_{hall}", at)
        half = opening / 2
        for x in (-1, 1):
            k.part("GatePost", (1.5, high + 2, 1.5), cf(x * (half + 0.7), high / 2 - 1, 0), wood, "Wood", solid=True, shadow=True)
            for y in (3, 6.5, high - 1):
                k.part("PostBand", (1.7, 0.5, 1.7), cf(x * (half + 0.7), y, 0), color, "Wood", shadow=False)
            leaf = k.part("LeafL" if x < 0 else "LeafR", (half - 0.06, high - 2.2, 0.5), cf(x * half / 2, (high - 2.2) / 2 + 0.2, 0), mix(wood, WARMWOOD, 0.4), "WoodPlanks", shadow=True, vary=3)
            leaf.add(Inst("Attachment", "Hinge", CFrame=cf(x * half / 2, 0, 0)))
            for y in (1.6, high - 3.6):
                leaf.add(Inst("Part", "LeafBand", Anchored=True, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False, Size=(half * 0.9, 0.5, 0.66), Color=IRON, Material="CorrodedMetal",
                              CFrame=k.base * cf(x * half / 2, y, 0)))
            leaf.add(Inst("Part", "LeafBrace", Anchored=True, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False, Size=(0.5, (high - 4) * 1.08, 0.7), Color=mix(wood, color, 0.6), Material="Wood",
                          CFrame=k.base * cf(x * half / 2, high / 2 - 0.9, 0) * cf(rz=x * 22)))
            n = max(1, round(wing / 1.5))  # palisade out to the rock
            for i in range(n):
                px = x * (half + 1.6 + (i + 0.5) * wing / n)
                w = k.base.point((px, 0, 0))
                base = (foot if foot is not None else height_at(w[0], w[2])) - k.base.p[1]
                if base > high - 1:
                    break
                top = max(base + 5, high - 1.5 + k.r(-0.7, 0.7) - i * 0.12)
                k.bar("Pale", (px, base - 1.4, 0), (px + k.r(-0.1, 0.1), top, k.r(-0.2, 0.2)), 1.35, 1.35, mix(wood, TAR, k.r(0, 0.5)), kind="Cylinder", shadow=True)
                k.spike("PaleTip", (1.0, 1.4, 1.0), cf(px, top + 0.6, 0, 180, k.r(0, 90), 0), wood, "Wood", shadow=False)
            k.hull((wing + 1.5, high + 14, 1.4), cf(x * (half + 0.8 + wing / 2), high / 2, 0))
        k.part("Lintel", (opening + 4.4, 1.2, 1.7), cf(0, high - 0.6, 0), wood, "Wood", shadow=True)
        for x in (-1, 1):
            k.bar("GateRoof", (x * (half + 2.4), high + 0.2, 0), (0, high + 3.4, 0), 3.4, 0.4, mix(wood, color, 0.25), "WoodPlanks", shadow=True)
        B.cloth(k, cf(0, high - 1.3, -0.95), opening * 0.7, 2.2, (color, mix(color, TAR, 0.3)), 5, hem=False)
        self.marker(f"Gate_{hall}", at * cf(0, high / 2, 0), (opening + 0.4, high + 12, 1.8), solid=True)
        p = at.p
        self.claim(p[0], p[2], 9)
        return k

    # Kaldvik -------------------------------------------------------------
    def kaldvik(self):
        B.kaldvik_hall(self.kit("Hall_Kaldvik", FRAMES["Kaldvik"]))
        self.claim(-196, 20, 33)
        for i, x in enumerate((-206, -186, -166, -146)):  # four sheds, one measure, one line
            B.seed_shed(self.kit(f"SeedShed_{i + 1}", cf(x, 7.6, -34, 0, 180, 0)))
            self.claim(x, -34, 9)
        B.byre(self.kit("OxByre", cf(-168, 8.8, 60)))
        self.claim(-168, 60, 20)
        # bridge over the inlet: the short road
        k = self.kit("Bridge", cf(0, BRIDGE_Y, -20))
        x0, x1 = -57.0, -108.0
        x = x0
        while x > x1:
            w = k.r(1.4, 1.9)
            k.part("Plank", (w * 0.95, 0.28, k.r(8.6, 9.2)), cf(x - w / 2, -0.14, 0, k.r(-0.5, 0.5), k.r(-1, 1), 0), mix(OLDWOOD, GREYWOOD, k.r(0, 1)), "WoodPlanks", shadow=True)
            x -= w
        k.hull((x0 - x1, 0.6, 8.8), cf((x0 + x1) / 2, -0.3, 0), "WalkDeck")
        for z in (-1, 1):
            k.bar("Beam", (x0, -0.75, z * 3.4), (x1, -0.75, z * 3.4), 0.9, 1.0, TAR, shadow=True)
            k.bar("HandRail", (-71, 3.3, z * 4.3), (x1 + 2, 3.3, z * 4.3), 0.4, 0.4, OLDWOOD, shadow=True)
            k.hull((36, 4, 0.6), cf(-89, 2, z * 4.4))
            for i in range(6):
                px = -72 - i * 6.4
                g = max(height_at(px, -20 + z * 5) - BRIDGE_Y - 1, -22)
                k.bar("Pier", (px, g, z * 5.6), (px, 3.7, z * 4.3), 0.9, 0.9, mix(OLDWOOD, TAR, 0.4), kind="Cylinder", shadow=True)
                if z > 0:
                    k.bar("PierBrace", (px, -1.2, -4.4), (px, max(g, -6.5), 5.0), 0.4, 0.5, OLDWOOD)
        self.gate("Kaldvik", cf(-71, BRIDGE_Y, -20, 0, 90, 0), 7.4, 3.5, B.OXBLOOD, OLDWOOD, 11.0, foot=-3)
        k = self.kit("KaldvikFences")
        for a, b in (((-122, -22), (-134, -8)), ((-128, 40), (-140, 62))):
            fence(k, (a[0], 0, a[1]), (b[0], 0, b[1]), height_at)
        for i in range(5):  # sowing dates: a row of equal posts, notched
            x, z = -128 - i * 5.5, 0 + i * 7.2
            c = self.ground(x - 5, z + 9, 30, 0)
            k.part("DatePost", (0.8, 6.6, 0.8), c * cf(0, 2.6, 0), OLDWOOD, "Wood", shadow=True)
            k.part("PostBand", (0.95, 0.6, 0.95), c * cf(0, 5.2, 0), B.OXBLOOD, "Wood")
            for q in range(i + 2):
                k.part("Notch", (0.5, 0.1, 0.06), c * cf(0, 2.0 + q * 0.4, -0.42), PALEWOOD, "SmoothPlastic")
        k = self.kit("Sledge", self.ground(-172, -14, 64, -0.1))
        for x in (-1, 1):
            k.chain("Runner", [(x * 1.4, 0.2, 4), (x * 1.4, 0.2, -3), (x * 1.4, 0.9, -4.4), (x * 1.4, 2.0, -4.9)], 0.35, 0.3, GREYWOOD, kind="Block", shadow=True)
        k.part("SledgeBed", (3.4, 0.3, 7), cf(0, 1.0, 0), WARMWOOD, "WoodPlanks", shadow=True)
        for i in range(5):
            B.sack(k, cf(-0.8 + (i % 2) * 1.6, 1.1, -2.4 + (i // 2) * 2.1, 0, i * 30, 0), 0.9, mix(B.SACK, B.LINEN, 0.2))
        k.hull((3.4, 3, 7.4), cf(0, 1.5, 0))
        self.claim(-172, -14, 6)

    # Hollowness ----------------------------------------------------------
    def hollowness(self):
        B.hollowness_hall(self.kit("Hall_Hollowness", FRAMES["Hollowness"]))
        self.claim(0, 206, 27)
        for i, (x, z, yaw, lit) in enumerate(((-40, 200, -58, False), (40, 192, 52, True))):
            B.turf_hut(self.kit(f"TurfHut_{i + 1}", self.ground(x, z, yaw, 0.1)), lit=lit)
            self.claim(x, z, 11)
        k = self.kit("Washing")
        for pts in (((-27, 172), (-17, 181)), ((16, 172), (28, 177), (38, 173)), ((-35, 184), (-24, 186))):
            B.washing(k, pts, height_at)
            for x, z in pts:
                self.claim(x, z, 3)
        k = self.kit("LyeTub", self.ground(-15, 171, 0, 0.1))
        k.part("Tub", (1.9, 3.6, 3.6), cf(0, 0.95, 0, rz=90), WARMWOOD, "WoodPlanks", "Cylinder", solid=True, shadow=True)
        k.part("Water", (0.06, 3.3, 3.3), cf(0, 1.93, 0, rz=90), (150, 156, 152), "Glass", "Cylinder", alpha=0.25, vary=0, Reflectance=0.1)
        k.part("Linen", (1.6, 0.1, 2.4), cf(1.5, 1.6, 0.4, 0, 14, -52), B.LINEN, "Fabric")
        p = k.part("Steam", (2, 0.3, 2), cf(0, 2.2, 0), (200, 200, 200), "SmoothPlastic", alpha=1.0, vary=0, shadow=False)
        B.chimney(p, 0.35, 3)
        self.claim(-15, 171, 4)
        self.gate("Hollowness", cf(16, height_at(16, 80), 80, 0, 180, 0), 8.0, 13, B.YOLK, GREYWOOD, 10.5)
        # The iron stand on the headland. The basket has gone indoors with the fire in it.
        k = self.kit("Beacon", self.ground(-62, 116, 14, 0.1))
        B.dry_wall(k, (-3.4, -0.6, -3.4), (3.4, -0.6, -3.4), 2.0, 2.0, 2, 2.2)
        B.dry_wall(k, (3.4, -0.6, 3.4), (-3.4, -0.6, 3.4), 2.0, 2.0, 2, 2.2)
        for a in range(3):
            c = cf(ry=a * 120 + 20)
            k.bar("StandLeg", c.point((0, -0.8, -3.4)), c.point((0, 13.5, -1.1)), 0.42, 0.42, IRON, "CorrodedMetal", "Cylinder", shadow=True, solid=True)
            k.bar("StandLeg", c.point((0, 13.5, -1.1)), c.point((0, 15.6, -2.0)), 0.34, 0.34, IRON, "CorrodedMetal", "Cylinder", shadow=True)
            d = cf(ry=a * 120 + 140)
            for y, r in ((4.6, 2.55), (9.4, 1.8)):
                k.bar("StandTie", c.point((0, y, -r)), d.point((0, y, -r)), 0.26, 0.26, IRON, "CorrodedMetal", "Cylinder", shadow=True)
        ring = [cf(ry=a * 45).point((0, 13.6, -1.35)) for a in range(9)]
        k.chain("StandRing", ring, 0.3, 0.3, RUST, "CorrodedMetal", shadow=True)  # empty: sky shows through it
        k.bar("Chain", ring[2], add(ring[2], (0.1, -5.2, 0)), 0.14, 0.14, RUST, "CorrodedMetal")
        k.part("Ash", (0.2, 4.0, 4.0), cf(0, 0.12, 0, rz=90), (40, 38, 38), "Ground", "Cylinder")
        self.claim(-62, 116, 8)
        k = self.kit("Drag", CF())  # two lines through the snow where something heavy was dragged to the hall
        for p in L.road("beacon")[10:-6:5]:
            for s in (-1, 1):
                c = self.ground(p[0] + s * 1.1, p[1], self.rng.uniform(-20, 60), -0.03, 1)
                k.part("Rut", (0.5, 0.06, 3.4), c, (62, 58, 56), "Mud", shadow=False)

    # Ternholt ------------------------------------------------------------
    def ternholt(self):
        at = FRAMES["Ternholt"]
        foot = lambda c: lambda x, z: height_at(c.point((x, 0, z))[0], c.point((x, 0, z))[2]) - c.p[1]
        B.ternholt_hall(self.kit("Hall_Ternholt", at), foot(at))
        self.claim(190, 2, 24)
        houses = ((139, 34, 62, 5.0, 9, 11, 8.0, 11.0, True), (152, 52, 20, 4.6, 8.5, 10, 9.5, 12.0, False), (174, 57, -8, 5.4, 9, 12, 7.0, 10.5, True),
                  (142, -19, 118, 5.6, 8, 10, 8.4, 12.5, True), (216, 34, -72, 4.2, 9, 11, 8.0, 11.0, False), (127, 20, 74, 9.0, 7.5, 9, 7.0, 10.0, False))
        for i, (x, z, yaw, up, w, d, wall, rise, lit) in enumerate(houses):
            c = cf(x, L.TABLE_Y + up - (6 if i == 5 else 0), z, 0, yaw, 0)
            B.stilt_house(self.kit(f"StiltHouse_{i + 1}", c), foot(c), w, d, wall, rise, lit)
            self.claim(x, z, 8.5)
        for i, (x, z, yaw, w) in enumerate(((176, 30, 14, 11), (146, 12, 80, 9), (198, 34, 40, 9))):
            B.drying_rack(self.kit(f"DryingRack_{i + 1}", self.ground(x, z, yaw, 0.1)), w)
            self.claim(x, z, 6)
        # steps up the short road: driftwood treads pinned to the rock
        k = self.kit("Steps")
        p = L.road("tern_short")
        run = [q for q in p if 95 < q[0] < 139]
        n = 26
        for i in range(n):
            x, z, _ = run[int(i * (len(run) - 1) / (n - 1))]
            c = cf(x, height_at(x, z) + 0.04, z, 0, 90 - 15, 0)
            k.part("Tread", (k.r(7.0, 8.0), 0.3, 1.0), c * cf(k.r(-0.2, 0.2), 0, 0, 0, k.r(-3, 3), k.r(-1, 1)), mix(B.SILVER, GREYWOOD, k.r(0, 1)), "WoodPlanks", shadow=True)
            if i % 5 == 0:
                for s in (-1, 1):
                    k.bar("StepPost", c.point((s * 4.3, -1.5, 0)), c.point((s * 4.3, 3.6, 0)), 0.4, 0.4, GREYWOOD, kind="Cylinder", shadow=True)
        for s in (-1, 1):
            last = None
            for i in range(0, n, 5):
                x, z, _ = run[int(i * (len(run) - 1) / (n - 1))]
                q = cf(x, height_at(x, z), z, 0, 75, 0).point((s * 4.3, 3.4, 0))
                if last:
                    k.rope(last, q, 0.5, 4, 0.14)
                last = q
        self.gate("Ternholt", cf(92, height_at(92, -14), -14, 0, -90, 0), 8.0, 13, B.SEA_BLUE, B.SILVER, 11.0)
        # and down to the beach, where nobody is shown
        k = self.kit("BeachSteps")
        for i, q in enumerate(L.road("beach")[12:-8:2]):
            k.part("Tread", (k.r(4.6, 5.8), 0.26, 0.9), cf(q[0], height_at(q[0], q[1]) + 0.03, q[1], 0, k.r(-14, 14) + (-30 if q[1] < -34 else 0), 0), mix(GREYWOOD, TAR, k.r(0, 0.6)), "WoodPlanks", shadow=True)
        self.rim()

    def rim(self):
        """Rope along the edge of the table, and an unseen wall with it: nobody falls into the shelf below."""
        k = self.kit("RockEdge")
        for a, b in (((141, -8), (141, -20)), ((158, -14), (172, -20)), ((172, -20), (180, -20)), ((200, -20), (212, -6)), ((212, -6), (220, 12))):
            n = max(1, round(math.hypot(b[0] - a[0], b[1] - a[1]) / 5))
            last = None
            for i in range(n + 1):
                x, z, _ = lerp((*a, 0), (*b, 0), i / n)
                t = (x, height_at(x, z) + 3.4, z)
                k.bar("EdgePost", (x, t[1] - 5, z), t, 0.42, 0.42, GREYWOOD, kind="Cylinder", shadow=True)
                if last:
                    k.rope(last, t, 0.4, 3, 0.13)
                    k.hull((0.8, 14, length(sub(t, last)) + 0.6), look_at(lerp((last[0], L.TABLE_Y + 4, last[2]), (t[0], L.TABLE_Y + 4, t[2]), 0.5), (t[0], L.TABLE_Y + 4, t[2])))
                last = t

    def beach(self):
        gy = height_at(178, -76)
        # the canvas gate: a sewn sail between two wreck masts
        k = self.kit("CanvasGate", cf(178, gy, -76, 0, 0, 0))
        for x in (-1, 1):
            k.bar("Mast", (x * 7.4, -2, 0), (x * 6.6, 17, 0.4), 1.0, 0.8, GREYWOOD, kind="Cylinder", solid=True, shadow=True)
            leaf = k.part("LeafL" if x < 0 else "LeafR", (6.9, 13.4, 0.16), cf(x * 3.4, 5.4, 0.1, 0, x * 3, 0), SAIL, "Fabric", shadow=True, vary=3)
            leaf.add(Inst("Attachment", "Hinge", CFrame=cf(x * 3.4, 0, 0)))
            for i in range(5):  # stitches as long as a hand
                leaf.add(Inst("Part", "Stitch", Anchored=True, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False, Size=(0.9, 0.1, 0.24), Color=(70, 58, 46), Material="Fabric",
                              CFrame=k.base * cf(x * 3.4, 6.2, 0.1, 0, x * 3, 0) * cf(-x * 3.0, -4.8 + i * 2.3, 0, 0, 0, 24 * (-1) ** i)))
            for q, (px, py, w, h) in enumerate(((1.6, 8.6, 2.2, 1.7), (-1.4, 3.0, 2.8, 2.0), (-0.6, 10.2, 1.5, 1.4))):  # patched with whatever there was
                leaf.add(Inst("Part", "Patch", Anchored=True, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False, Size=(w, h, 0.22), Color=((118, 108, 92), (128, 114, 86), (104, 100, 94))[q], Material="Fabric",
                              CFrame=k.base * cf(x * 3.4, 0, 0.1, 0, x * 3, 0) * cf(px * x, py, 0, 0, 0, (q - 1) * 7)))
            for y in (3.4, 7.6):
                leaf.add(Inst("Part", "Seam", Anchored=True, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False, Size=(6.8, 0.14, 0.22), Color=mix(SAIL, TAR, 0.35), Material="Fabric",
                              CFrame=k.base * cf(x * 3.4, y, 0.1, 0, x * 3, 0)))
        k.bar("Yard", (-8.6, 12.4, 0.1), (8.6, 12.7, 0.1), 0.6, 0.6, GREYWOOD, kind="Cylinder", shadow=True)
        self.marker("BossGate", cf(178, gy + 7, -76, 0, 180, 0), (15.0, 26, 2))
        # nobody walks or drops in any other way
        k = self.kit("ArenaEdge", cf(AX, 0, AZ))
        for i in range(48):
            a = (i + 0.5) * 7.5
            if abs(a - 90) < 9:
                continue
            k.hull((8, 52, 7.4), cf(ry=-a) * cf(L.ARENA_RADIUS + 7.6, L.ARENA_Y + 22, 0))
        for x in (-1, 1):
            k.hull((3.4, 52, 6), cf(x * 9.0, L.ARENA_Y + 22, 44.6))
        # nineteen sticks at the tide line, one for each man found; nobody has written on them
        k = self.kit("Nineteen", cf(AX, L.ARENA_Y, AZ))
        for i in range(19):
            a = -152 + i * 6.9
            c = cf(ry=-a) * cf(L.ARENA_RADIUS - 1.6 + k.r(-0.5, 0.5), 0, 0, 0, k.r(0, 90), 0)
            h = k.r(4.4, 6.6)
            k.bar("Marker", c.point((0, -1, 0)), c.point((k.r(-0.4, 0.4), h, k.r(-0.4, 0.4))), 0.42, 0.36, GREYWOOD, shadow=True)
            if i == 13:  # red socks
                k.part("RedThread", (0.6, 0.5, 0.6), c * cf(0, h - 0.9, 0), (150, 38, 34), "Fabric")
            elif i % 4 == 0:
                k.part("Tie", (0.55, 0.3, 0.55), c * cf(0, h - 0.8, 0), SAIL, "Fabric")
        k = self.kit("ArenaFloor", cf(AX, L.ARENA_Y, AZ))
        for i in range(26):
            a, r = k.r(0, 360), k.r(10, L.ARENA_RADIUS)
            s = k.r(0.5, 1.2)
            c = cf(ry=a) * cf(r, 0.0, 0, 0, k.r(0, 180), 0)
            if i % 3:
                k.part("Stone", (s * 1.4, s * 0.35, s), c, mix(STONE, BASALT, k.r(0, 1)), "Slate", shadow=False, vary=12)
            else:
                k.part("SpiltGrain", (0.08, s * 3.4, s * 3.4), c * cf(0, 0.03, 0, rz=90), (124, 104, 66), "Sand", "Cylinder", shadow=False)
        for x, z, yaw in ((206, -92, -30),):
            B.drying_rack(self.kit("CanvasRack", self.ground(x, z, yaw, 0.1)), 8)
        # what the sea gave back of the Heron: a torn side and her keel, off the beach
        k = self.kit("Wreck_Heron", cf(203, 0.5, -191, 0, 64, 0) * cf(rx=24, rz=-14))
        ship(k, Hull(52, 6.0, 6.6, 2.2, 3.6), strakes=5, segs=8, wood=mix(OLDWOOD, TAR, 0.3), prow="spiral", stern=None, tall=9, damage=0.22, gone=(0.05, 0.75), ribs=9, snow=0.0, solid=False, head_scale=1.4, carve=False)

    def edge(self):
        """Unseen walls round the land sides of the map: steep rock alone does not stop a climber."""
        k = self.kit("MapEdge")
        for i in (-1, 0, 1):
            for x in (-1, 1):
                k.hull((1.2, 190, 168), cf(x * 248, 62, i * 165))
            k.hull((168, 190, 1.2), cf(i * 165, 62, 248))

    # everything grown, washed up or left ---------------------------------
    def way(self):
        for x, z in ((-52, -13), (22, 22), (76, -10), (-108, 72), (132, 70), (62, 78), (150, -28)):
            torch(self.kit("Torch", self.ground(x, z)), self.rng.uniform(5.4, 6.4))
            self.claim(x, z, 2)
        for x, z, yaw, h in ((28, 34, -30, 8.4), (-66, 66, 60, 6.6)):
            runestone(self.kit("Runestone", self.ground(x, z, yaw, 0.2)), h, h * 0.46, self.rng.uniform(-6, 7))
            self.claim(x, z, 3.2)

    def nature(self):
        rnd = self.rng
        spots = ((-18, 30), (-28, 38), (34, 62), (46, 74), (84, 84), (82, 108), (72, 134), (56, 156), (-34, 60), (-104, 94), (-134, 74), (116, 70), (124, 92), (-14, 62), (30, 142), (-52, 176), (100, 54), (-148, 82))
        for x, z in spots:
            if self.free(x, z, 1.6, 4.5) and L.slope_at(x, z) < 42:
                pine(self.kit("Pine", self.ground(x, z, rnd.uniform(0, 360), 0.6)), rnd.uniform(16, 30), 4)
                self.claim(x, z, 3)
        k = self.kit("Rocks")
        zones = ((-150, -56, 40, 90, 7), (20, 80, 44, 150, 8), (56, 212, 0, 90, 10), (-230, -120, -66, -50, 4), (-60, 80, -100, -92, 5), (-44, 44, 156, 184, 3))
        for x0, x1, z0, z1, n in zones:
            for _ in range(n * 14):
                x, z, s = rnd.uniform(x0, x1), rnd.uniform(z0, z1), rnd.uniform(1.8, 4.0)
                if n and self.free(x, z, 2.2, 5.0) and L.slope_at(x, z) < 26 and height_at(x, z) > 0.5:
                    k.rock(self.ground(x, z, 0, s * 0.14), (s, s * rnd.uniform(0.5, 0.85), s * rnd.uniform(0.7, 1.1)), rnd.choice((STONE, DARKSTONE)), rnd.choice(("Rock", "Slate")), snow=z > 40, bits=2)
                    self.claim(x, z, 2.6)
                    n -= 1
        for x, z in ((-150, -62), (-34, -97), (40, -99)):
            driftwood(self.kit("Driftwood", self.ground(x, z, rnd.uniform(-30, 30), 0.1, 0.8)), 4)
        k = self.kit("Trodden")
        for name in L.ROADS:
            p = L.road(name)
            for i in range(5, len(p) - 3, 15):
                x, z = p[i, 0], p[i, 1]
                if -108 < x < -62 and abs(z + 20) < 8 or name in ("beach", "beacon") or (name == "tern_short" and x > 94):
                    continue
                yaw = math.degrees(math.atan2(p[i + 1, 0] - x, p[i + 1, 1] - z))
                c = self.ground(x, z, yaw, 0, 1)
                for side in (-1, 1):
                    if rnd.random() < 0.6:
                        k.part("Rut", (rnd.uniform(0.3, 0.5), 0.06, rnd.uniform(3, 6)), c * cf(side * 1.1, 0.035, 0, 0, rnd.uniform(-5, 5), 0), (40, 36, 33), "Mud", shadow=False)
                    q = c.point((side * rnd.uniform(3.8, 6), 0, rnd.uniform(-3, 3)))
                    s = rnd.uniform(0.4, 1.1)
                    k.part("Stone", (s, s * 0.5, s * 0.8), self.ground(q[0], q[2], rnd.uniform(0, 360), 0.05, 1) * cf(rx=rnd.uniform(-22, 22), rz=rnd.uniform(-22, 22)), rnd.choice((STONE, (92, 86, 78))), "Slate", "Wedge", vary=12, shadow=False)
                if rnd.random() < 0.16:  # meltwater
                    s = rnd.uniform(1.6, 3.0)
                    k.part("Puddle", (0.05, s, s), c * cf(rnd.uniform(-1, 1), 0.05, 0, rz=90), (74, 84, 92), "Glass", "Cylinder", alpha=0.35, vary=4, shadow=False, Reflectance=0.12)
        k = self.kit("Straw")
        for _ in range(420):
            x, z = rnd.uniform(-220, 90), rnd.uniform(-90, 60)
            if not self.free(x, z, 0.5, 4.5) or height_at(x, z) < 4 or L.slope_at(x, z) > 24 or sum(c.name == "Blade" for c in k.model.children) > 72:
                continue
            g = self.ground(x, z)
            for q in range(4):
                h = rnd.uniform(1.0, 2.5)
                k.part("Blade", (0.06, h, 0.1), g * cf(rnd.uniform(-0.6, 0.6), h * 0.42, rnd.uniform(-0.6, 0.6), rnd.uniform(-22, 22), rnd.uniform(0, 180), rnd.uniform(-10, 24)), mix(OCHRE, GREYWOOD, rnd.random()), "Fabric", vary=10, shadow=False)

    def light(self):
        def host(name, at, size=(1, 1, 1)):
            return self.lights.add(Inst("Part", name, Anchored=True, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False, Transparency=1.0, Size=size, CFrame=at))

        def shaft(p, w, reach, strength, along=SUN, tint=(255, 221, 178)):
            h = host("LightShaft", cf(*p))
            h.tags.append("LightShaft")
            a = h.add(Inst("Attachment", "Low", CFrame=cf(0, -1, 0)))
            b = h.add(Inst("Attachment", "High", CFrame=cf(*(v * reach for v in along))))
            h.add(Inst("Beam", "Shaft", Attachment0=a, Attachment1=b, FaceCamera=True, Width0=w, Width1=w * 1.6, Segments=1, Texture="rbxasset://textures/particles/smoke_main.dds", TextureMode="Stretch", TextureLength=1.0, TextureSpeed=0.0,
                       LightEmission=1.0, LightInfluence=0.0, Color=tint, Brightness=1.0, Transparency=[(0, 1), (0.18, 1 - strength), (0.6, 1 - strength * 0.6), (1, 1)]))
        for x, z, w, s in ((-20, -40, 7, 0.07), (30, -60, 6, 0.07), (16, 84, 5, 0.1), (22, 90, 3, 0.1), (70, 104, 6, 0.08), (178, -70, 5, 0.12), (168, -96, 6, 0.08), (194, -100, 4, 0.1), (-72, -10, 5, 0.08), (118, 60, 6, 0.08)):
            shaft((x, height_at(x, z), z), w, 44, s)
        # daylight through the smoke holes
        for hall, p, h in (("Kaldvik", (0, 0.4, -9), 20), ("Hollowness", (0, 0.4, 1.5), 15), ("Ternholt", (0, 0.4, 3), 23)):
            shaft(FRAMES[hall].point(p), 3.4, h, 0.13, (0.1, 0.99, 0.06), (214, 224, 240))

        def mist(x, z, sx, sz, y=None, size=20, rate=3.0):
            h = host("MistBank", cf(x, (height_at(x, z) if y is None else y) + 1, z), (sx, 1.5, sz))
            h.add(Inst("ParticleEmitter", "Mist", Texture="rbxasset://textures/particles/smoke_main.dds", Rate=rate, Lifetime=(10, 17), Speed=(0.2, 0.9), Shape="Box", ShapeStyle="Volume", SpreadAngle=(180, 8),
                       Size=[(0, size * 0.6, 3), (0.5, size, 4), (1, size * 1.25, 4)], Squash=[(0, -0.7), (1, -0.9)], Rotation=(-8, 8), RotSpeed=(-2, 2), Color=(196, 205, 217), LightInfluence=1.0, LightEmission=0.0,
                       Acceleration=(0.12, 0, 0.05), Transparency=[(0, 1), (0.25, 0.9), (0.7, 0.92), (1, 1)], ZOffset=-1.0))
        for x, z, sx, sz, y in ((-84, -60, 40, 100, 0), (-40, -170, 100, 40, 0), (70, -170, 80, 40, 0), (178, -180, 80, 24, 0), (12, 110, 30, 60, None), (70, 104, 30, 50, None), (-90, 76, 60, 22, None), (120, 66, 50, 24, None)):
            mist(x, z, sx, sz, y)

        def fill(p, color, b, r):
            host("Bounce", cf(*p)).add(Inst("PointLight", "Fill", Color=color, Brightness=b, Range=r, Shadows=False))
        cool, warm = (142, 172, 214), (255, 188, 132)
        for hall, z in (("Kaldvik", 16), ("Hollowness", 13), ("Ternholt", 7)):  # a face can be read beside the fire
            fill(FRAMES[hall].point((-1.0, 8.0, z - 7)), warm, 2.4, 34)
        for x, y, z, c, b, r in ((178, 14, -104, cool, 0.45, 56), (166, 9, -140, warm, 0.45, 42), (16, 9, 98, cool, 0.4, 40), (66, 9, 110, cool, 0.4, 40), (-88, 8, 78, cool, 0.35, 34), (0, 7, -82, warm, 0.35, 28), (152, 10, -44, cool, 0.4, 30)):
            fill((x, height_at(x, z) + y, z), c, b, r)

    # markers -------------------------------------------------------------
    def place_markers(self):
        g = height_at
        on = lambda x, z, yaw=0: cf(x, g(x, z), z, 0, yaw, 0)
        self.marker("Spawn2", look_at((0, g(0, -93.5), -93.5), (0, g(0, -93.5), 0)))
        self.marker("Ferry", cf(1.2, JETTY_Y, -140, 0, -90, 0))
        self.marker("Actor_Ylva2", FERRY * cf(0, 1.33, 0.25, 0, 180, 0))
        enemies = [(-42, 24, "Draugr", 60), (-60, 58, "Draugr", 40), (-76, 80, "Shieldman", -80), (-104, 76, "Draugr", -90), (-128, 54, "Guard", -120),
                   (36, 46, "Draugr", -140), (62, 62, "Draugr", 170), (76, 94, "Shieldman", 170), (62, 128, "Draugr", 150), (34, 152, "Guard", -130),
                   (62, 8, "Draugr", 110), (94, 30, "Shieldman", 110), (114, 60, "Draugr", 150), (142, 80, "Draugr", 120), (176, 84, "Draugr", 100), (204, 68, "Guard", 20),
                   (150, -36, "Draugr", 0), (165, -57, "Shieldman", 30)]
        for i, (x, z, kind, yaw) in enumerate(enemies):
            # a guard wears the colours of the hall this stretch of road belongs to
            hall = {} if kind != "Guard" else dict(Hall="Kaldvik" if x < -60 else "Ternholt" if x > 90 else "Hollowness")
            self.marker(f"Enemy_{i + 1:02d}", on(x, z, yaw), Kind=kind, **hall)
        for hall, two in dict(Kaldvik=((-112, -20, -90), (-122, -8, -100)), Hollowness=((13, 96, 180), (10, 116, 180)), Ternholt=((140, 1, 90), (147, 4, 100))).items():
            for i, (x, z, yaw) in enumerate(two):
                self.marker(f"Extra_{hall}_{i + 1}", on(x, z, yaw), Kind="Guard", Hall=hall)
        c = self.camera
        for who, hall in TALKERS.items():
            f = FRAMES[hall] if hall else cf(0, g(0, -83), -83)
            x, y, z = STAND[who] if hall else (0.4, 0, 0)
            self.marker(f"Talk_{who}", f * cf(x, y, z))
            c(f"TalkCam_{who}", f.point((x + dict(Asgrim=4.6, Thyra=4.6, Orm=3.9, Aud=3.6)[who], y + 5.7, z - (10.2 if hall else 9.8))), f.point((x - 0.5, y + 4.4, z)))
        self.marker("BossArena", cf(AX, L.ARENA_Y, AZ), Radius=L.ARENA_RADIUS)
        for n in ("BossSpawn", "Actor_Canvas"):
            self.marker(n, cf(178, L.ARENA_Y, -136, 0, 180, 0))
        self.marker("Actor_YlvaBoss", look_at((174.0, L.ARENA_Y, -131.2), (178, L.ARENA_Y, -136)))
        c("Row_1A", (-20, 13, -228), (-5, 15, 0))
        c("Row_1B", (-14, 9.5, -206), (-3, 14, 0))
        c("Row_2A", (11.6, 6.2, -152.0), (8.9, 4.5, -139))
        c("Row_2B", (11.2, 5.4, -149.4), (8.9, 4.4, -139))
        c("BossCam_A", (178.5, 6.4, -115.5), (179.2, 9.6, -136))
        c("BossCam_B", (180.0, 5.4, -121.5), (178.9, 9.2, -136))
        c("End2_1A", (160, 6.2, -152), (179, 14, -118))
        c("End2_1B", (163, 5.6, -149), (179, 13, -118))
        c("End2_2A", (7, 11.5, -52), (-1, 6.4, -92))
        c("End2_2B", (4.5, 10.4, -64), (-1, 6.0, -94))

    def place_fires(self):
        for name, title, yaw, stand in (("AudsFarm", "Aud's Farm", 150, (0, 0, 8)), ("Kaldvik", "Kaldvik", 20, (0, 0, 8)), ("Hollowness", "Hollowness", 170, (0, 0, 8)), ("Ternholt", "Ternholt", 120, (0, 0, 8))):
            x, z = L.FIRES[name]
            k = Kit(self.fires, name, self.ground(x, z, yaw), 77)
            k.model["PrimaryPart"] = shorefire(k)
            k.model.attrs.update(FireId=name, Title=title)
            k.model.tags.append("Shorefire")
            sx, _, sz = k.base.point(stand)
            k.model.add(Inst("Part", "Stand", Anchored=True, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False, Transparency=1.0, Size=(2, 1, 2),
                             CFrame=look_at((sx, height_at(sx, sz), sz), (x, height_at(sx, sz), z))))
            self.claim(x, z, 9)


def build() -> Inst:
    w = Site()
    w.place_markers()
    for m in w.markers.children:
        if m.name.startswith(("Enemy", "Extra", "Spawn2")):
            w.claim(m["CFrame"].p[0], m["CFrame"].p[2], 3)
    w.place_fires()
    w.jetty()
    w.farm()
    w.kaldvik()
    w.hollowness()
    w.ternholt()
    w.beach()
    w.edge()
    w.way()
    w.nature()
    w.light()
    return w.root


if __name__ == "__main__":
    import collections
    from .rbxlx import is_a
    r = build()
    print(shore.stats(r))
    c = collections.Counter()
    for m in r.find("Props").children:
        c[m.name.split("_")[0]] += sum(is_a(i.cls, "BasePart") for i in m.walk())
    print(c.most_common())
