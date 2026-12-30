"""Small modelling kit for the rigs: bones, motors and welded detail parts.

Everything is authored in "model space": ground is y=0, the figure faces -Z,
+X is its right side, arms hang. Sizes are for a 5.6 stud person; `k` scales
the whole figure. Details are joined with plain Welds (explicit C0) because a
WeldConstraint written to a file without its hidden CFrame0 would collapse.
"""
from __future__ import annotations

import math

from .rbxlx import CF, Inst, cf, look_at

# name: (parent part, child part)
JOINTS = {
    "Root": ("HumanoidRootPart", "LowerTorso"),
    "Waist": ("LowerTorso", "UpperTorso"),
    "Neck": ("UpperTorso", "Head"),
    "RightShoulder": ("UpperTorso", "RightUpperArm"),
    "RightElbow": ("RightUpperArm", "RightLowerArm"),
    "RightWrist": ("RightLowerArm", "RightHand"),
    "LeftShoulder": ("UpperTorso", "LeftUpperArm"),
    "LeftElbow": ("LeftUpperArm", "LeftLowerArm"),
    "LeftWrist": ("LeftLowerArm", "LeftHand"),
    "RightHip": ("LowerTorso", "RightUpperLeg"),
    "RightKnee": ("RightUpperLeg", "RightLowerLeg"),
    "RightAnkle": ("RightLowerLeg", "RightFoot"),
    "LeftHip": ("LowerTorso", "LeftUpperLeg"),
    "LeftKnee": ("LeftUpperLeg", "LeftLowerLeg"),
    "LeftAnkle": ("LeftLowerLeg", "LeftFoot"),
}


def add3(a, b):
    return tuple(x + y for x, y in zip(a, b))


def mul3(a, k):
    return tuple(x * k for x in a)


def shade(c, f):
    return tuple(max(0, min(255, round(v * f))) for v in c)


