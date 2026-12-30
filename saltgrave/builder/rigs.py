"""Characters and weapons, built from parts. See rigkit.py for the modelling verbs.

    build_rigs()    -> Folder "Rigs"    {Ylva, Draugr, Shieldman, Hallvard}
    build_weapons() -> Folder "Weapons" {Axe, Oar}
"""
from __future__ import annotations

import math

from .rbxlx import Inst, cf
from .rigkit import Kit, Rig, shade

IRON = (98, 98, 102)
IRON_DARK = (62, 60, 62)
RUST = (104, 72, 54)
EDGE = (168, 172, 176)
ASH = (128, 100, 70)
OAK = (92, 70, 50)
LEATHER = (74, 52, 38)
LEATHER_DARK = (48, 36, 30)
LINEN = (150, 140, 120)
ROPE = (124, 113, 92)
BARNACLE = (178, 174, 160)
KELP = (52, 62, 40)
ICE = (196, 214, 222)


# -- weapons ------------------------------------------------------------------
def _handle(kit: Kit, length, back, w, h, col):
    """Octagonal haft along Z. Grip is the origin; `back` studs lie behind the hand."""
    z = back - length / 2
    p = kit._part("Part", "Handle", (w, h, length), cf(0, 0, z), col, "Wood")
    p["Massless"] = True
    kit.model.add(p)
    kit.model["PrimaryPart"] = p
    kit.bones["Handle"] = p
    kit.attach("Handle", "Grip", (0, 0, 0))
    kit.box("Handle", (0, 0, z), (w * 0.98, h * 0.98, length * 0.995), shade(col, 0.92), "Wood", (0, 0, 45), "Haft")
    return p


def _axe(name="Axe", length=2.75, back=0.72, worn=1.0, k=1.0) -> Kit:
    kit = Kit(name, k)
    _handle(kit, length, back, 0.14, 0.19, shade(ASH, worn))
    H, tip = "Handle", back - length
    head = tip + 0.2
    # Carving: a knotted line cut into both cheeks of the haft.
    for i in range(5):
        z = -0.42 - i * 0.2
        kit.box(H, (0, 0, z), (0.175, 0.035, 0.2), shade(OAK, 0.55), "Wood", (38 if i % 2 else -38, 0, 0), "Carving")
    for z in (-0.32, -1.42):
        kit.cyl(H, (0, 0, z), 0.05, 0.23, shade(OAK, 0.6), "Wood", "z", name="Carving")
    # Leather where the hand sits, and a swell at the end so it does not slip.
    for i in range(4):
        kit.cyl(H, (0, 0, 0.24 - i * 0.15), 0.13, 0.225 + 0.012 * (i % 2), shade(LEATHER, 1 - 0.12 * (i % 2)), "Leather", "z", (0, 4, 0), "GripWrap")
    kit.ell(H, (0, 0, back - 0.03), (0.22, 0.27, 0.2), shade(ASH, 0.8 * worn), "Wood", name="Pommel")
    # Head: socket, neck, bearded bit, bright edge.
    iron = "CorrodedMetal" if worn < 0.9 else "Metal"
    kit.box(H, (0, 0, head), (0.22, 0.29, 0.3), IRON_DARK, iron, name="AxeSocket")
    kit.box(H, (0, 0.17, head), (0.17, 0.1, 0.22), IRON, iron, name="AxePoll")
    kit.box(H, (0, 0.02, tip - 0.02), (0.1, 0.14, 0.08), shade(OAK, 0.7), "Wood", name="HaftTip")
    kit.box(H, (0, -0.27, head), (0.14, 0.34, 0.24), IRON, iron, name="AxeNeck")
    # A fan of forged strips from the neck out to the cutting edge.
    pts = [(-0.5, head - 0.24), (-0.57, head - 0.13), (-0.61, head + 0.01), (-0.61, head + 0.15), (-0.58, head + 0.28), (-0.51, head + 0.39)]
    for i, ((y0, z0), (y1, z1)) in enumerate(zip(pts, pts[1:])):
        kit.slab(H, (0, -0.24, head - 0.05 + 0.045 * i), (0, (y0 + y1) / 2, (z0 + z1) / 2), 0.17, 0.08 - 0.004 * i, shade(IRON, 1 - 0.04 * (i % 2)), iron, 0.02, (1, 0, 0), "AxeBit")
    for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
        kit.slab(H, (0, y0, z0), (0, y1, z1), 0.17, 0.045, EDGE if worn >= 0.9 else shade(RUST, 1.35), "Metal", 0.03, (1, 0, 0), "AxeEdge")
    for s in (1, -1):  # an inlaid ring and stroke, the smith's mark
        kit.cyl(H, (0.05 * s, -0.42, head + 0.05), 0.03, 0.13, shade(IRON_DARK, 0.8), "Metal", "x", name="Inlay")
        kit.cyl(H, (0.125 * s, 0, head), 0.03, 0.1, IRON, "Metal", "x", name="Rivet")
    kit.attach(H, "TrailA", (0, -0.61, head + 0.1))
    kit.attach(H, "TrailB", (0, 0.1, head))
    kit.attach(H, "OffGrip", (0, 0, 0.5))
    return kit


