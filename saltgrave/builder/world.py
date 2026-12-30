"""Lays out the shore of Chapter One. `build()` returns the Workspace.World folder.

Every marker's position is a point on the ground (feet); camera markers are the eye itself.
"""
from __future__ import annotations

import math
import random

from . import terrain as T
from .lighting import SUN
from .rbxlx import CF, Inst, cf, look_at
from .terrain import height_at, path_distance, shore_z
from .world_kit import *  # noqa: F403
from .world_props import *  # noqa: F403
from .world_props import add, length, lerp, mix, sub
from .world_ships import Hull, oar, ship

CAMERAS = ["MenuCamera", "Open_1A", "Open_1B", "Open_2A", "Open_2B", "Open_3A", "Open_3B", "Open_4A", "Open_4B",
           "BossCam_A", "BossCam_B", "End_1A", "End_1B", "End_2A", "End_2B"]
JETTY_X, JETTY_Y = -199.0, 3.4
AX, AZ = T.ARENA


class World:
    def __init__(self):
        self.root = Inst("Folder", "World")
        self.props, self.fires, self.markers, self.lights = (self.root.add(Inst("Folder", n)) for n in ("Props", "Fires", "Markers", "Lights"))
        self.rng = random.Random(4117)
        self.taken: list[tuple[float, float, float]] = []
        self.count = 0

    # placement -----------------------------------------------------------
    def ground(self, x, z, yaw=0.0, sink=0.0, align=0.0) -> CF:
        """Frame on the terrain. align 1 lies flat on the slope, 0 stands upright."""
        c = cf(x, height_at(x, z) - sink, z)
        if align:
            e = 2.0
            gx = (height_at(x + e, z) - height_at(x - e, z)) / (2 * e) * align
            gz = (height_at(x, z + e) - height_at(x, z - e)) / (2 * e) * align
            c = c * cf(rx=-math.degrees(math.atan(gz)) * -1 * -1, rz=math.degrees(math.atan(gx)))
        return c * cf(ry=yaw)

    def claim(self, x, z, r):
        self.taken.append((x, z, r))

    def free(self, x, z, r, path=5.0):
        if float(path_distance(x, z)[0][0]) < path + r * 0.6:
            return False
        if math.hypot(x - AX, z - AZ) < T.ARENA_RADIUS + 2 + r:
            return False
        return all(math.hypot(x - a, z - b) > r + q for a, b, q in self.taken)

    def kit(self, name, base, seed=None) -> Kit:
        self.count += 1
        return Kit(self.props, name, base, seed if seed is not None else 1000 + self.count * 7)

    def marker(self, name, at: CF, size=(1, 1, 1), **attrs):
        p = self.markers.add(Inst("Part", name, Anchored=True, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False,
                                  Transparency=1.0, Size=size, CFrame=at))
        p.attrs.update(attrs)
        return p

    def camera(self, name, eye, target):
        self.marker(name, look_at(eye, target))

    def scatter(self, n, x0, x1, z_of, r, path, place, tries=12):
        done = 0
        for _ in range(n * tries):
            if done >= n:
                break
            x = self.rng.uniform(x0, x1)
            z = z_of(x)
            if self.free(x, z, r, path):
                place(x, z)
                self.claim(x, z, r)
                done += 1
        return done

    # places --------------------------------------------------------------
    def landing(self):
        k = self.kit("Jetty", cf(JETTY_X, 0, 0))
        z0, z1 = -21.0, -72.0
        z = z0
        while z > z1:
            w = k.r(0.95, 1.35)
            if k.rng.random() > 0.05:
                k.part("Plank", (k.r(6.6, 7.6), 0.24, w * 0.94), cf(k.r(-0.25, 0.25), JETTY_Y - 0.12 + k.r(-0.04, 0.04), z - w / 2, k.r(-1.2, 1.2), k.r(-2, 2), k.r(-1, 1)), mix(GREYWOOD, OLDWOOD, k.r(0, 1)), "WoodPlanks", shadow=True)
                if k.rng.random() < 0.45:
                    k.part("Snow", (k.r(1, 3.4), 0.12, w * 0.9), cf(k.rng.choice((-1, 1)) * k.r(1.6, 2.6), JETTY_Y + 0.05, z - w / 2, 0, k.r(-5, 5), 0), SNOW, "Snow", vary=4)
            z -= w
        k.hull((7.0, 0.5, z0 - z1 + 1), cf(0, JETTY_Y - 0.26, (z0 + z1) / 2))
        for x in (-1, 1):
            k.bar("Beam", (x * 2.7, JETTY_Y - 0.55, z0 + 1), (x * 2.7, JETTY_Y - 0.55, z1), 0.6, 0.6, TAR, shadow=True)
            last = None
            for i in range(7):
                pz, top = z0 - 2 - i * 8.0, JETTY_Y + k.r(1.2, 3.0) + (1.6 if i == 3 else -0.6 if i == 6 else 0)
                px = x * k.r(3.3, 3.8)
                floor = height_at(JETTY_X + px, pz) - 1
                k.bar("Pile", (px + x * 0.3, floor, pz), (px, top, pz), 0.75, 0.75, mix(OLDWOOD, TAR, 0.4), kind="Cylinder", solid=True, shadow=True)
                k.part("Snow", (0.16, 0.7, 0.7), cf(px, top + 0.06, pz, k.r(-6, 6), 0, 90 + k.r(-6, 6)), SNOW, "Snow", "Cylinder", vary=4)
                if pz < -34:
                    k.part("IceCollar", (0.3, 1.5, 1.5), cf(px + x * 0.12, 0.1, pz, rz=90), DEEPICE, "Ice", "Cylinder", alpha=0.35)
                if last and k.rng.random() < 0.75:
                    k.rope(last, (px, top - 0.35, pz), 0.7)
                last = (px, top - 0.35, pz)
        t = k.sub("Lamp", cf(-3.0, JETTY_Y, -57))
        torch(t, 5.0, shadows=True)
        barrel(k, cf(-2.4, JETTY_Y, -30, 0, 10, 0))
        barrel(k, cf(-2.2, JETTY_Y, -32.4, 0, 40, 0), 0.8)
        for i in range(5):  # coil of rope
            k.part("Coil", (0.2, 1.7 - i * 0.12, 1.7 - i * 0.12), cf(2.3, JETTY_Y + 0.12 + i * 0.16, -44, rz=90), ROPE, "Fabric", "Cylinder")
        self.claim(JETTY_X, -20, 6)

        # The ferry, loaded for a crossing
        k = self.kit("Boat_Ferry", cf(JETTY_X + 9.6, -1.05, -53, 0, 3, 1.5))
        ship(k, Hull(28, 3.7, 3.3, 1.2, 1.9), strakes=5, segs=8, wood=mix(WARMWOOD, TAR, 0.3), prow="spiral", stern="spiral", tall=3.2, ribs=8, benches=2, deck=0.9, snow=0.35, solid=False)
        for i, (x, z, yaw, y) in enumerate(((-1.35, -3.6, 4, 0), (0.1, -4.2, -3, 0), (1.45, -3.4, 2, 0), (-0.75, -3.9, 7, 0.85), (0.9, -3.2, -6, 0.85), (-0.7, 5.2, 174, 0), (0.9, 5.6, 183, 0))):
            shroud(k, cf(x, 1.0 + y, z, 0, yaw, 0), 0.92)
        k.part("NameStick", (0.16, 0.16, 2.6), cf(0.2, 2.42, 1.2, 0, 78, 0), PALEWOOD)
        oar(k, (1.5, 2.5, 6.5), (-1.3, 2.7, -5.2))
        k.hull((4.6, 0.4, 19), cf(0, 0.8, 0))
        for x in (-1, 1):
            k.hull((0.5, 3.4, 20), cf(x * 3.4, 2.2, 0))
        k.rope((-3.4, 3.6, -8), (-6.0, 5.6, -9), 0.5)
        k.rope((-3.4, 3.6, 7), (-6.0, 5.2, 7.5), 0.5)

        # The ferrywoman's house
        h = self.kit("Hut_Landing", self.ground(-207, 3, 208, 0.3))
        hut(h, 11, 14, 5.0, 46, lit=True)
        self.claim(-207, 3, 13)
        k = self.kit("WoodStack", self.ground(-193, 10, 200, 0.1))
        for i in range(17):
            row = 0 if i < 7 else 1 if i < 13 else 2
            n = i - (0, 7, 13)[row]
            k.bar("Firewood", (n * 0.85 + row * 0.42, 0.4 + row * 0.72, k.r(-0.2, 0.2)), (n * 0.85 + row * 0.42 + k.r(-0.1, 0.1), 0.4 + row * 0.72, 3.4 + k.r(-0.3, 0.3)), 0.8, 0.8, mix(OLDWOOD, PALEWOOD, k.r(0, 0.6)), kind="Cylinder", shadow=True)
        k.part("Snow", (4.4, 0.35, 3.3), cf(2.6, 2.3, 1.7, 2, 4, 3), SNOW, "Snow", vary=4)
        k.hull((6.4, 2.4, 3.6), cf(2.6, 1.2, 1.7))
        self.claim(-194, 9, 6)
        for i, (x, z, yaw) in enumerate(((-166, -22, 60), (-156, -13, 105))):
            self.boat(x, z, yaw, i)
        for x, z, yaw in ((-184, -19, 20), (-178, -24, -50), (-172, -20, 95)):  # canvas nobody lies in any more
            k = self.kit("EmptyShroud", self.ground(x, z, yaw, 0.05, 1))
            for i in range(5):
                k.part("Canvas", (k.r(1.0, 1.9), 0.16, k.r(0.9, 1.6)), cf(k.r(-0.4, 0.4), 0.1 + i * 0.05, (i - 2) * 1.0, k.r(-9, 9), k.r(-25, 25), k.r(-9, 9)), SAIL, "Fabric", vary=5)
            k.part("Tie", (0.1, 0.1, 2.6), cf(0.5, 0.3, 0.4, 0, 35, 0), ROPE, "Fabric")

    def boat(self, x, z, yaw, i):
        """Small boat, keel up above the tide line."""
        k = self.kit(f"Boat_{i + 1}", self.ground(x, z, yaw, -2.2, 0.6) * cf(rz=180 + self.rng.uniform(-9, 9)))
        ship(k, Hull(15, 2.5, 2.3, 0.7, 0.9), strakes=3, segs=5, wood=GREYWOOD, prow=None, stern=None, ribs=0, damage=0.06, solid=False)
        k.part("Snow", (1.6, 0.25, 6), cf(0.2, -0.35, 0.5, 0, 3, 0), SNOW, "Snow", vary=4)
        k.hull((3.8, 2.4, 11), cf(0, 1.1, 0))
        k.contact(cf(0, 2.25, 0, 180), 4.2)
        self.claim(x, z, 7)

    def rowers(self):
        """The dead come in from the sea."""
        at = look_at((-158, -1.2, -98), (-186, -1.2, -62))
        seats = ((1, -1), (1, 1), (2, -1), (3, 1))
        k = self.kit("Rowers_Ship", at * cf(rx=0.6, rz=-1.5))
        ship(k, Hull(42, 4.5, 3.9, 1.5, 2.7), strakes=5, segs=9, wood=mix(OLDWOOD, TAR, 0.35), prow="dragon", stern="spiral", tall=6.0, ribs=6, benches=6, deck=1.1,
             oars=True, manned=seats, shields=7, damage=0.07, snow=0.4, solid=False)
        k.hull((6.4, 0.3, 27), cf(0, 1.03, 0))
        for i in range(10):
            k.part("Weed", (0.12, k.r(1.2, 3.0), k.r(0.3, 0.8)), cf(k.rng.choice((-1, 1)) * 4.4, 2.2, k.r(-12, 12), 0, 0, k.r(-6, 6)), (44, 54, 42), "Fabric")
        for i, (b, side) in enumerate(seats):
            t = -0.5 + 1.05 * b / 5
            c = at * cf(side * 1.7, 1.18, t * 21 - 0.1)
            # Rowers face the stern, so the ship's +X side is on their left.
            self.marker(f"Actor_Dead{i + 1}", c * cf(ry=180)).attrs["OarSide"] = "Left" if side > 0 else "Right"
        far = self.kit("Rowers_Far", look_at((-92, -1.4, -150), (-150, -1.4, -96)))
        ship(far, Hull(38, 4.2, 3.6, 1.4, 2.5), strakes=3, segs=5, wood=TAR, prow="dragon", stern=None, carve=False, tall=5.5, ribs=0, benches=2, deck=0.0, oars=True, solid=False)

    def way(self):
        """Posts, ropes, fences and torches that lead the eye along the path."""
        def side(i, off):
            p = T.path_samples()
            i = min(max(i, 1), len(p) - 2)
            dx, dz = p[i + 1, 0] - p[i - 1, 0], p[i + 1, 1] - p[i - 1, 1]
            n = math.hypot(dx, dz)
            return p[i, 0] - dz / n * off, p[i, 1] + dx / n * off, math.degrees(math.atan2(-dx, -dz))
        p = T.path_samples()
        at = lambda x: int(abs(p[:, 0] - x).argmin())
        # torches: only where someone has a reason to be
        for x, off in ((-186, 6.0), (-122, -6.5), (-60, 6.5), (-20, -6), (44, 6.5), (112, -6.8)):
            a, b, yaw = side(at(x), off)
            torch(self.kit("Torch", self.ground(a, b, yaw)), self.rng.uniform(5.4, 6.6), shadows=False)
            self.claim(a, b, 1.6)
        posts = []
        for x, off, h, cl in ((-160, 7, 8.5, 1), (-157, -7.5, 7.2, 0), (-116, 7.5, 9.5, 1), (-111, -7.5, 8.2, 1), (1, 7.5, 8.2, 1), (76, 7, 8.8, 1), (110, 8, 9.2, 1)):
            a, b, yaw = side(at(x), off)
            c = self.ground(a, b, yaw + 180 + (18 if off > 0 else -18), 0.2) * cf(rx=self.rng.uniform(-5, 5), rz=self.rng.uniform(-6, 6))
            carved_post(self.kit("Post", c), h, True, bool(cl))
            self.claim(a, b, 1.8)
            posts.append((a, height_at(a, b) + h * 0.86, b))
        for i, j in ((2, 3),):  # one rope of rags over the path, a threshold
            k = self.kit("RagRope", CF())
            pts = k.rope(posts[i], posts[j], 0.55, 11, 0.12)
            for q in range(1, 11):
                L = k.r(0.9, 2.2)
                k.part("Rag", (0.5, L, 0.07), cf(pts[q][0], pts[q][1] - L / 2, pts[q][2], k.r(-14, 14), k.r(50, 90), k.r(-6, 6)), k.rng.choice((RED, OCHRE, BLUE, SAIL, RED)), "Fabric", shadow=True)
        k = self.kit("Fence", CF())
        for x0, x1, off in ((-150, -134, -8.5), (-84, -66, -8), (-56, -46, -9), (-6, 6, 8.5), (56, 70, -8), (84, 94, -9)):
            a, b, _ = side(at(x0), off)
            c, d, _ = side(at(x1), off)
            fence(k, (a, 0, b), (c, 0, d), height_at)
        # a low bridge where the stream crosses
        a, b, yaw = side(at(34), 0)
        k = self.kit("Bridge", cf(a, height_at(a, b) + 0.62, b, 0, yaw, 0))
        y0 = [height_at(*k.base.point((0, 0, z))[::2]) - k.base.p[1] for z in (-7.5, 7.5)]
        k.base = k.base * cf(rx=math.degrees(math.atan((y0[0] - y0[1]) / 15)) * -1 * -1)
        for i in range(14):
            if i != 9:
                k.part("Plank", (k.r(5.4, 6.4), 0.24, 0.98), cf(k.r(-0.2, 0.2), k.r(-0.03, 0.03), -7 + i * 1.07, 0, k.r(-3, 3), k.r(-1, 1)), mix(GREYWOOD, OLDWOOD, k.r(0, 1)), "WoodPlanks", shadow=True)
        for x in (-1, 1):
            k.bar("Beam", (x * 2.3, -0.4, -7.8), (x * 2.3, -0.4, 7.8), 0.6, 0.6, OLDWOOD, kind="Cylinder")
            for z in (-6.5, 6.5):
                k.bar("Newel", (x * 3.0, -1.5, z), (x * 3.1, 3.2, z + k.r(-0.2, 0.2)), 0.45, 0.45, OLDWOOD, kind="Cylinder", shadow=True)
            k.rope((x * 3.1, 2.9, -6.5), (x * 3.1, 2.9, 6.5), 0.8, 6, 0.13)
        k.hull((5.8, 0.4, 15.2), cf(0, -0.1, 0))
        self.claim(a, b, 9)

    def netmakers(self):
        for i, (x, z, yaw, w, d, lit) in enumerate(((-66, 15, 14, 11, 14, False), (-45, 34, -16, 13, 17, True), (-8, 35, 21, 11, 15, False), (-15, -6, 164, 11, 13, False))):
            hut(self.kit(f"Hut_{i + 1}", self.ground(x, z, yaw, 0.35)), w, d, self.rng.uniform(4.6, 5.4), self.rng.uniform(40, 47), lit)
            self.claim(x, z, max(w, d) * 0.62 + 2.5)
        for x, z, yaw in ((-52, -15, 12), (-28, -14, -24), (-80, -19, 34)):
            net_rack(self.kit("NetRack", self.ground(x, z, yaw, 0.1)), self.rng.uniform(7.5, 10), self.rng.uniform(4.4, 5.6))
            self.claim(x, z, 6)
        for x, z, yaw in ((-24, 31, 70), (-42, -9.5, 8), (-58, 28, -40), (12, 39, 28)):
            fish_rack(self.kit("FishRack", self.ground(x, z, yaw, 0.1)), self.rng.uniform(6.5, 9), self.rng.uniform(5, 6.2), self.rng.choice((1, 2, 2)))
            self.claim(x, z, 5.5)
        self.boat(-66, -23, 74, 2)
        self.boat(-4, -13, 40, 3)
        for x, z, yaw in ((-54, 24, 0), (-38, 24.5, 30), (-16, 27, 0), (-24, -2, 60), (-73, 7, 0)):
            k = self.kit("Barrels", self.ground(x, z, yaw, 0.1))
            barrel(k, cf(0, 0, 0))
            barrel(k, cf(1.9, 0, 0.7, 0, 50, 0), 0.85)
            if self.rng.random() < 0.6:
                barrel(k, cf(-0.6, 0.85, 2.6, 90, 25, 0), 0.9, lid=False)
            k.contact(cf(0.6, 0, 0.6), 2.4)
            self.claim(x, z, 2.6)
        # net needle and half-mended net by the fire
        k = self.kit("MendingBench", self.ground(-27, 21, 35, 0.05))
        k.part("Seat", (4.2, 0.3, 1.1), cf(0, 1.35, 0), GREYWOOD, "WoodPlanks", solid=True, shadow=True)
        for x in (-1.6, 1.6):
            k.bar("Leg", (x, -0.4, 0), (x, 1.3, 0), 0.5, 0.8, OLDWOOD)
        for i in range(9):
            k.bar("Net", (-1.8 + i * 0.42, 1.55, k.r(-0.4, 0.2)), (-2.2 + i * 0.6, 0.1, 1.7 + k.r(-0.4, 0.7)), 0.06, 0.06, ROPE, "Fabric")
        for i in range(4):
            k.bar("Net", (-1.8, 1.5 - i * 0.4, 0.3 + i * 0.4), (2.6, 1.4 - i * 0.4, 0.4 + i * 0.4), 0.06, 0.06, ROPE, "Fabric")
        k.part("Needle", (0.1, 0.05, 0.7), cf(1.4, 1.53, -0.1, 0, 30, 0), BONE, "SmoothPlastic")

    def stones(self):
        for x, z, yaw, h in ((-126, 27, 14, 9.5), (-119, 25, -12, 6.8), (-97, -17, 160, 6.0), (17, 40, 18, 7.4), (68, 25, -20, 10.5), (75, 20, -42, 7.2), (90, 16, 10, 6.4)):
            runestone(self.kit("Runestone", self.ground(x, z, yaw, 0.2)), h, h * 0.46, self.rng.uniform(-6, 7))
            self.claim(x, z, 3.2)
        for x, z, yaw in ((-143, 24, 0), (-137, 28, 30), (-148, 31, -20), (-133, 21, 60), (-100, 17, 0), (-93, 21, 40), (80, 26, 10), (86, 29, 50), (62, 38, -30)):
            cairn(self.kit("Cairn", self.ground(x, z, yaw, 0.2)), self.rng.uniform(1.9, 3.3), "oar" if self.rng.random() < 0.7 else "")
            self.claim(x, z, 3.0)
        # The dark beacon, on the bend before the Shipgrave
        k = self.kit("Beacon", self.ground(59, 45, 10, 0.4))
        for x in (-1, 1):
            for z in (-1, 1):
                k.bar("Leg", (x * 3.6, -1.5, z * 3.6), (x * 1.1, 18, z * 1.1), 0.75, 0.75, OLDWOOD, kind="Cylinder", shadow=True, solid=True)
        for i, y in enumerate((4, 9, 14)):
            s = 3.6 - 2.5 * (y + 1.5) / 19.5
            for a in range(4):
                c = cf(ry=a * 90)
                k.bar("Tie", c.point((-s, y, -s)), c.point((s, y, -s)), 0.4, 0.4, GREYWOOD, kind="Cylinder", shadow=True)
                k.bar("Brace", c.point((-s, y, -s)), c.point((s * 0.75, min(y + 4.6, 17.6), -s * 0.75)), 0.3, 0.3, GREYWOOD, kind="Cylinder", shadow=True)
        k.part("Platform", (4.2, 0.35, 4.2), cf(0, 18.1, 0, 0, 4, 0), GREYWOOD, "WoodPlanks", shadow=True)
        for a in range(9):
            k.part("Basket", (0.18, 3.0, 0.18), cf(0, 19.8, 0, 0, a * 40, 0) * cf(0, 0, -1.7, 18), IRON, "CorrodedMetal", shadow=True)
        for y, r in ((19, 3.6), (20.9, 4.8)):
            k.part("Hoop", (0.18, r, r), cf(0, y, 0, rz=90), RUST, "CorrodedMetal", "Cylinder", alpha=0.0)
        k.part("Snow", (0.7, 3.6, 3.6), cf(0, 21.1, 0, rz=90), SNOW, "Snow", "Cylinder", vary=4)
        self.claim(59, 45, 7)
        def face(x, y):
            z = 40.0
            while height_at(x, z) < y and z < 125:
                z += 0.5
            return z
        x = T.STREAM_X + math.sin(66 / 13) * 5
        icefall(self.kit("Icefall", CF()), x, face)
        self.claim(x, 62, 13)

    def shipgrave(self):
        # The great ship, half gone into the sea. Everything in the cove looks at it.
        k = self.kit("Wreck_Great", cf(203, 0.5, -64, 0, 90 + 6, 0) * cf(rx=10, rz=9))
        ship(k, Hull(98, 11.5, 13, 5, 9), strakes=8, segs=13, wood=mix(OLDWOOD, TAR, 0.25), prow="dragon", stern=None, tall=17, damage=0.13, gone=(-0.42, 0.12), ribs=16,
             snow=0.55, solid=False, head_scale=3.0)
        k.bar("Mast", (0.5, 0, 4), (4.5, 40, 9), 1.7, 1.7, OLDWOOD, kind="Cylinder", shadow=True)
        k.bar("Yard", (-13, 33, 6), (17, 27, 9), 0.95, 0.95, OLDWOOD, kind="Cylinder", shadow=True)
        for i in range(9):  # what the winters left of the sail
            x = -10 + i * 2.7
            L = k.r(3, 13)
            k.part("SailRag", (2.4, L, 0.16), cf(x, 31.6 - i * 0.55 - L / 2, 7 + k.r(-0.3, 0.3), k.r(-9, 9), k.r(-8, 8), k.r(-4, 4)), mix(SAIL, RED, 0.7 if i % 3 == 0 else 0.1), "Fabric", shadow=True)
        for a, b in (((4.3, 38, 9), (0, 20, -46)), ((4.3, 38, 9), (10, 14, -14)), ((4.3, 38, 9), (-10, 14, 14))):
            k.rope(a, b, 1.6, 9, 0.26)

        # Two wrecks rear up on either side of the way in
        for i, (z, yaw, L) in enumerate(((21.5, 0, 31), (-27.0, 180, 30))):
            x = 134 + (-1.0 if i else 1.0)
            y = height_at(x, z) - 0.9
            k = self.kit(f"Wreck_Gate{i + 1}", cf(x, y, z, 0, yaw, 0) * cf(rx=6, rz=(-7, 9)[i]))
            ship(k, Hull(L, 4.6, 5.0, 2.0, 3.4), strakes=5, segs=8, wood=(OLDWOOD, GREYWOOD)[i], prow="dragon", stern=None, tall=9.5, damage=0.2, gone=((0.25, 0.8), (-0.1, 0.45))[i], ribs=11, snow=0.7, head_scale=1.55)
            self.claim(x, z, 13)
        # ring of hulls: angle, distance, own length, beam, height, yaw offset, roll, pitch, torn part, prow
        ring = ((28, 57, 44, 6.0, 6.5, 6, 20, 3, (0.0, 0.6), "spiral"), (62, 53, 36, 5.2, 5.6, -9, -26, -4, (-0.5, 0.1), None),
                (96, 54, 46, 6.0, 6.6, 7, 16, 5, (-0.15, 0.4), "dragon"), (132, 53, 32, 4.8, 5.2, -14, -31, 2, (0.1, 0.9), "spiral"),
                (-128, 55, 34, 5.0, 5.2, 11, 24, 4, (-0.2, 0.5), None), (-2, 54, 30, 4.8, 5.4, -8, -18, 6, (-0.9, -0.2), None))
        for i, (a, r, L, B, H, dy, roll, pitch, gone, prow) in enumerate(ring):
            x, z = AX + r * math.cos(math.radians(a)), AZ + r * math.sin(math.radians(a))
            y = height_at(x, z) * 0.6 + T.ARENA_Y * 0.4 - 1.3
            k = self.kit(f"Wreck_{i + 1}", cf(x, y, z, 0, -a + dy + (180 if i % 2 else 0), 0) * cf(rx=pitch, rz=roll))
            ship(k, Hull(L, B, H, 1.8, 3.0), strakes=4, segs=7, wood=(GREYWOOD, OLDWOOD, mix(WARMWOOD, TAR, 0.35))[i % 3], prow=prow, stern=None, carve=prow == "dragon", tall=6.5, damage=0.28, gone=gone, ribs=8, snow=0.65, head_scale=1.15)
            self.claim(x, z, 12)
        # nobody walks out between them
        k = self.kit("ArenaEdge", cf(AX, 0, AZ))
        for i in range(40):
            a = 4.5 + i * 9
            if abs(a - 180) < 9:
                continue
            k.hull((0.8, 26, 7.6), cf(ry=-a) * cf(T.ARENA_RADIUS + 4, T.ARENA_Y + 11, 0))
        # floor: things trodden into the ice, all too flat to trip on
        k = self.kit("ArenaFloor", cf(AX, T.ARENA_Y, AZ))
        for i in range(28):
            a, r = k.r(0, 360), k.r(12, T.ARENA_RADIUS)
            c = cf(ry=a) * cf(r, 0.03, 0, 0, k.r(0, 180), 0)
            k.part("SunkPlank", (k.r(0.6, 1.1), 0.16, k.r(3, 9)), c * cf(rx=k.r(-0.8, 0.8)), mix(GREYWOOD, TAR, k.r(0, 0.8)), "WoodPlanks")
        for i in range(22):  # rib tips around the rim, like a mouth
            a = k.r(0, 360)
            if abs(a - 180) < 16:
                continue
            h = k.r(2, 7)
            b = cf(ry=-a) * cf(T.ARENA_RADIUS + k.r(1.5, 5), 0, 0)
            pts = [b.point(p) for p in ((0, -1, 0), (0.7, h * 0.5, 0), (0.2, h, k.r(-0.4, 0.4)))]
            k.chain("Rib", pts, 0.7, 0.4, OLDWOOD, kind="Block", shadow=True)
        for a, r in ((-60, 38), (70, 39.5), (150, 37), (-150, 38.5)):
            c = cf(ry=-a) * cf(r, 0, 0, 0, k.r(0, 360), 0)
            oar(k, c.point((0, -1, 0)), c.point((1.6, 9.5, 0.6)))
        # anchor, half taken by the frost
        c = cf(ry=112) * cf(35, 0.3, 0, 0, 30, 0) * cf(rz=52)
        k.bar("Anchor", c.point((0, -2, 0)), c.point((0, 7, 0)), 0.55, 0.55, IRON, "CorrodedMetal", kind="Cylinder", shadow=True)
        k.bar("Anchor", c.point((-2, 6, 0)), c.point((2, 6, 0)), 0.45, 0.45, IRON, "CorrodedMetal", kind="Cylinder", shadow=True)
        k.chain("Anchor", [c.point((math.sin(math.radians(q)) * 3, 1.2 - math.cos(math.radians(q)) * 2.4, 0)) for q in (-80, -50, -20, 10, 40, 80)], 0.4, 0.4, IRON, "CorrodedMetal", shadow=True)

    def sails(self):
        """Three riders of three jarls, waiting far out and well apart."""
        for i, (x, z, yaw, tone) in enumerate(((112, -214, 62, RED), (276, -160, 128, OCHRE), (207, -206, 98, BLUE))):
            k = self.kit(f"Sail_{i + 1}", cf(x, -1.4, z, 0, yaw, 0))
            ship(k, Hull(36, 4.4, 3.8, 1.4, 2.8), strakes=2, segs=5, wood=TAR, prow="spiral", stern=None, carve=False, tall=5, ribs=0, benches=0, mast=22, sail=(tone, SAIL), solid=False)

    def nature(self):
        rnd = self.rng
        inland = lambda x: rnd.uniform(float(shore_z(x)) + 22, float(T.cliff_z(x)) + 2)
        beach = lambda x: float(shore_z(x)) + rnd.uniform(-2, 17)

        def pines(x, z):
            pine(self.kit("Pine", self.ground(x, z, rnd.uniform(0, 360), 0.5)), rnd.uniform(15, 30))
        for x, z in ((-168, 27), (-161, 32), (-112, 26), (-105, 30), (-81, 28), (-27, 46), (-20, 50), (16, 51), (83, 34), (97, 25)):
            if all(math.hypot(x - a, z - b) > q * 0.8 for a, b, q in self.taken):
                pines(x, z)
                self.claim(x, z, 3.5)
        k = self.kit("Rocks", CF())

        def rocks(x, z):
            if T.slope_at(x, z) > 24:
                return
            s = rnd.uniform(2.0, 4.6)
            k.rock(self.ground(x, z, 0, s * 0.12, 0.5), (s, s * rnd.uniform(0.5, 0.9), s * rnd.uniform(0.7, 1.1)), rnd.choice((STONE, DARKSTONE, BASALT)), rnd.choice(("Rock", "Slate", "Basalt")))
        self.scatter(30, -214, 128, inland, 2.6, 5.5, rocks)
        self.scatter(18, -214, 128, beach, 2.6, 6, rocks)
        for ox, oz, r, _ in T.OUTCROPS:  # loose stone at the foot of each outcrop
            for i in range(2):
                a, q = rnd.uniform(0, 6.28), rnd.uniform(1.6, 3.4)
                x, z = ox + math.cos(a) * r * 1.15, oz + math.sin(a) * r * 1.15
                if float(path_distance(x, z)[0][0]) > 7 and T.slope_at(x, z) < 35:
                    k.rock(self.ground(x, z, 0, q * 0.1), (q, q * 0.8, q), STONE, "Slate", bits=3)
        self.scatter(6, -214, 124, beach, 4.5, 6, lambda x, z: driftwood(self.kit("Driftwood", self.ground(x, z, rnd.uniform(0, 180), 0.1, 0.8)), rnd.choice((4, 5))))

        self.trodden()
        k = self.kit("Shingle", CF())
        for i in range(40):
            x = rnd.uniform(-214, 226)
            z = float(shore_z(x)) + rnd.gauss(4, 4)
            s = rnd.uniform(0.35, 1.3)
            if math.hypot(x - AX, z - AZ) > 46:
                k.part("Stone", (s * 1.4, s * 0.6, s), self.ground(x, z, rnd.uniform(0, 360), 0.05, 1) * cf(rx=rnd.uniform(-15, 15)), rnd.choice((STONE, DARKSTONE, BASALT, (88, 80, 74))), rnd.choice(("Slate", "Basalt", "Granite")), shadow=False, vary=12)
        k = self.kit("WetSand", CF())  # sheets of thin water that catch the sky
        for i in range(30):
            x = rnd.uniform(-214, 130)
            z = float(shore_z(x)) + rnd.uniform(0.5, 7)
            s = rnd.uniform(3, 9)
            if self.free(x, z, 1, 3):
                c = self.ground(x, z, rnd.uniform(0, 360), -0.02, 1)
                for q in range(3):
                    d = s * (1 - q * 0.28)
                    k.part("Sheen", (0.05, d, d), c * cf(q * s * 0.36, 0.012 * q, math.sin(q * 2.2) * s * 0.3, rz=90), (58, 62, 66), "Glass", "Cylinder", alpha=0.72, vary=3, shadow=False, Reflectance=0.1)
        k = self.kit("SeaIce", CF())
        for i in range(66):
            x = rnd.uniform(-216, 228)
            z = float(shore_z(x)) - 2 - abs(rnd.gauss(0, 16))
            if height_at(x, z) > -0.6 or (abs(x + 194) < 13 and z > -76):
                continue
            s = rnd.choice((1.4, 2.2, 3.2, 4.6, 6.5)) * rnd.uniform(0.8, 1.25)
            c = cf(x, 0.02, z, rnd.uniform(-1.5, 1.5), rnd.uniform(0, 360), rnd.uniform(-1.5, 1.5))
            tone = mix(DEEPICE, SNOW, rnd.random() * 0.75)
            for q in range(2 if s > 2 else 1):  # two slabs across each other make a broken outline
                k.part("Floe", (s, 0.3 + q * 0.05, s * rnd.uniform(0.45, 0.75)), c * cf(q * s * 0.12, 0, q * s * 0.1, 0, q * rnd.uniform(35, 75), 0), tone, "Glacier" if rnd.random() < 0.6 else "Ice", shadow=False, vary=5)
        k = self.kit("Straw", CF())  # dead grass through the snow
        for i in range(20):
            x = rnd.uniform(-214, 128)
            z = rnd.uniform(float(shore_z(x)) + 14, float(T.cliff_z(x)) - 3)
            if not self.free(x, z, 0.5, 3.6):
                continue
            g = self.ground(x, z)
            for q in range(rnd.randint(3, 5)):
                h = rnd.uniform(0.9, 2.3)
                k.part("Blade", (0.05, h, 0.08), g * cf(rnd.uniform(-0.6, 0.6), h * 0.42, rnd.uniform(-0.6, 0.6), rnd.uniform(-22, 22), rnd.uniform(0, 180), rnd.uniform(-10, 24)), mix(OCHRE, GREYWOOD, rnd.random()), "Fabric", vary=10)
        k = self.kit("BrokenOars", CF())
        for i in range(16):
            x = rnd.uniform(-210, 126)
            z = float(shore_z(x)) + rnd.uniform(2, 14)
            if self.free(x, z, 1, 4):
                c = self.ground(x, z, rnd.uniform(0, 360), -0.12, 1)
                oar(k, c.point((-3.5, 0, 0)), c.point((3.5, 0.05, 0)), broken=rnd.random() < 0.5)

    def trodden(self):
        """What feet, sledges and thaw leave along the path."""
        p, rnd = T.path_samples(), self.rng
        k = self.kit("Trodden", CF())
        for i in range(8, len(p) - 34, 3):
            x, z = p[i, 0], p[i, 1]
            yaw = math.degrees(math.atan2(p[i + 1, 0] - x, p[i + 1, 1] - z))
            if math.hypot(x - T.STREAM_X, z - 32) < 10:
                continue
            c = self.ground(x, z, yaw, 0, 1)
            for side in (-1, 1):
                g = side * rnd.uniform(3.6, 5.6)
                q = c.point((g, 0, rnd.uniform(-2, 2)))
                e = self.ground(q[0], q[2], rnd.uniform(0, 360), 0.0, 1)
                pick = rnd.random()
                if pick < 0.6:  # kicked-up, dirty snow
                    q = rnd.uniform(0.35, 1.0)
                    k.part("Clod", (q * 2.4,) * 3, e * cf(0, -q * 1.2 + rnd.uniform(0.07, 0.2), 0), mix(SNOW, (112, 105, 98), rnd.uniform(0.15, 0.6)), "Snow", "Ball", shadow=False)
                elif pick < 0.85:
                    s = rnd.uniform(0.4, 1.1)
                    k.part("Stone", (s, s * 0.6, s * 0.8), e * cf(0, 0.05, 0, rnd.uniform(-25, 25), 0, rnd.uniform(-25, 25)), rnd.choice((STONE, DARKSTONE, BASALT)), "Slate", vary=12, shadow=False)
            if i % 2:  # sledge ruts, broken off and beginning again
                for side in (-1, 1):
                    if rnd.random() < 0.7:
                        k.part("Rut", (rnd.uniform(0.3, 0.5), 0.06, rnd.uniform(2.5, 5.5)), c * cf(side * 1.05 + rnd.uniform(-0.15, 0.15), 0.035, rnd.uniform(-1, 1), 0, rnd.uniform(-5, 5), 0), (38, 35, 33), "Mud", shadow=False)
            if rnd.random() < 0.13:  # frozen puddle
                s = rnd.uniform(1.0, 1.9)
                for q in range(3):
                    d = s * (1.5 - q * 0.35)
                    k.part("Puddle", (0.05, d, d), c * cf(math.cos(q * 2.3) * s * 0.55, 0.05 + q * 0.012, math.sin(q * 2.3) * s * 0.8, rz=90), mix((86, 102, 112), DEEPICE, rnd.random() * 0.5), "Ice", "Cylinder", alpha=0.15, vary=4, shadow=False, Reflectance=0.06)

    def fallen(self):
        """By the tide line before the wrecks: someone's crossing, paid for and not finished."""
        k = self.kit("Fallen", self.ground(119.5, -37.5, 100, 0, 1))
        for i in range(6):
            k.part("Canvas", (k.r(1.2, 2.2), 0.14, k.r(1.0, 1.7)), cf(k.r(-0.35, 0.35), 0.1 + 0.16 * math.sin(i * 1.3) ** 2, (i - 2.5) * 0.95, k.r(-12, 12), k.r(-25, 25), k.r(-14, 14)), SAIL, "Fabric", vary=6, shadow=True)
        for i in range(3):
            k.rope((-0.9 + i * 0.2, 0.25, -1.6 + i * 1.5), (1.4, 0.06, -1.2 + i * 1.7), 0.05, 3, 0.1)
        for i in range(12):
            a, q = k.r(0, 6.28), k.r(0.2, 1.5)
            k.part("Coin", (0.05, 0.3, 0.3), cf(1.9 + math.cos(a) * q, 0.06, -0.4 + math.sin(a) * q, k.r(-14, 14), 0, 90 + k.r(-14, 14)), (142, 120, 78), "Metal", "Cylinder", vary=12)
        oar(k, (-2.6, -0.8, 3.2), (-3.4, 9.0, 4.0))
        k.part("Rag", (0.08, 1.9, 0.6), cf(-3.05, 5.6, 3.7, 7, 20, 6), RED, "Fabric", shadow=True)
        oar(k, (2.8, 0.1, -4.2), (4.3, 0.16, 3.4), broken=True)
        self.claim(119, -37, 8)

    def light(self):
        """Fake volumetrics, fog banks and bounce. All of it is cheap and shadowless."""
        def host(name, at, size=(1, 1, 1)):
            return self.lights.add(Inst("Part", name, Anchored=True, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False, Transparency=1.0, Size=size, CFrame=at))

        def shaft(x, z, w, L=46, strength=0.09, tint=(255, 221, 178)):
            p = host("LightShaft", cf(x, height_at(x, z), z))
            p.tags.append("LightShaft")
            a = p.add(Inst("Attachment", "Low", CFrame=cf(0, -1, 0)))
            b = p.add(Inst("Attachment", "High", CFrame=cf(*(v * L for v in SUN))))
            p.add(Inst("Beam", "Shaft", Attachment0=a, Attachment1=b, FaceCamera=True, Width0=w, Width1=w * 1.7, Segments=1, Texture="rbxasset://textures/particles/smoke_main.dds", TextureMode="Stretch", TextureLength=1.0, TextureSpeed=0.0, LightEmission=1.0, LightInfluence=0.0,
                       Color=tint, Brightness=1.0, Transparency=[(0, 1), (0.18, 1 - strength), (0.6, 1 - strength * 0.6), (1, 1)]))
        for x, z, w, s in ((172, -34, 5, 0.12), (181, -36, 3, 0.15), (188, -31, 7, 0.09), (197, -34, 3.5, 0.13), (164, -30, 4, 0.1), (205, -25, 6, 0.08),
                           (-117, 8, 5, 0.09), (-112, 12, 3, 0.1), (-40, 14, 6, 0.07), (-30, 9, 3, 0.09), (32, 48, 8, 0.07), (40, 44, 4, 0.09), (72, 14, 5, 0.07), (122, -4, 5, 0.09), (128, 2, 3, 0.1), (-190, -30, 7, 0.06)):
            shaft(x, z, w, strength=s)

        def mist(x, z, sx, sz, rate=3.0, y=None, size=20):
            p = host("MistBank", cf(x, (height_at(x, z) if y is None else y) + 1.0, z), (sx, 1.5, sz))
            p.add(Inst("ParticleEmitter", "Mist", Texture="rbxasset://textures/particles/smoke_main.dds", Rate=rate, Lifetime=(10, 17), Speed=(0.2, 0.9),
                       Shape="Box", ShapeStyle="Volume", SpreadAngle=(180, 8), Size=[(0, size * 0.6, 3), (0.5, size, 4), (1, size * 1.25, 4)], Squash=[(0, -0.7), (1, -0.9)],
                       Rotation=(-8, 8), RotSpeed=(-2, 2), Color=(196, 205, 217), LightInfluence=1.0, LightEmission=0.0, Acceleration=(0.12, 0.0, 0.05),
                       Transparency=[(0, 1), (0.25, 0.9), (0.7, 0.92), (1, 1)], ZOffset=-1.0))
        for x, z, sx, sz, y in ((-170, -100, 90, 40, 0), (-80, -80, 100, 40, 0), (20, -60, 100, 40, 0), (120, -90, 100, 40, 0), (205, -100, 60, 50, 0), (180, 10, 70, 50, None),
                                (-130, 18, 50, 24, None), (-40, 26, 60, 24, None), (34, 48, 40, 20, None), (90, 12, 40, 22, None)):
            mist(x, z, sx, sz, y=y)

        def fill(name, x, y, z, color, b, r):
            host(name, cf(x, height_at(x, z) + y, z)).add(Inst("PointLight", "Fill", Color=color, Brightness=b, Range=r, Shadows=False))
        cool, warm = (142, 172, 214), (255, 188, 132)
        for x, y, z, c, b, r in ((180, 14, 14, cool, 0.45, 60), (196, 9, -30, warm, 0.5, 46), (160, 9, -30, warm, 0.35, 40), (134, 10, 6, cool, 0.4, 32), (34, 14, 54, cool, 0.6, 44),
                                 (-44, 7, 22, warm, 0.35, 30), (-14, 7, 24, cool, 0.3, 32), (-118, 9, 22, cool, 0.35, 36), (-196, 8, -52, cool, 0.35, 34), (-200, 7, -8, warm, 0.35, 28), (62, 8, 34, cool, 0.3, 36)):
            fill("Bounce", x, y, z, c, b, r)
        for x, y, z in ((-158, 5, -98),):  # the light the dead bring with them
            p = host("DeadLight", cf(x, y, z))
            p.add(Inst("PointLight", "Fill", Color=(150, 190, 200), Brightness=0.7, Range=26, Shadows=False))

    def place_markers(self):
        g = height_at
        self.marker("Spawn", look_at((-190, g(-190, -12), -12), (-172, g(-190, -12), -3)))
        self.marker("Actor_Ylva", cf(JETTY_X + 0.6, JETTY_Y, -66, 0, -32, 0))
        self.marker("BossSpawn", cf(200, T.ARENA_Y, -4, 0, 90, 0))
        self.marker("Actor_Hallvard", cf(200, T.ARENA_Y, -4, 0, 90, 0))
        self.marker("Actor_YlvaEnd", look_at((196.5, T.ARENA_Y, -1.2), (200, T.ARENA_Y, -4)))
        self.marker("BossArena", cf(AX, T.ARENA_Y, AZ), Radius=T.ARENA_RADIUS)
        self.marker("BossGate", cf(135, T.ARENA_Y + 7, AZ, 0, -90, 0), (15.5, 15, 2))
        enemies = ((-133, 15, "Draugr", 95), (-106, 5, "Draugr", 80), (-95, -15, "Draugr", 20), (-78, -3, "Shieldman", 88), (-45, -25, "Draugr", 150), (9, 24, "Draugr", 100),
                   (17, 45, "Draugr", 40), (26, 12, "Draugr", 170), (42, 33, "Shieldman", 95), (47, 18, "Draugr", 60), (53, 34, "Draugr", 110), (59, 14, "Shieldman", 75))
        for i, (x, z, kind, yaw) in enumerate(enemies):
            self.marker(f"Enemy_{i + 1:02d}", cf(x, g(x, z), z, 0, yaw, 0), Kind=kind)
        c = self.camera
        c("MenuCamera", (96, 8.5, -37), (182, 21, -46))
        c("Open_1A", (-206, 15, -122), (-172, 9, -40))
        c("Open_1B", (-203, 9, -108), (-174, 8, -40))
        c("Open_2A", (-194.2, 7.4, -80), (-199.6, 6.7, -62))
        c("Open_2B", (-195.2, 7.2, -76), (-199.4, 6.7, -62))
        c("Open_3A", (-196.0, 10.5, -43.5), (-188.8, 1.4, -56.5))
        c("Open_3B", (-195.2, 8.6, -47.0), (-189.0, 1.4, -57.5))
        c("Open_4A", (-178, 5.0, -52), (-156, 7.0, -104))
        c("Open_4B", (-174, 2.6, -61), (-157, 7.6, -102))
        c("BossCam_A", (184, 5.8, 15), (199, 10.0, -7))
        c("BossCam_B", (190, 5.6, 7), (200, 10.2, -5))
        c("End_1A", (193, 7.4, 9), (199, 5.6, -5))
        c("End_1B", (194.5, 6.6, 6.5), (199, 5.6, -5))
        c("End_2A", (128, 8, -56), (163, 12, -130))
        c("End_2B", (133, 10, -62), (168, 13, -136))

    def place_fires(self):
        for name, title, yaw, stand in (("Landing", "The Landing", -60, (-1.5, 0, 7.5)), ("Netmakers", "The Netmakers", 200, (1.0, 0, 8)), ("Shipgrave", "The Shipgrave", 160, (0, 0, 8))):
            x, z = T.FIRES[name]
            k = Kit(self.fires, name, self.ground(x, z, yaw), 77)
            k.model["PrimaryPart"] = shorefire(k)
            k.model.attrs.update(FireId=name, Title=title)
            k.model.tags.append("Shorefire")
            sx, _, sz = k.base.point(stand)
            at = look_at((sx, height_at(sx, sz), sz), (x, height_at(sx, sz), z))
            k.model.add(Inst("Part", "Stand", Anchored=True, CanCollide=False, CanQuery=False, CanTouch=False, CastShadow=False, Transparency=1.0, Size=(2, 1, 2), CFrame=at))
            self.claim(x, z, 9)