class Kit:
    """Collects parts for one Model. Subclassed by Rig; used as is for weapons."""

    def __init__(self, name, k=1.0):
        self.k = k
        self.model = Inst("Model", name)
        self.frames: dict[int, CF] = {}
        self.bones: dict[str, Inst] = {}
        self.jitter = 0

    # -- raw parts ----------------------------------------------------------
    def _part(self, cls, name, size, frame, col, mat, mesh=None, shape=None, **props):
        k = self.k
        p = Inst(cls, name, Size=tuple(max(0.03, s * k) for s in size), CFrame=CF(mul3(frame.p, k), frame.r),
                 Color=col, Material=mat, Anchored=False, CanCollide=False, CanQuery=False, CanTouch=False,
                 TopSurface="Smooth", BottomSurface="Smooth", **props)
        if shape:
            p["Shape"] = shape
        if mesh:
            scale = mesh if isinstance(mesh, tuple) else (1, 1, 1)
            p.add(Inst("SpecialMesh", "Mesh", MeshType="Sphere", Scale=scale))
        self.frames[id(p)] = p["CFrame"]
        return p

    def _detail(self, bone, cls, name, size, frame, col, mat, **kw):
        base = self.bones[bone]
        p = self._part(cls, name, size, frame, col, mat, Massless=True, **kw)
        weld = Inst("Weld", "Weld", Part0=base, Part1=p,
                    C0=self.frames[id(base)].inverse() * self.frames[id(p)], C1=CF())
        p.add(weld)
        p.attrs["Limb"] = bone
        self.model.add(p)
        # Tiny details cost shadow time and nobody sees their shadow.
        if max(p["Size"]) < 0.28 * self.k:
            p["CastShadow"] = False
        return p

    # -- shapes -------------------------------------------------------------
    def box(self, bone, pos, size, col, mat="Fabric", rot=(0, 0, 0), name="Detail"):
        return self._detail(bone, "Part", name, size, cf(*pos, *rot), col, mat)

    def wedge(self, bone, pos, size, col, mat="Fabric", rot=(0, 0, 0), name="Detail"):
        """Right triangle in the YZ plane, X is thickness. Tall side at +Z, slope faces -Z and up."""
        return self._detail(bone, "WedgePart", name, size, cf(*pos, *rot), col, mat)

    def ell(self, bone, pos, size, col, mat="Fabric", rot=(0, 0, 0), name="Detail"):
        return self._detail(bone, "Part", name, size, cf(*pos, *rot), col, mat, mesh=True)

    def ball(self, bone, pos, d, col, mat="Fabric", name="Detail"):
        return self._detail(bone, "Part", name, (d, d, d), cf(*pos), col, mat, shape="Ball")

    def cyl(self, bone, pos, length, d, col, mat="Fabric", axis="y", rot=(0, 0, 0), name="Detail"):
        turn = {"x": cf(), "y": cf(rz=90), "z": cf(ry=90)}[axis]
        return self._detail(bone, "Part", name, (length, d, d), cf(*pos, *rot) * turn, col, mat, shape="Cylinder")

    def tube(self, bone, a, b, d, col, mat="Fabric", over=0.0, name="Detail"):
        """Round bar from a to b."""
        mid, length = mul3(add3(a, b), 0.5), math.dist(a, b) + over
        return self._detail(bone, "Part", name, (length, d, d), look_at(mid, b) * cf(ry=90), col, mat, shape="Cylinder")

    def slab(self, bone, a, b, w, t, col, mat="Fabric", over=0.0, up=(0, 0, 1), name="Detail"):
        """Flat strip from a to b, width w, thickness t along `up`."""
        mid, length = mul3(add3(a, b), 0.5), math.dist(a, b) + over
        return self._detail(bone, "Part", name, (w, t, length), look_at(mid, b, up), col, mat)

    def spindle(self, bone, a, b, d, col, mat="Fabric", over=0.0, name="Detail"):
        """Ellipsoid from a to b: muscle, braid link, strand."""
        mid, length = mul3(add3(a, b), 0.5), math.dist(a, b) + over
        w, t = d if isinstance(d, tuple) else (d, d)
        return self._detail(bone, "Part", name, (w, t, length), look_at(mid, b, (0, 0, 1)), col, mat, mesh=True)

    def ring(self, bone, center, rx, rz, h, t, n, col, mat="Fabric", flare=0.0, start=0.0, sweep=360.0, over=1.12, vary=0.06, drop=0.0, name="Detail"):
        """Panels around an ellipse. Angle 0 is the front (-Z), growing to the right (+X). `flare` opens the hem.
        `drop` staggers hems, `vary` alternates colour so folds read."""
        cx, cy, cz = center
        out = []
        for i in range(n):
            a0, a1 = (math.radians(start + sweep * (i + e) / n) for e in (0, 1))
            am = (a0 + a1) / 2
            p0 = (rx * math.sin(a0), -rz * math.cos(a0))
            p1 = (rx * math.sin(a1), -rz * math.cos(a1))
            w = math.hypot(p1[0] - p0[0], p1[1] - p0[1]) * over
            x, z = (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2
            yaw = math.degrees(math.atan2(p1[0] - p0[0], p1[1] - p0[1])) - 90
            wob = ((i * 7919) % 5 - 2) / 2
            frame = cf(cx + x, cy - abs(wob) * drop / 2, cz + z, ry=yaw) * cf(rx=-flare * 1.0) if False else cf(cx + x, cy - abs(wob) * drop / 2, cz + z, ry=yaw + 180)
            # after the yaw the panel's local -Z points outwards; lean its foot out by `flare`
            out_dir = frame.vec((0, 0, -1))
            if out_dir[0] * math.sin(am) * rx - out_dir[2] * math.cos(am) * rz < 0:
                frame = frame * cf(ry=180)
            frame = frame * cf(rx=flare + wob * vary * 20)
            out.append(self._detail(bone, "Part", name, (w, h + abs(wob) * drop, t), frame, shade(col, 1 + wob * vary), mat))
        return out

    def rope(self, bone, center, d, thick, turns, col, axis="y", pitch=None, name="Rope"):
        """Wound rope around a limb: a stack of slightly tilted discs."""
        pitch = pitch or thick * 0.92
        for i in range(turns):
            off = (i - (turns - 1) / 2) * pitch
            pos = add3(center, {"y": (0, off, 0), "x": (off, 0, 0), "z": (0, 0, off)}[axis])
            tilt = (6 if i % 2 else -5, 0, 5 if i % 3 else -4) if axis == "y" else (0, 5 if i % 2 else -5, 0)
            self.cyl(bone, pos, thick, d * (1 + 0.04 * (i % 3)), shade(col, 1 - 0.09 * (i % 3)), "Fabric", axis, tilt, name)

    def attach(self, bone, name, pos, rot=(0, 0, 0)):
        base = self.bones[bone]
        a = Inst("Attachment", name, CFrame=self.frames[id(base)].inverse() * CF(mul3(pos, self.k), cf(0, 0, 0, *rot).r))
        base.add(a)
        return a

    def count(self):
        return sum(i.cls in ("Part", "WedgePart") for i in self.model.walk())


class Rig(Kit):
    def __init__(self, name, title, k=1.0, shoulder=0.84, hip=0.36):
        super().__init__(name, k)
        self.title = title
        self.sh, self.hx = shoulder, hip
        root = self._part("Part", "HumanoidRootPart", (2, 2, 1), cf(0, 3, 0), (120, 120, 120), "SmoothPlastic", Transparency=1)
        root["CanCollide"] = True
        root["CanQuery"] = True
        root["CanTouch"] = True
        root["CastShadow"] = False
        self.model.add(root)
        self.model["PrimaryPart"] = root
        self.bones["HumanoidRootPart"] = root
        self.model.add(Inst("Humanoid", "Humanoid", RigType="R15", HipHeight=2 * k, RequiresNeck=False,
                            BreakJointsOnDeath=False, AutomaticScalingEnabled=False, DisplayDistanceType="None",
                            HealthDisplayType="AlwaysOff", NameDisplayDistance=0, HealthDisplayDistance=0,
                            MaxHealth=100, Health=100, AutoJumpEnabled=False))
        # Where each joint sits at rest.
        s, h = shoulder, hip
        self.joint_pos = {
            "Root": (0, 2.85, 0), "Waist": (0, 3.15, 0), "Neck": (0, 4.55, 0),
            "RightShoulder": (s, 4.3, 0), "RightElbow": (s, 3.32, 0), "RightWrist": (s, 2.42, 0),
            "LeftShoulder": (-s, 4.3, 0), "LeftElbow": (-s, 3.32, 0), "LeftWrist": (-s, 2.42, 0),
            "RightHip": (h, 2.78, 0), "RightKnee": (h, 1.55, 0), "RightAnkle": (h, 0.36, 0),
            "LeftHip": (-h, 2.78, 0), "LeftKnee": (-h, 1.55, 0), "LeftAnkle": (-h, 0.36, 0),
        }

    def hand(self, side):
        """Centre of the closed fist."""
        return (self.sh * side, 2.2, -0.02)

    def bone(self, joint, center, size, col, mat, mesh=(1, 1, 1), hidden=False):
        parent, child = JOINTS.get(joint) or self.extra[joint]
        k = self.k
        p = self._part("Part", child, size, cf(*center), col, mat, mesh=mesh or None)
        p["CanQuery"] = True
        if hidden:
            p["Transparency"] = 1
        base = self.bones[parent]
        j = mul3(self.joint_pos[joint], k)
        a, b = self.frames[id(base)].p, self.frames[id(p)].p
        p.add(Inst("Motor6D", joint, Part0=base, Part1=p, C0=CF([j[i] - a[i] for i in range(3)]), C1=CF([j[i] - b[i] for i in range(3)])))
        self.bones[child] = p
        self.model.add(p)
        return p

    extra: dict[str, tuple[str, str]] = {}

    def extra_bone(self, joint, parent, child, at, center, size, col, mat, mesh=None):
        """A joint outside R15 (cloak panels). The animator swings these."""
        self.extra = {**self.extra, joint: (parent, child)}
        self.joint_pos[joint] = at
        p = self.bone(joint, center, size, col, mat, mesh)
        p["Massless"] = True
        p["CanQuery"] = False
        return p

    def hold(self, weapon: "Kit", name="Weapon"):
        """Puts a weapon in the right hand, joined the same way the server does it."""
        handle = weapon.model["PrimaryPart"]
        hand = self.bones["RightHand"]
        grip = hand.find("Grip")["CFrame"]
        hgrip = handle.find("Grip")["CFrame"]
        move = self.frames[id(hand)] * grip * hgrip.inverse() * weapon.frames[id(handle)].inverse()
        for i in weapon.model.walk():
            if "CFrame" in i.props and i.cls != "Attachment":
                i["CFrame"] = move * i["CFrame"]
        hand.add(Inst("Motor6D", "WeaponGrip", Part0=hand, Part1=handle, C0=grip, C1=hgrip))
        weapon.model.name = name
        self.model.add(weapon.model)

    def finish(self):
        self.model.attrs["Rig"] = self.model.name
        self.model.attrs["Title"] = self.title
        return self.model