def _oar(name="Oar", k=1.0, length=6.6, back=1.75, drowned=False) -> Kit:
    kit = Kit(name, k)
    wood = shade(ASH, 0.72) if drowned else shade(ASH, 0.84)
    _handle(kit, length - 1.6, back, 0.18, 0.2, wood)
    H, tip = "Handle", back - length
    root = tip + 1.95
    # Blade: a long leaf, wide in Y so the narrow side cuts.
    kit.box(H, (0, 0, root + 0.05), (0.2, 0.34, 0.5), wood, "Wood", name="BladeRoot")
    kit.box(H, (0, 0, tip + 0.95), (0.13, 0.62, 1.55), shade(wood, 0.95), "WoodPlanks", name="Blade")
    kit.box(H, (0, 0, tip + 0.95), (0.19, 0.12, 1.75), shade(wood, 0.8), "Wood", name="BladeRidge")
    kit.wedge(H, (0, 0.24, root - 0.02), (0.13, 0.16, 0.42), wood, "Wood", (0, 180, 0), "BladeShoulder")
    kit.wedge(H, (0, -0.24, root - 0.02), (0.13, 0.16, 0.42), wood, "Wood", (0, 180, 180), "BladeShoulder")
    kit.wedge(H, (0, 0.155, tip + 0.09), (0.13, 0.31, 0.2), wood, "Wood", (0, 0, 0), "BladeTip")
    kit.wedge(H, (0, -0.155, tip + 0.09), (0.13, 0.31, 0.2), wood, "Wood", (0, 0, 180), "BladeTip")
    # Iron shoe that keeps the split blade together.
    for z in (tip + 0.35, tip + 1.25):
        kit.box(H, (0, 0, z), (0.17, 0.66, 0.1), RUST if drowned else IRON, "CorrodedMetal", name="BladeBand")
    for y in (0.31, -0.31):
        kit.box(H, (0, y, tip + 0.85), (0.16, 0.06, 1.15), IRON, "CorrodedMetal", name="BladeRim")
        kit.cyl(H, (0, y * 0.7, tip + 0.35), 0.2, 0.07, IRON_DARK, "Metal", "x", name="Rivet")
        kit.cyl(H, (0, y * 0.7, tip + 1.25), 0.2, 0.07, IRON_DARK, "Metal", "x", name="Rivet")
    # Haft: rope for the hands, carved rings, a tarred collar where the rowlock wore it.
    kit.rope(H, (0, 0, 0), 0.27, 0.09, 6, ROPE, "z", name="GripRope")
    kit.rope(H, (0, 0, 1.05), 0.27, 0.09, 5, ROPE, "z", name="GripRope")
    kit.cyl(H, (0, 0, -1.35), 0.55, 0.26, LEATHER_DARK, "Leather", "z", name="Collar")
    for z in (-0.6, -0.72, -1.95, -2.07):
        kit.cyl(H, (0, 0, z), 0.05, 0.255, shade(wood, 0.55), "Wood", "z", name="Carving")
    kit.ell(H, (0, 0, back), (0.27, 0.27, 0.34), shade(wood, 0.85), "Wood", name="Pommel")
    for i in range(4):  # tally of crossings
        kit.box(H, (0, 0, -0.85 - i * 0.09), (0.21, 0.16, 0.025), shade(wood, 0.45), "Wood", (12, 0, 0), "Tally")
    if drowned:
        for i, (y, z) in enumerate(((0.12, -2.4), (-0.1, -2.62), (0.2, tip + 1.6), (-0.22, tip + 0.75), (0.1, tip + 0.6))):
            s = 1 if i % 2 else -1
            kit.ell(H, (0.09 * s, y, z), (0.12, 0.13, 0.13), BARNACLE, "Limestone", name="Barnacle")
        kit.slab(H, (0, -0.1, -2.2), (0.02, -0.75, -2.32), 0.14, 0.03, KELP, "Fabric", up=(1, 0, 0), name="Kelp")
        kit.slab(H, (0, -0.3, tip + 1.0), (0.03, -0.95, tip + 1.12), 0.12, 0.03, shade(KELP, 0.8), "Fabric", up=(1, 0, 0), name="Kelp")
    kit.attach(H, "TrailA", (0, 0, tip))
    kit.attach(H, "TrailB", (0, 0, tip + 1.9))
    kit.attach(H, "OffGrip", (0, 0, 1.05))
    return kit


# -- body pieces shared by the four -------------------------------------------
def _fist(r: Rig, side, skin, mat="SmoothPlastic", size=1.0):
    """Closed hand around an axis along Z. Palm on the outside, fingers curl inwards."""
    b = "RightHand" if side > 0 else "LeftHand"
    x, y, z = r.hand(side)
    s = size
    for i in range(4):
        zz = z - 0.135 * s + i * 0.09 * s
        r.ell(b, (x + 0.02 * side, y - 0.13 * s, zz), (0.27 * s, 0.13 * s, 0.1 * s), shade(skin, 0.98 - 0.02 * i), mat, name="Finger")
    r.ell(b, (x - 0.12 * side * s, y - 0.05 * s, z), (0.1 * s, 0.2 * s, 0.4 * s), shade(skin, 0.94), mat, name="FingerTips")
    r.spindle(b, (x + 0.03 * side, y + 0.1 * s, z - 0.13 * s), (x - 0.12 * side * s, y + 0.06 * s, z - 0.2 * s), 0.12 * s, skin, mat, 0.08, "Thumb")


def _arms(r: Rig, up, low, up_col, low_col, skin, up_mat="Fabric", low_mat="Fabric", hand_mat="SmoothPlastic", hand=1.0):
    """Named arm parts plus joint balls. up/low are (width, depth) of the two halves."""
    for side, n in ((1, "Right"), (-1, "Left")):
        x = r.sh * side
        r.bone(n + "Shoulder", (x, 3.82, 0), (up[0], 1.12, up[1]), up_col, up_mat, (1.02, 1.1, 1.02))
        r.bone(n + "Elbow", (x, 2.88, 0), (low[0], 1.0, low[1]), low_col, low_mat, (1.02, 1.12, 1.02))
        r.bone(n + "Wrist", (x, 2.22, 0), (0.3 * hand, 0.4 * hand, 0.42 * hand), skin, hand_mat, (0.95, 1.05, 1))
        r.ell(n + "UpperArm", (x - 0.02 * side, 4.27, 0), (up[0] * 1.22, up[0] * 1.2, up[1] * 1.2), up_col, up_mat, name="ShoulderCap")
        r.ball(n + "LowerArm", (x, 3.32, 0), min(up) * 0.9, shade(low_col, 0.96), low_mat, "ElbowJoint")
        r.ball(n + "Hand", (x, 2.42, 0), min(low) * 0.72, skin, hand_mat, "WristJoint")
        r.attach(n + "Hand", "Grip" if side > 0 else "OffGrip", r.hand(side))
        _fist(r, side, skin, hand_mat, hand)


def _legs(r: Rig, up, low, up_col, low_col, boot, up_mat="Fabric", low_mat="Fabric", foot=(0.4, 1.0)):
    for side, n in ((1, "Right"), (-1, "Left")):
        x = r.hx * side
        r.bone(n + "Hip", (x, 2.17, 0), (up[0], 1.3, up[1]), up_col, up_mat, (1.02, 1.12, 1.02))
        r.bone(n + "Knee", (x, 0.98, 0), (low[0], 1.24, low[1]), low_col, low_mat, (1.02, 1.12, 1.02))
        r.bone(n + "Ankle", (x, 0.18, -0.16), (foot[0], 0.36, foot[1]), boot, "Leather", (1, 1, 1))
        r.ball(n + "LowerLeg", (x, 1.55, 0), min(up) * 0.86, shade(up_col, 0.95), up_mat, "KneeJoint")
        r.ell(n + "LowerLeg", (x, 1.18, 0.05), (low[0] * 1.02, 0.7, low[1] * 1.08), low_col, low_mat, name="Calf")
        r.ball(n + "Foot", (x, 0.36, 0.02), min(low) * 0.95, boot, "Leather", "AnkleJoint")


def _boots(r: Rig, col, top=0.95, cuff=0.52, strap=LEATHER_DARK, foot=0.4):
    for side, n in ((1, "Right"), (-1, "Left")):
        x = r.hx * side
        r.box(n + "Foot", (x, 0.04, -0.14), (foot * 0.88, 0.08, 0.9), shade(col, 0.55), "Leather", name="BootSole")
        r.ell(n + "Foot", (x, 0.13, -0.42), (foot * 1.02, 0.25, 0.5), shade(col, 0.95), "Leather", name="BootToe")
        r.cyl(n + "Foot", (x, 0.27, -0.12), 0.07, foot * 0.98, strap, "Leather", "y", (62, 0, 0), "BootStrap")
        r.cyl(n + "LowerLeg", (x, (0.36 + top) / 2, 0.02), top - 0.3, cuff * 0.86, col, "Leather", name="BootShaft")
        r.cyl(n + "LowerLeg", (x, top, 0.02), 0.12, cuff, shade(col, 1.18), "Leather", "y", (4, 0, 3 * side), "BootCuff")


def _wraps(r: Rig, bone, x, y0, y1, d0, d1, n, col, name="LegWrap"):
    for i in range(n):
        t = i / max(1, n - 1)
        r.cyl(bone, (x, y0 + (y1 - y0) * t, 0.02), abs(y1 - y0) / n * 1.25, d0 + (d1 - d0) * t, shade(col, 1 - 0.1 * (i % 2)), "Fabric", "y", (9 if i % 2 else -7, 0, 6), name)