def build() -> Inst:
    w = World()
    w.place_fires()
    w.landing()
    w.rowers()
    w.netmakers()
    w.way()
    w.stones()
    w.shipgrave()
    w.sails()
    w.fallen()
    for x, z in ((112, -38), (106, -36), (-133, 15), (-95, -15), (-45, -25), (17, 45), (26, 12), (53, 34), (59, 14), (-190, -12), (102, -37)):
        w.claim(x, z, 3.5)
    w.nature()
    w.light()
    w.place_markers()
    return w.root


def stats(root: Inst) -> dict:
    from .rbxlx import is_a
    every = list(root.walk())
    parts = [i for i in every if is_a(i.cls, "BasePart")]
    return dict(parts=len(parts), visible=sum(p.props.get("Transparency", 0) < 1 for p in parts), solid=sum(p["CanCollide"] for p in parts),
                shadow=sum(p["CastShadow"] for p in parts), lights=sum(is_a(i.cls, "Light") for i in every), emitters=sum(i.cls == "ParticleEmitter" for i in every), beams=sum(i.cls == "Beam" for i in every))


if __name__ == "__main__":
    import collections
    r = build()
    print(stats(r))
    from .rbxlx import is_a
    c = collections.Counter()
    for m in r.find("Props").children:
        c[m.name.split("_")[0]] += sum(is_a(i.cls, "BasePart") for i in m.walk())
    print(c.most_common())