def _barnacles(r: Rig, bone, spots, size=0.13):
    for i, p in enumerate(spots):
        d = size * (0.75 + 0.25 * ((i * 5) % 4) / 2)
        r.ell(bone, p, (d, d * 0.95, d), shade(BARNACLE, 0.86 + 0.07 * (i % 3)), "Limestone", name="Barnacle")


def _face(r: Rig, skin, z=-0.4, eye=(38, 44, 50), brow=(90, 70, 50), dead=False, w=1.0, nose=1.0):
    H = "Head"
    r.ell(H, (0, 4.72, -0.13), (0.46 * w, 0.4, 0.5), skin, "SmoothPlastic", name="Jaw")
    r.spindle(H, (0, 5.07, z - 0.01), (0, 4.89, z - 0.1 * nose), (0.12 * nose, 0.13 * nose), shade(skin, 0.98), "SmoothPlastic", 0.06, "Nose")
    r.ell(H, (0, 4.87, z - 0.045), (0.17 * nose, 0.1 * nose, 0.13 * nose), shade(skin, 0.95), "SmoothPlastic", name="Nose")
    for s in (1, -1):
        r.ell(H, (0.15 * s, 5.03, z + 0.035), (0.19, 0.13, 0.12), shade(skin, 0.42 if dead else 0.68), "SmoothPlastic", name="EyeSocket")
        r.ell(H, (0.145 * s, 5.03, z - 0.005), (0.09, 0.055 if not dead else 0.07, 0.07), eye, "Neon" if dead else "SmoothPlastic", name="Eye")
        r.ell(H, (0.16 * s, 5.115, z + 0.005), (0.2, 0.045, 0.1), brow, "Fabric", (0, 0, -3 * s if not dead else 10 * s), "Brow")
        r.ell(H, (0.19 * s, 4.88, z + 0.1), (0.2, 0.24, 0.22), shade(skin, 0.9 if dead else 1.02), "SmoothPlastic", name="Cheek")
    r.ell(H, (0, 4.755, z + 0.03), (0.2, 0.07 if dead else 0.035, 0.08), shade(skin, 0.4 if dead else 0.66), "SmoothPlastic", name="Mouth")


def _belt(r: Rig, y, rx, rz, col, h=0.15, buckle=IRON):
    r.ring("LowerTorso", (0, y, 0), rx, rz, h, 0.07, 8, col, "Leather", vary=0.03, name="Belt")
    r.box("LowerTorso", (0.02, y, -rz - 0.05), (0.2, 0.2, 0.06), buckle, "Metal", name="Buckle")
    r.box("LowerTorso", (0.02, y, -rz - 0.085), (0.1, 0.1, 0.03), shade(buckle, 0.45), "Metal", name="Buckle")


def _skirt(r: Rig, col, rx, rz, top, hem, flare=9, n=5, mat="Fabric"):
    """Tunic hem. Side panels ride on the thighs so they part when a leg moves."""
    h, y = top - hem, (top + hem) / 2
    for side, bone in ((1, "RightUpperLeg"), (-1, "LeftUpperLeg")):
        start = 8 if side > 0 else 188
        r.ring(bone, (0, y, 0), rx, rz, h, 0.07, n, col, mat, flare, start, 164, 1.25, 0.08, 0.14, "TunicHem")
    for z in (-1, 1):
        r.box("LowerTorso", (0, top - 0.24, z * rz * 0.95), (0.42, 0.5, 0.07), shade(col, 0.88), mat, (-flare * 0.5 * z, 0, 0), "TunicFront" if z < 0 else "TunicBack")


def _cloak(r: Rig, col, top, widths, lengths, z, mat="Fabric", torn=False, folds=5):
    """Three hinged rows of folds down the back. Joints Cloak1..3 are swung by the animator."""
    y = top
    parent = "UpperTorso"
    for i, (w, ln) in enumerate(zip(widths, lengths), 1):
        name, zz = f"CloakPanel{i}", z + 0.05 * i
        r.extra_bone(f"Cloak{i}", parent, name, (0, y, zz), (0, y - ln / 2, zz), (w, ln * 1.06, 0.07), shade(col, 0.8), mat)
        for f in range(folds):
            u = (f - (folds - 1) / 2) / ((folds - 1) / 2)
            cut = 0.32 * ((f * 3 + i) % 4) / 3 * ln if torn and i == 3 else 0.05 * (f % 2)
            r.box(name, (u * w * 0.44, y - (ln - cut) / 2, zz + 0.03 - 0.16 * u * u + 0.05 * (f % 2)), (w / folds * 1.35, (ln - cut) * 1.1, 0.1),
                  shade(col, (1.0, 0.86, 1.08, 0.9, 0.98)[(f + i) % 5]), mat, (0, -26 * u, 2.5 * u), "CloakFold")
        parent, y = name, y - ln


# -- the four -----------------------------------------------------------------
def ylva() -> Inst:
    wool, cloak, skin, hair = (66, 74, 80), (84, 82, 76), (200, 168, 146), (124, 94, 66)
    r = Rig("Ylva", "Ylva", shoulder=0.76, hip=0.33)
    r.bone("Root", (0, 2.86, 0), (0.98, 0.72, 0.66), wool, "Fabric", (1.04, 1.2, 1.04))
    r.bone("Waist", (0, 3.82, 0), (1.22, 1.4, 0.74), wool, "Fabric", (1.04, 1.14, 1.02))
    r.bone("Neck", (0, 4.98, -0.05), (0.66, 0.84, 0.72), skin, "SmoothPlastic", (1, 1, 1))
    _arms(r, (0.4, 0.42), (0.36, 0.38), wool, shade(LINEN, 0.8), LEATHER, hand_mat="Leather")
    _legs(r, (0.5, 0.54), (0.38, 0.42), (62, 58, 54), shade(LINEN, 0.62), LEATHER)
    T, H = "UpperTorso", "Head"
    # Body: leather jerkin over wool, laced at the front.
    r.ell(T, (0, 3.42, 0), (1.0, 0.95, 0.7), wool, name="TunicWaist")
    r.ell(T, (0, 3.98, -0.05), (1.16, 0.92, 0.76), LEATHER, "Leather", name="Jerkin")
    r.ell(T, (0, 3.5, -0.03), (1.03, 0.8, 0.74), shade(LEATHER, 0.92), "Leather", name="Jerkin")
    for i in range(4):
        y = 3.4 + i * 0.17
        r.slab(T, (-0.09, y, -0.41 - 0.008 * i), (0.09, y + 0.09, -0.41 - 0.008 * i), 0.03, 0.03, LINEN, name="Lace")
    r.cyl(T, (0, 4.55, -0.03), 0.34, 0.36, skin, "SmoothPlastic", name="Throat")
    r.ring(T, (0, 4.5, -0.02), 0.27, 0.27, 0.16, 0.07, 8, shade(LINEN, 0.9), flare=14, name="Collar")
    r.slab(T, (0.42, 4.3, -0.33), (-0.44, 3.2, -0.37), 0.13, 0.05, shade(LEATHER_DARK, 1.1), "Leather", 0.05, (0, 0, -1), "ChestStrap")
    # Sleeve hems and rowing gloves worn pale across the palm.
    for side, n in ((1, "Right"), (-1, "Left")):
        x = r.sh * side
        r.cyl(n + "UpperArm", (x, 3.44, 0), 0.16, 0.47, shade(wool, 0.85), "Fabric", "y", (0, 0, 5 * side), "SleeveHem")
        _wraps(r, n + "LowerArm", x, 3.05, 2.72, 0.42, 0.38, 3, LINEN, "ArmWrap")
        r.cyl(n + "LowerArm", (x, 2.55, 0), 0.24, 0.38, LEATHER, "Leather", "y", (0, 0, 4 * side), "GloveCuff")
        r.box(n + "Hand", (x - 0.16 * side, 2.17, -0.02), (0.02, 0.13, 0.3), shade(LINEN, 0.8), "Leather", name="GloveWear")
        _wraps(r, n + "LowerLeg", r.hx * side, 1.42, 0.98, 0.48, 0.47, 4, shade(LINEN, 0.66))
    _boots(r, LEATHER, 0.8, 0.5)
    _skirt(r, wool, 0.56, 0.42, 2.95, 1.82, 8)
    _belt(r, 3.02, 0.54, 0.39, LEATHER_DARK)
    # What a ferrywoman carries: horn, knife, a coil of line.
    r.spindle("LowerTorso", (-0.62, 2.95, -0.1), (-0.66, 2.62, -0.3), (0.2, 0.2), (188, 172, 140), "SmoothPlastic", 0.06, "Horn")
    r.spindle("LowerTorso", (-0.66, 2.66, -0.27), (-0.6, 2.52, -0.48), (0.12, 0.12), (120, 100, 74), "SmoothPlastic", 0.05, "Horn")
    r.slab("LowerTorso", (0.6, 3.0, -0.12), (0.64, 2.42, 0.02), 0.13, 0.07, LEATHER_DARK, "Leather", up=(1, 0, 0), name="KnifeSheath")
    r.cyl("LowerTorso", (0.59, 3.1, -0.14), 0.24, 0.08, ASH, "Wood", "y", (12, 0, 0), "KnifeHandle")
    for i in range(3):
        r.cyl("LowerTorso", (0.36 + 0.03 * i, 2.76 - 0.02 * i, 0.44 + 0.03 * i), 0.06, 0.42 - 0.05 * i, shade(ROPE, 1 - 0.12 * i), "Fabric", "z", (0, 18, 0), "RopeCoil")
    # Face, hair under the hood, one long braid over the left shoulder.
    _face(r, skin, z=-0.375, eye=(58, 84, 92), brow=shade(hair, 0.7), nose=0.72)
    r.ell(H, (0, 4.77, -0.352), (0.16, 0.045, 0.07), (168, 112, 100), "SmoothPlastic", name="Lip")
    for s in (1, -1):
        r.spindle(H, (0.02 * s, 5.38, -0.33), (0.27 * s, 5.2, -0.33), (0.16, 0.12), hair, "Fabric", 0.1, "Hair")
        r.spindle(H, (0.27 * s, 5.24, -0.32), (0.31 * s, 4.86, -0.27), (0.12, 0.12), shade(hair, 0.86), "Fabric", 0.08, "Hair")
    pts = [(-0.27, 4.6, -0.28), (-0.31, 4.45, -0.4), (-0.33, 4.29, -0.46), (-0.34, 4.12, -0.49), (-0.34, 3.95, -0.5), (-0.33, 3.79, -0.49), (-0.32, 3.64, -0.47), (-0.31, 3.5, -0.45)]
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        d = 0.2 - 0.012 * i
        r.spindle(T, (a[0] + 0.03 * (-1) ** i, a[1], a[2]), (b[0] - 0.03 * (-1) ** i, b[1], b[2]), (d, d * 0.8), shade(hair, 1.0 if i % 2 else 0.84), "Fabric", 0.1, "Braid")
    r.cyl(T, (-0.31, 3.49, -0.45), 0.09, 0.13, LEATHER_DARK, "Leather", name="BraidTie")
    r.spindle(T, (-0.31, 3.46, -0.45), (-0.31, 3.3, -0.43), 0.1, hair, "Fabric", 0.04, "Braid")
    # Hood: a deep shell with a rolled rim.
    r.ell(H, (0, 5.05, 0.1), (0.9, 1.06, 0.9), cloak, name="Hood")
    r.ell(H, (0, 5.22, 0.22), (0.72, 0.8, 0.86), shade(cloak, 0.92), rot=(-24, 0, 0), name="Hood")
    rim = [(-0.36, 4.62), (-0.42, 4.86), (-0.42, 5.1), (-0.36, 5.32), (-0.21, 5.49), (0, 5.555), (0.21, 5.49), (0.36, 5.32), (0.42, 5.1), (0.42, 4.86), (0.36, 4.62)]
    for i, (a, b) in enumerate(zip(rim, rim[1:])):
        za, zb = (-0.2 - 0.12 * max(0, (p[1] - 4.62)) for p in (a, b))
        r.spindle(H, (a[0], a[1], za), (b[0], b[1], zb), (0.15, 0.2), shade(cloak, 1.1 - 0.05 * (i % 2)), "Fabric", 0.13, "HoodRim")
    # Mantle and cloak.
    for s in (1, -1):
        r.ell(T, (0.5 * s, 4.42, 0.02), (0.86, 0.46, 0.86), cloak, rot=(0, 0, -26 * s), name="Mantle")
        r.ell(T, (0.24 * s, 4.44, -0.27), (0.5, 0.26, 0.3), shade(cloak, 0.92), rot=(0, 18 * s, -20 * s), name="Mantle")
        r.slab(T, (0.52 * s, 4.42, 0.3), (0.62 * s, 3.4, 0.38), 0.34, 0.08, shade(cloak, 0.9), up=(0.5 * s, 0, 1), name="Mantle")
    r.ell(T, (0, 4.46, 0.24), (1.02, 0.42, 0.52), shade(cloak, 0.95), name="Mantle")
    r.ring(T, (0, 4.6, 0.06), 0.36, 0.34, 0.2, 0.1, 9, shade(cloak, 1.05), flare=-24, start=50, sweep=260, name="MantleCollar")
    _cloak(r, cloak, 4.34, (1.15, 1.36, 1.52), (1.05, 0.98, 0.86), 0.4)
    # The one iron clasp.
    r.cyl(T, (0.13, 4.38, -0.42), 0.06, 0.24, IRON, "Metal", "z", (12, 0, 0), "Clasp")
    r.cyl(T, (0.13, 4.385, -0.45), 0.05, 0.14, IRON_DARK, "Metal", "z", (12, 0, 0), "Clasp")
    r.tube(T, (-0.02, 4.28, -0.455), (0.3, 4.47, -0.445), 0.035, shade(IRON, 1.2), "Metal", name="ClaspPin")
    r.attach(T, "LanternAttachment", (-0.5, 3.35, -0.5))
    return r.finish()


def draugr() -> Inst:
    skin, wool, hair = (138, 148, 142), (56, 60, 54), (40, 42, 36)
    r = Rig("Draugr", "Rower", shoulder=0.76, hip=0.33)
    r.bone("Root", (0, 2.86, 0), (0.86, 0.7, 0.56), wool, "Fabric", (1.05, 1.2, 1.05))
    r.bone("Waist", (0, 3.84, 0.03), (1.12, 1.36, 0.62), shade(skin, 0.55), "Sandstone", (0.98, 1.06, 0.96))
    r.bone("Neck", (0, 4.98, -0.05), (0.6, 0.82, 0.7), skin, "SmoothPlastic", (1, 1, 1))
    _arms(r, (0.31, 0.33), (0.27, 0.29), skin, shade(skin, 0.94), shade(skin, 0.9), "SmoothPlastic", "SmoothPlastic", hand=1.02)
    _legs(r, (0.42, 0.45), (0.33, 0.35), shade(wool, 0.8), skin, shade(LEATHER_DARK, 0.9), low_mat="SmoothPlastic")
    T, H = "UpperTorso", "Head"
    # Ribs over a hollow chest, spine showing behind.
    bone = shade(skin, 1.18)
    r.box(T, (0, 4.02, -0.33), (0.11, 0.62, 0.07), bone, "Sandstone", (-4, 0, 0), "Sternum")
    for i in range(5):
        y, w = 4.24 - i * 0.16, 0.46 - 0.009 * i * i
        for s in (1, -1):
            r.spindle(T, (0.04 * s, y, -0.355 + 0.01 * i), (w * 0.78 * s, y + 0.03, -0.27), (0.085, 0.075), bone, "SmoothPlastic", 0.06, "Rib")
            r.spindle(T, (w * 0.74 * s, y + 0.03, -0.28), (w * 1.1 * s, y + 0.12, 0.05), (0.085, 0.075), shade(bone, 0.93), "SmoothPlastic", 0.07, "Rib")
    for i in range(5):
        r.ell(T, (0, 4.4 - i * 0.24, 0.33), (0.13, 0.15, 0.13), bone, "SmoothPlastic", name="Spine")
    r.ell(T, (0, 3.32, 0.01), (0.74, 0.62, 0.46), shade(skin, 0.72), "SmoothPlastic", name="Belly")
    for s in (1, -1):
        r.spindle(T, (0.06 * s, 4.42, -0.26), (0.7 * s, 4.45, -0.06), (0.11, 0.11), bone, "SmoothPlastic", 0.05, "Collarbone")
        r.ell(T, (0.36 * s, 4.3, 0.12), (0.62, 0.5, 0.46), skin, "SmoothPlastic", rot=(0, 0, -14 * s), name="Shoulder")
    r.cyl(T, (0, 4.55, -0.04), 0.36, 0.27, shade(skin, 0.9), "SmoothPlastic", name="Throat")
    # What is left of the tunic: one shoulder, one side, heavy with water.
    r.ell(T, (-0.4, 4.36, 0.02), (0.68, 0.5, 0.72), wool, rot=(0, 0, 16), name="TornTunic")
    r.slab(T, (-0.5, 4.4, -0.3), (0.2, 3.35, -0.36), 0.42, 0.06, wool, up=(0, 0, -1), name="TornTunic")
    r.slab(T, (-0.52, 4.2, -0.24), (-0.4, 3.25, -0.28), 0.36, 0.06, shade(wool, 0.86), up=(-0.4, 0, -1), name="TornTunic")
    r.slab(T, (-0.35, 4.45, 0.33), (0.1, 3.2, 0.34), 0.62, 0.06, shade(wool, 0.9), name="TornTunic")
    r.ring(T, (0, 3.3, 0), 0.43, 0.32, 0.42, 0.06, 9, wool, vary=0.1, drop=0.16, name="TornTunic")
    r.cyl("LeftUpperArm", (-0.76, 3.98, 0), 0.5, 0.42, wool, "Fabric", "y", (0, 0, -4), "TornSleeve")
    for i, (x, z, ln) in enumerate(((-0.93, 0.05, 0.42), (-0.8, -0.17, 0.3), (-0.72, 0.18, 0.36))):
        r.slab("LeftUpperArm", (x, 3.78, z), (x * 1.01, 3.78 - ln, z), 0.16, 0.04, shade(wool, 0.85 + 0.1 * i), up=(1, 0, 0) if i == 0 else (0, 0, 1), name="TornSleeve")
    _skirt(r, wool, 0.5, 0.36, 2.95, 1.78, 7)
    r.rope("LowerTorso", (0, 3.02, 0), 0.92, 0.09, 2, ROPE, name="RopeBelt")
    r.tube("LowerTorso", (0.18, 3.0, -0.44), (0.24, 2.5, -0.46), 0.07, shade(ROPE, 0.8), name="RopeEnd")
    # Barefoot on one side, one boot left.
    r.cyl("RightLowerLeg", (0.33, 0.66, 0.02), 0.6, 0.4, shade(LEATHER_DARK, 0.9), "Leather", name="BootShaft")
    r.cyl("RightLowerLeg", (0.33, 0.95, 0.02), 0.1, 0.46, LEATHER_DARK, "Leather", "y", (7, 0, 5), "BootCuff")
    _wraps(r, "LeftLowerLeg", -0.33, 1.2, 0.75, 0.38, 0.35, 3, shade(LINEN, 0.55))
    # Weed and barnacles.
    for a, b in (((-0.3, 4.56, -0.3), (-0.22, 3.75, -0.42)), ((-0.1, 4.55, 0.32), (0.05, 3.6, 0.42)), ((0.35, 4.5, 0.2), (0.44, 3.8, 0.34))):
        r.slab(T, a, b, 0.12, 0.03, KELP, name="Kelp")
    r.slab("RightLowerArm", (0.88, 2.95, 0), (0.93, 2.35, 0.03), 0.1, 0.03, shade(KELP, 0.85), up=(1, 0, 0), name="Kelp")
    _barnacles(r, T, [(-0.62, 4.52, 0.05), (-0.52, 4.58, -0.12), (-0.7, 4.42, -0.14), (-0.42, 4.6, 0.12), (-0.3, 3.9, 0.36), (-0.18, 4.02, 0.37)])
    _barnacles(r, "RightUpperLeg", [(0.6, 2.5, -0.1), (0.62, 2.36, 0.04), (0.58, 2.42, -0.22)])
    # Head: lank wet hair, slack jaw, a cold light far back in the eyes.
    _face(r, skin, z=-0.365, eye=(142, 182, 190), brow=shade(skin, 0.7), dead=True, w=0.94)
    r.ell(H, (0, 5.2, 0.03), (0.66, 0.52, 0.76), hair, name="Hair")
    for i, (x, z, y1) in enumerate(((-0.3, -0.22, 4.55), (-0.34, 0.0, 4.35), (-0.24, 0.24, 4.3), (0, 0.32, 4.25), (0.24, 0.24, 4.35), (0.34, 0.0, 4.5), (0.3, -0.2, 4.78), (0.1, -0.33, 5.05))):
        r.spindle(H, (x * 0.85, 5.3, z * 0.8), (x * 1.12, y1, z * 1.12), (0.18, 0.1), shade(hair, 0.85 + 0.12 * (i % 3)), "Fabric", 0.08, "Hair")
    r.spindle(H, (-0.12, 4.66, -0.36), (-0.14, 4.35, -0.34), (0.12, 0.08), shade(hair, 1.2), name="Beard")
    r.spindle(H, (0.08, 4.66, -0.37), (0.06, 4.28, -0.35), (0.14, 0.08), hair, name="Beard")
    r.hold(_axe("Weapon", length=2.2, back=0.55, worn=0.7))
    return r.finish()


def _shield(r: Rig):
    """Round board shield, its face away from the back of the left hand (-X at rest)."""
    b = "LeftHand"
    x, y, z = r.hand(-1)
    x -= 0.3
    rad, n = 1.22, 7
    red, pale = (112, 48, 40), (164, 152, 128)
    for i in range(n):
        u = (i - (n - 1) / 2) * (2 * rad / n)
        h = 2 * math.sqrt(max(0.05, rad * rad - (abs(u) + 0.14) ** 2))
        col = red if i in (0, 1, 4, 5) else pale
        r.box(b, (x, y, z + u), (0.09, h, 2 * rad / n * 0.96), shade(col, 0.88 + 0.06 * ((i * 3) % 4)), "WoodPlanks", name="ShieldBoard")
    ring = [(x, y + rad * math.cos(math.tau * i / 12), z + rad * math.sin(math.tau * i / 12)) for i in range(13)]
    for i, (p0, p1) in enumerate(zip(ring, ring[1:])):  # rawhide rim
        r.tube(b, p0, p1, 0.13, shade(LEATHER, 0.95 + 0.1 * (i % 2)), "Leather", 0.04, "ShieldRim")
    r.cyl(b, (x - 0.06, y, z), 0.05, 0.74, IRON_DARK, "CorrodedMetal", "x", name="ShieldBossPlate")
    r.ell(b, (x - 0.09, y, z), (0.4, 0.54, 0.54), IRON, "CorrodedMetal", name="ShieldBoss")
    for i in range(6):
        a = math.tau * i / 6
        r.ball(b, (x - 0.09, y + 0.31 * math.cos(a), z + 0.31 * math.sin(a)), 0.08, shade(IRON, 1.15), "Metal", "ShieldRivet")
    r.box(b, (x + 0.1, y, z), (0.08, 0.14, 2.0), shade(OAK, 0.8), "Wood", name="ShieldBrace")
    # An old axe bite in the boards.
    r.box(b, (x - 0.045, y + 0.62, z - 0.45), (0.03, 0.4, 0.05), shade(OAK, 0.4), "Wood", (24, 0, 0), "ShieldScar")
    r.attach(b, "ShieldFace", (x - 0.1, y, z), (0, 90, 0))


def shieldman() -> Inst:
    skin, wool = (146, 150, 142), (78, 58, 50)
    r = Rig("Shieldman", "Shield-Rower", k=1.03, shoulder=0.84, hip=0.35)
    r.bone("Root", (0, 2.86, 0), (1.06, 0.72, 0.72), wool, "Fabric", (1.05, 1.2, 1.05))
    r.bone("Waist", (0, 3.82, 0), (1.34, 1.4, 0.84), shade(IRON_DARK, 1.0), "CorrodedMetal", (1.02, 1.12, 1.0))
    r.bone("Neck", (0, 4.98, -0.05), (0.66, 0.84, 0.72), skin, "SmoothPlastic")
    _arms(r, (0.43, 0.45), (0.36, 0.38), wool, shade(LEATHER, 0.9), skin, low_mat="Leather")
    _legs(r, (0.53, 0.56), (0.4, 0.43), (58, 54, 48), (66, 60, 52), LEATHER_DARK)
    T, H = "UpperTorso", "Head"
    # Coat of plates: rows of small iron scales, some gone.
    for row in range(3):
        y = 4.18 - row * 0.34
        r.ring(T, (0, y, 0), 0.66 - 0.035 * row, 0.44 - 0.012 * row, 0.38, 0.055, 11, shade(IRON, 0.9 - 0.07 * (row % 2)), "CorrodedMetal", 7, 6 * row, 360, 0.93, 0.1, 0.03, "ArmourPlate")
    r.ell(T, (0, 3.35, 0), (1.12, 0.8, 0.76), wool, name="TunicWaist")
    for s in (1, -1):
        r.ell(T, (0.4 * s, 4.4, 0), (0.74, 0.44, 0.86), LEATHER, "Leather", rot=(0, 0, -20 * s), name="Mantle")
        r.slab(T, (0.38 * s, 4.52, -0.2), (0.36 * s, 4.0, -0.47), 0.14, 0.05, LEATHER_DARK, "Leather", up=(0, 0.3, -1), name="ArmourStrap")
        n = "Right" if s > 0 else "Left"
        x = r.sh * s
        r.cyl(n + "UpperArm", (x, 3.5, 0), 0.18, 0.5, shade(wool, 0.8), "Fabric", "y", (0, 0, 4 * s), "SleeveHem")
        r.ell(n + "UpperArm", (x + 0.05 * s, 4.18, 0), (0.56, 0.5, 0.58), LEATHER_DARK, "Leather", rot=(0, 0, 14 * s), name="Pauldron")
        for i in range(3):
            r.cyl(n + "LowerArm", (x, 3.0 - 0.2 * i, 0), 0.06, 0.42 - 0.02 * i, IRON_DARK, "CorrodedMetal", name="BracerBand")
        _wraps(r, n + "LowerLeg", r.hx * s, 1.4, 1.0, 0.5, 0.48, 3, shade(LINEN, 0.5))
    r.cyl(T, (0, 4.55, -0.03), 0.36, 0.36, shade(skin, 0.9), "SmoothPlastic", name="Throat")
    _boots(r, LEATHER_DARK, 0.84, 0.52)
    _skirt(r, wool, 0.6, 0.46, 2.95, 1.75, 8)
    _belt(r, 3.02, 0.58, 0.44, LEATHER_DARK, 0.18, RUST)
    # Helm: banded iron cap, nose guard, ring curtain. Plain, no horns.
    _face(r, skin, z=-0.375, eye=(142, 182, 190), brow=shade(skin, 0.6), dead=True)
    r.ell(H, (0, 5.24, -0.02), (0.8, 0.78, 0.86), IRON, "CorrodedMetal", name="HelmBowl")
    r.ring(H, (0, 5.2, -0.03), 0.39, 0.42, 0.13, 0.06, 12, IRON_DARK, "CorrodedMetal", vary=0.03, name="HelmRim")
    for across in (0, 1):
        for t in range(-2, 2):
            p = [(math.sin(math.radians(q * 34)) * 0.4, 5.24 + math.cos(math.radians(q * 34)) * 0.4) for q in (t, t + 1)]
            q0, q1 = ((c, y, -0.02) if across else (0, y, -0.02 + c * 1.08) for c, y in p)
            r.slab(H, q0, q1, 0.12, 0.05, IRON_DARK, "CorrodedMetal", 0.04, (0, 1, 0.01), "HelmBand")
    r.ell(H, (0, 5.65, -0.02), (0.16, 0.12, 0.16), IRON, "Metal", name="HelmCrown")
    r.box(H, (0, 5.02, -0.47), (0.09, 0.34, 0.06), IRON, "CorrodedMetal", (-6, 0, 0), "HelmNasal")
    r.ring(H, (0, 4.88, 0.03), 0.39, 0.4, 0.52, 0.06, 9, shade(IRON_DARK, 0.9), "DiamondPlate", 5, 55, 250, 1.1, 0.06, 0.05, "Aventail")
    r.spindle(H, (0, 4.68, -0.36), (0.02, 4.28, -0.38), (0.34, 0.16), (70, 66, 56), name="Beard")
    r.spindle(H, (-0.12, 4.7, -0.32), (-0.14, 4.4, -0.36), (0.2, 0.14), (84, 78, 64), name="Beard")
    r.spindle(H, (0.13, 4.7, -0.32), (0.15, 4.36, -0.36), (0.2, 0.14), (60, 56, 48), name="Beard")
    _barnacles(r, H, [(0.26, 5.42, -0.22), (0.33, 5.3, -0.14), (0.2, 5.52, -0.1)], 0.12)
    _barnacles(r, T, [(-0.5, 4.56, 0.1), (-0.6, 4.5, -0.05), (0.45, 3.7, -0.4), (0.53, 3.8, -0.33)])
    r.slab(T, (0.3, 4.56, 0.3), (0.36, 3.5, 0.5), 0.14, 0.03, KELP, name="Kelp")
    _shield(r)
    r.hold(_axe("Weapon", length=2.6, back=0.6, worn=0.78))
    return r.finish()


def hallvard() -> Inst:
    skin, wool, cloak, beard = (128, 138, 138), (48, 56, 62), (54, 56, 54), (150, 154, 150)
    r = Rig("Hallvard", "Hallvard, First at the Oar", k=1.5, shoulder=1.0, hip=0.42)
    r.bone("Root", (0, 2.86, 0), (1.3, 0.76, 0.9), wool, "Fabric", (1.05, 1.2, 1.05))
    r.bone("Waist", (0, 3.84, 0.02), (1.72, 1.46, 1.02), wool, "Fabric", (1.04, 1.14, 1.04))
    r.bone("Neck", (0, 5.0, -0.12), (0.66, 0.84, 0.74), skin, "SmoothPlastic")
    _arms(r, (0.56, 0.6), (0.46, 0.5), skin, shade(skin, 0.95), shade(skin, 0.9), "SmoothPlastic", "SmoothPlastic", hand=1.24)
    _legs(r, (0.64, 0.7), (0.5, 0.55), shade(wool, 0.8), (58, 54, 48), LEATHER_DARK, foot=(0.48, 1.12))
    T, H = "UpperTorso", "Head"
    # A rower's back and belly under a split leather coat.
    r.ell(T, (0, 3.4, -0.04), (1.36, 1.0, 1.0), shade(wool, 1.1), name="Belly")
    r.ell(T, (0, 4.14, 0.2), (1.72, 0.95, 0.86), wool, name="Back")
    for s in (1, -1):
        r.ell(T, (0.36 * s, 4.05, -0.24), (0.8, 0.72, 0.7), shade(LEATHER_DARK, 1.15), "Leather", name="Coat")
        r.ell(T, (0.42 * s, 3.55, -0.2), (0.6, 0.95, 0.72), shade(LEATHER_DARK, 1.0), "Leather", name="Coat")
        r.ell(T, (0.55 * s, 4.42, 0.05), (0.95, 0.56, 0.95), cloak, rot=(0, 0, -18 * s), name="Mantle")
        n = "Right" if s > 0 else "Left"
        x = r.sh * s
        r.cyl(n + "UpperArm", (x, 3.98, 0), 0.42, 0.68, shade(wool, 0.9), "Fabric", "y", (0, 0, 5 * s), "Sleeve")
        r.cyl(n + "UpperArm", (x, 3.78, 0), 0.12, 0.72, shade(wool, 0.7), "Fabric", "y", (6, 0, 7 * s), "SleeveHem")
        # Rope wound on the wrists: he tied himself to the oar.
        r.rope(n + "LowerArm", (x, 2.62, 0), 0.52, 0.1, 5, ROPE, name="WristRope")
        r.tube(n + "LowerArm", (x + 0.24 * s, 2.55, 0.08), (x + 0.3 * s, 2.05, 0.14), 0.08, shade(ROPE, 0.85), name="WristRopeEnd")
        r.tube(n + "LowerArm", (x + 0.3 * s, 2.07, 0.14), (x + 0.27 * s, 1.72, 0.1), 0.065, shade(ROPE, 0.7), name="WristRopeEnd")
        _wraps(r, n + "LowerLeg", r.hx * s, 1.42, 1.0, 0.62, 0.6, 3, shade(LINEN, 0.45))
    r.cyl(T, (0, 4.58, -0.08), 0.4, 0.46, shade(skin, 0.9), "SmoothPlastic", name="Throat")
    # Fur collar stiff with rime.
    for i in range(11):
        a = math.radians(48 + i * 26.4)
        px, pz = 0.62 * math.sin(a), 0.03 - 0.46 * math.cos(a)
        r.spindle(T, (px * 0.8, 4.64, pz * 0.8), (px * 1.3, 4.38, pz * 1.35), (0.36, 0.2), shade((104, 100, 92), 0.85 + 0.15 * (i % 3)), "Fabric", 0.1, "FurCollar")
        if i % 2 == 0:
            r.ell(T, (px * 1.05, 4.6, pz * 1.05), (0.24, 0.1, 0.2), (214, 222, 226), "Snow", name="Rime")
    _boots(r, LEATHER_DARK, 0.86, 0.62, foot=0.48)
    _skirt(r, wool, 0.72, 0.56, 2.95, 1.6, 8, 6)
    r.ring("LowerTorso", (0, 3.02, 0), 0.7, 0.55, 0.24, 0.1, 12, ROPE, vary=0.08, name="RopeBelt")
    r.tube("LowerTorso", (-0.3, 3.0, -0.6), (-0.36, 2.3, -0.64), 0.09, shade(ROPE, 0.85), name="RopeEnd")
    r.ball("LowerTorso", (-0.36, 2.28, -0.64), 0.17, ROPE, name="RopeKnot")
    # A child's wooden boat on a cord. He carried it out and back.
    r.tube("LowerTorso", (0.3, 2.98, -0.6), (0.34, 2.62, -0.66), 0.04, LINEN, name="ToyBoatCord")
    r.ell("LowerTorso", (0.34, 2.54, -0.68), (0.34, 0.13, 0.14), ASH, "Wood", (0, 0, 8), "ToyBoat")
    r.box("LowerTorso", (0.34, 2.66, -0.68), (0.03, 0.2, 0.03), OAK, "Wood", (0, 0, 8), "ToyBoat")
    _cloak(r, cloak, 4.4, (1.55, 1.75, 1.85), (1.15, 1.05, 0.9), 0.56, torn=True, folds=6)
    # Head.
    _face(r, skin, z=-0.45, eye=(150, 190, 200), brow=beard, dead=True, w=1.05)
    for s in (1, -1):
        r.spindle(H, (0.08 * s, 5.13, -0.5), (0.27 * s, 5.14, -0.42), (0.12, 0.12), shade(beard, 1.05), "Fabric", 0.08, "Brow")
        r.spindle(H, (0.03 * s, 4.82, -0.52), (0.26 * s, 4.66, -0.46), (0.14, 0.12), beard, "Fabric", 0.08, "Moustache")
    # Beard in locks, ice at the tips.
    locks = ((-0.27, -0.32, 4.35, 0.2), (-0.17, -0.42, 4.05, 0.22), (-0.06, -0.47, 3.85, 0.24), (0.08, -0.47, 3.78, 0.24), (0.2, -0.41, 4.02, 0.22), (0.29, -0.3, 4.32, 0.2))
    for i, (x, z, y1, w) in enumerate(locks):
        r.spindle(H, (x, 4.78, z), (x * 1.25, y1, z - 0.16), (w, 0.2), shade(beard, 0.84 + 0.1 * (i % 3)), "Fabric", 0.1, "Beard")
        r.spindle(H, (x * 1.25, y1 + 0.06, z - 0.16), (x * 1.28, y1 - 0.18, z - 0.16), 0.08, ICE, "Ice", name="Icicle")
    r.ell(H, (0, 4.62, -0.32), (0.56, 0.42, 0.36), shade(beard, 0.8), name="Beard")
    for i, (x, z) in enumerate(((-0.33, 0.02), (-0.28, 0.22), (0, 0.34), (0.28, 0.22), (0.34, 0.02))):
        r.spindle(H, (x * 0.9, 5.2, z * 0.9), (x * 1.25, 4.45, z * 1.2), (0.24, 0.14), shade(beard, 0.62 + 0.08 * (i % 2)), "Fabric", 0.1, "Hair")
    # Broken helm: whole on his right, torn open above the left eye.
    r.ell(H, (0, 5.24, -0.04), (0.72, 0.6, 0.78), shade(beard, 0.6), name="Hair")
    r.ell(H, (0.1, 5.29, -0.07), (0.68, 0.68, 0.86), IRON, "CorrodedMetal", (0, 0, -7), "HelmBowl")
    r.ring(H, (0, 5.2, -0.09), 0.39, 0.43, 0.15, 0.07, 9, IRON_DARK, "CorrodedMetal", vary=0.04, start=-20, sweep=255, name="HelmRim")
    r.slab(H, (0.02, 5.3, -0.5), (0.05, 5.66, -0.18), 0.13, 0.06, IRON_DARK, "CorrodedMetal", 0.04, (0, 1, -1), "HelmBand")
    r.slab(H, (0.05, 5.66, -0.2), (0.05, 5.45, 0.3), 0.13, 0.06, IRON_DARK, "CorrodedMetal", 0.04, (0, 1, 0.5), "HelmBand")
    r.box(H, (0.02, 5.03, -0.57), (0.1, 0.34, 0.06), IRON, "CorrodedMetal", (-5, 0, 6), "HelmNasal")
    r.box(H, (0.37, 4.88, -0.2), (0.06, 0.46, 0.32), IRON, "CorrodedMetal", (0, 0, 5), "HelmCheekguard")
    for x, y, z, a in ((-0.13, 5.55, -0.32, 30), (-0.22, 5.58, -0.08, 50), (-0.2, 5.54, 0.14, 20)):
        r.wedge(H, (x, y, z), (0.05, 0.2, 0.17), shade(RUST, 0.95), "CorrodedMetal", (a, 80, 25), "HelmShard")
    r.ell(H, (0.12, 5.62, 0.02), (0.36, 0.1, 0.44), (214, 222, 226), "Snow", (0, 0, -10), "Rime")
    _barnacles(r, H, [(0.38, 5.36, -0.18), (0.42, 5.26, -0.05), (0.36, 5.45, 0.0)], 0.13)
    _barnacles(r, T, [(-0.72, 4.62, -0.18), (-0.84, 4.56, -0.02), (-0.8, 4.52, -0.26), (0.62, 3.72, -0.42), (0.55, 3.6, -0.48)], 0.17)
    _barnacles(r, "RightUpperArm", [(1.28, 4.2, 0.08), (1.3, 4.06, -0.05), (1.25, 4.1, 0.2)], 0.15)
    r.slab(T, (-0.5, 4.6, -0.42), (-0.42, 3.5, -0.62), 0.16, 0.035, KELP, up=(0, 0, -1), name="Kelp")
    r.slab("LeftUpperArm", (-1.28, 4.1, 0), (-1.34, 3.35, 0.04), 0.14, 0.03, shade(KELP, 0.9), up=(1, 0, 0), name="Kelp")
    r.hold(_oar("Weapon", k=1.5, drowned=True))
    r.model.attrs["IsBoss"] = True
    return r.finish()


def build_rigs() -> Inst:
    return Inst("Folder", "Rigs", [ylva(), draugr(), shieldman(), hallvard()])


def build_weapons() -> Inst:
    return Inst("Folder", "Weapons", [_axe().model, _oar().model])


def parts_of(model: Inst):
    return [i for i in model.walk() if i.cls in ("Part", "WedgePart")]


def describe() -> str:
    """docs/RIGS.md, so the mesh sculptor and the docs never drift from the code."""
    out = ["# Rig part list", "",
           "Generated by `python3 -m builder.rigs`. Studs, at rest: ground y=0, facing -Z, arms hanging, +X right.",
           "`center` is the part centre in that space (the HumanoidRootPart centre is at (0, 3k, 0)). Part rotation is identity for",
           "all limb parts, cloak panels and `Handle`, so a mesh laid over a limb needs no turn.",
           "Every detail is a direct child of the Model with attribute `Limb` = the part it is welded to (Weld `Weld` inside it).",
           "Weapons carried by a rig are a child Model `Weapon`; its details are welded to `Handle`. The Shieldman's shield is the `Shield*`",
           "parts, welded to `LeftHand`; its face looks along the attachment `LeftHand.ShieldFace`.",
           "To lay a mesh over a limb: hide the limb and the details whose `Limb` matches, then weld the mesh to the limb.",
           "`CloakPanel1..3` hang on extra Motor6Ds `Cloak1..3` (UpperTorso, then each other) which the animator swings.", ""]
    fmt = lambda v: " ".join(f"{x:.2f}" for x in v)
    for folder in (build_rigs(), build_weapons()):
        for m in folder.children:
            ps = parts_of(m)
            out += [f"## {folder.name}/{m.name} ({len(ps)} parts)", "", "| Limb | size | center | joint at | details welded to it |", "|---|---|---|---|---|"]
            for p in ps:
                if "Limb" in p.attrs:
                    continue
                joint = next((i for i in p.children if i.cls == "Motor6D" and i["Part1"] is p), None)
                at = fmt((joint["C1"].p[i] + p["CFrame"].p[i] for i in range(3))) if joint else "-"
                groups: dict[str, list] = {}
                for d in ps:
                    w = d.find("Weld")
                    if w and w["Part0"] is p:
                        groups.setdefault(d.name, []).append(d)
                det = ", ".join(f"{n} x{len(g)}" if len(g) > 1 else n for n, g in groups.items()) or "-"
                out.append(f"| {p.name} | {fmt(p['Size'])} | {fmt(p['CFrame'].p)} | {at} | {det} |")
            out.append("")
            for a in [i for i in m.walk() if i.cls == "Attachment"]:
                owner = next(p for p in ps if a in p.children)
                out.append(f"- Attachment `{owner.name}.{a.name}` local ({fmt(a['CFrame'].p)})")
            out.append("")
    return "\n".join(out)


if __name__ == "__main__":
    from pathlib import Path
    (Path(__file__).resolve().parent.parent / "docs/RIGS.md").write_text(describe())
    for folder in (build_rigs(), build_weapons()):
        for m in folder.children:
            print(m.name, len(parts_of(m)), "parts")
