"""The figures of chapter 1 as blocky avatars: cubic limbs on the R15 joints, faces drawn on the front of a square head.

Faces are SurfaceGuis made of plain Frames, so they need no image upload. Every face here is our own design.
Chapter 2 is in blocky_halls.py, with the same verbs.
"""
from __future__ import annotations

from .rbxlx import Inst
from .rigkit import Rig, shade

LEATHER, LEATHER_DARK, LINEN = (86, 60, 42), (50, 38, 31), (158, 147, 125)
ROPE, IRON, IRON_DARK = (130, 118, 95), (104, 104, 108), (62, 60, 62)
KELP, BARNACLE, ICE, BONE = (52, 64, 40), (182, 178, 164), (200, 218, 226), (190, 174, 142)
PX = 256  # face canvas, pixels each way
HEAD = 1.24
ARM, LEG, WIDE, DEEP = 0.82, 0.9, 1.9, 0.95
H, T, L = "Head", "UpperTorso", "LowerTorso"


# -- faces ---------------------------------------------------------------------
def face(r: Rig, marks, cover=None):
    """`cover` names a box over the head that carries the face instead of the head itself.
    marks: (x, y, w, h, colour[, turn, roundness 0..1]) in canvas pixels, centre based, as the viewer sees it."""
    gui = Inst("SurfaceGui", "Face", Face="Front", SizingMode="FixedSize", CanvasSize=(PX, PX), LightInfluence=0.7, ZOffset=0.02,
               ClipsDescendants=True, ResetOnSpawn=False, MaxDistance=180)
    for i, m in enumerate(marks):
        x, y, w, h, col = m[:5]
        turn, soft = (*m[5:], 0, 0)[:2]
        f = Inst("Frame", f"Mark{i + 1}", AnchorPoint=(0.5, 0.5), Position=(0, round(x), 0, round(y)), Size=(0, round(w), 0, round(h)),
                 BackgroundColor3=col, BorderSizePixel=0, Rotation=turn, ZIndex=i + 1)
        if soft:
            f.add(Inst("UICorner", "Corner", **{f"{c}Radius": (soft / 2, 0) for c in ("TopLeft", "TopRight", "BottomLeft", "BottomRight")}))
        gui.add(f)
    host = r.bones[H] if cover is None else next(p for p in r.model.children if p.name == cover)
    host.add(gui)


def both(*marks):
    """Mirrors marks to the other half of the face."""
    out = []
    for m in marks:
        out += [m, (PX - m[0], *m[1:5], -(m[5] if len(m) > 5 else 0), *(m[6:7]))]
    return out


def eye(x, y, white, iris, pupil, lid, w=42, h=30, look=0, drop=0.3):
    """One eye with a heavy lid; `drop` is how far the lid hangs over it."""
    return [(x, y, w, h, white, 0, 0.45), (x + look, y + 1, h * 0.8, h * 0.94, iris, 0, 1), (x + look, y + 2, h * 0.42, h * 0.5, pupil, 0, 1),
            (x + look + 5, y - 4, 5, 5, (244, 246, 248), 0, 1), (x, y - h / 2 + h * drop / 2 - 1, w + 6, h * drop + 3, lid)]


# -- body ----------------------------------------------------------------------
def body(name, title, k, skin, shirt, sleeve, hand, trouser, shin, boot, mats=()) -> Rig:
    m = dict(shirt="Fabric", sleeve="Fabric", hand="SmoothPlastic", trouser="Fabric", shin="Fabric", boot="Leather")
    m.update(mats)
    r = Rig(name, title, k=k, shoulder=(WIDE + ARM) / 2 + 0.02, hip=LEG / 2 + 0.03)
    r.bone("Root", (0, 2.8, 0), (WIDE, 0.64, DEEP), trouser, m["trouser"], None)
    r.bone("Waist", (0, 3.85, 0), (WIDE, 1.5, DEEP), shirt, m["shirt"], None)
    r.bone("Neck", (0, 4.6 + HEAD / 2, 0), (HEAD, HEAD, HEAD), skin, "SmoothPlastic", None)
    for side, n in ((1, "Right"), (-1, "Left")):
        x, h = r.sh * side, r.hx * side
        r.bone(f"{n}Shoulder", (x, 3.96, 0), (ARM, 1.28, ARM + 0.04), sleeve, m["sleeve"], None)
        r.bone(f"{n}Elbow", (x, 2.87, 0), (ARM - 0.02, 0.94, ARM + 0.02), sleeve, m["sleeve"], None)
        r.bone(f"{n}Wrist", (x, 2.2, 0), (ARM - 0.04, 0.42, ARM), hand, m["hand"], None)
        r.attach(n + "Hand", "Grip" if side > 0 else "OffGrip", (x, 2.2, -0.02))
        r.bone(f"{n}Hip", (h, 2.03, 0), (LEG, 1.1, DEEP - 0.03), trouser, m["trouser"], None)
        r.bone(f"{n}Knee", (h, 0.96, 0), (LEG - 0.02, 1.14, DEEP - 0.05), shin, m["shin"], None)
        r.bone(f"{n}Ankle", (h, 0.2, -0.05), (LEG, 0.4, DEEP + 0.08), boot, m["boot"], None)
        # Round fillers close the corner that opens when a cubic limb bends.
        r.cyl(n + "UpperArm", (x, 3.32, 0), ARM - 0.05, ARM - 0.06, shade(sleeve, 0.92), m["sleeve"], "x", name="ElbowJoint")
        r.cyl(n + "UpperLeg", (h, 1.55, 0), LEG - 0.05, DEEP - 0.12, shade(trouser, 0.92), m["trouser"], "x", name="KneeJoint")
    return r


def band(r, bone, x, y, z, w, h, d, col, mat="Leather", grow=0.05, rot=(0, 0, 0), name="Band"):
    """A strip that wraps a cubic limb."""
    return r.box(bone, (x, y, z), (w + grow, h, d + grow), col, mat, rot, name)


def limbs(r):
    for side, n in ((1, "Right"), (-1, "Left")):
        yield side, n, r.sh * side, r.hx * side


def boots(r, col, top=0.86, strap=True):
    for side, n, _, h in limbs(r):
        band(r, n + "LowerLeg", h, (top + 0.36) / 2, 0, LEG, top - 0.34, DEEP, col, name="BootShaft")
        band(r, n + "LowerLeg", h, top, 0, LEG, 0.14, DEEP, shade(col, 1.22), grow=0.12, name="BootCuff")
        r.box(n + "Foot", (h, 0.04, -0.06), (LEG + 0.06, 0.1, DEEP + 0.2), shade(col, 0.5), "Leather", name="BootSole")
        if strap:
            band(r, n + "Foot", h, 0.3, -0.05, LEG, 0.1, DEEP + 0.08, shade(col, 0.68), rot=(8, 0, 0), name="BootStrap")


def wraps(r, part, col, y0, y1, n, arm=False, name="LegWrap"):
    for side, limb, x, h in limbs(r):
        for i in range(n):
            y = y0 + (y1 - y0) * i / max(n - 1, 1)
            w, d = (ARM, ARM) if arm else (LEG, DEEP - 0.03)
            band(r, limb + part, x if arm else h, y, 0, w, abs(y1 - y0) / n * 0.86, d, shade(col, (1, 0.86, 0.94)[i % 3]), "Fabric",
                 0.05 + 0.02 * (i % 2), (0, 0, (3, -4, 2)[i % 3] * side), name)


def belt(r, col, y=3.04, buckle=IRON, rope=False):
    band(r, L, 0, y, 0, WIDE, 0.2, DEEP, col, "Fabric" if rope else "Leather", 0.08, name="Belt")
    if rope:
        band(r, L, 0, y - 0.13, 0, WIDE, 0.09, DEEP, shade(col, 0.8), "Fabric", 0.1, (0, 0, 2), "Belt")
        r.box(L, (0.3, y - 0.02, -0.54), (0.24, 0.26, 0.14), shade(col, 1.08), "Fabric", (0, 0, 12), "Knot")
        r.box(L, (0.36, y - 0.4, -0.53), (0.1, 0.56, 0.08), shade(col, 0.95), "Fabric", (0, 0, 5), "RopeEnd")
    else:
        r.box(L, (0, y, -0.53), (0.34, 0.28, 0.07), buckle, "Metal", name="Buckle")
        r.box(L, (0, y, -0.56), (0.18, 0.13, 0.05), shade(col, 0.7), "Leather", name="Buckle")


def skirt(r, col, low=1.78, torn=False, mat="Fabric"):
    """Tunic hem: a front and a side panel on each thigh, so it follows the stride."""
    for side, n, _, h in limbs(r):
        for i in range(2):
            cut = (0.0, 0.22, 0.1, 0.3)[(i * 2 + (side > 0)) % 4] if torn else 0
            x = h + (i - 0.5) * LEG * 0.52
            for z, turn in ((-1, -3), (1, 3)):
                r.box(n + "UpperLeg", (x, (2.62 + low + cut) / 2, z * (DEEP / 2 + 0.03)), (LEG * 0.53, 2.62 - low - cut, 0.08),
                      shade(col, 1.0 - 0.1 * ((i + (z > 0)) % 2)), mat, (turn, 0, 0), "TunicHem")
        r.box(n + "UpperLeg", (h + side * (LEG / 2 + 0.02), (2.62 + low) / 2, 0), (0.08, 2.62 - low - (0.15 if torn else 0), DEEP), shade(col, 0.86), mat,
              (0, 0, 3 * side), "TunicHem")


def cloak(r, col, widths, lengths, top=4.42, torn=False):
    """Three hinged slabs. Joints Cloak1..3 are swung by the animator."""
    y, parent = top, T
    for i, (w, ln) in enumerate(zip(widths, lengths), 1):
        name, z = f"CloakPanel{i}", 0.56 + 0.03 * i
        r.extra_bone(f"Cloak{i}", parent, name, (0, y, z), (0, y - ln / 2, z), (w, ln * 1.05, 0.1), col, "Fabric")
        for f in range(4):  # folds
            cut = (0.0, 0.3, 0.12, 0.38)[f] * ln if torn and i == 3 else 0
            r.box(name, (w * (f - 1.5) / 4, y - (ln - cut) / 2, z + 0.06), (w / 4 * 0.72, (ln - cut) * 1.05, 0.09), shade(col, (1.08, 0.88, 1.02, 0.84)[f]), "Fabric", name="CloakFold")
        parent, y = name, y - ln


def barnacles(r, bone, spots, d=0.14):
    for i, p in enumerate(spots):
        s = d * (1, 0.7, 0.85)[i % 3]
        r.box(bone, p, (s, s, s), shade(BARNACLE, 1 - 0.1 * (i % 3)), "Limestone", (18 * i % 40, 25 * i % 45, 12), "Barnacle")


def kelp(r, bone, x, top, z, length, w=0.15, turn=0):
    for i in range(3):
        r.box(bone, (x + (0.03 if i % 2 else -0.02), top - length * (i + 0.5) / 3, z), (w * (1 - 0.18 * i), length / 3 * 1.1, 0.05), shade(KELP, 1.1 - 0.15 * i), "Fabric", (0, turn, (5, -6, 4)[i]), "Kelp")


def hair_cap(r, col, front=0.24, back=0.9, sides=0.62, mat="Fabric"):
    """Square hair: a top slab, a fringe, both sides and the back."""
    t, h = 4.6 + HEAD, HEAD / 2
    r.box(H, (0, t + 0.03, 0.02), (HEAD + 0.12, 0.16, HEAD + 0.12), col, mat, name="Hair")
    r.box(H, (0, t - back / 2, h + 0.04), (HEAD + 0.12, back, 0.14), shade(col, 0.86), mat, name="Hair")
    for s in (1, -1):
        r.box(H, (s * (h + 0.03), t - sides / 2, 0.14), (0.12, sides, HEAD - 0.2), shade(col, 0.92), mat, name="Hair")
    if front:
        for i, (x, w, d) in enumerate(((-0.42, 0.42, 1.0), (0.0, 0.46, 0.7), (0.43, 0.42, 1.2))):
            r.box(H, (x, t - front * d / 2, -h - 0.03), (w, front * d, 0.1), shade(col, (1, 1.1, 0.94)[i]), mat, name="Hair")


# -- the four --------------------------------------------------------------------
def ylva() -> Inst:
    wool, coat, skin, hair = (66, 78, 88), (92, 88, 78), (206, 170, 146), (132, 84, 54)
    r = body("Ylva", "Ylva", 1.0, skin, wool, wool, LEATHER, (58, 54, 52), shade(LINEN, 0.72), LEATHER, dict(hand="Leather"))
    # A leather jerkin, laced, over a wool tunic.
    r.box(T, (0, 3.7, -0.02), (WIDE + 0.06, 1.2, DEEP + 0.08), shade(LEATHER, 0.86), "Leather", name="Jerkin")
    r.box(T, (0, 3.74, -0.51), (0.3, 1.12, 0.05), shade(wool, 0.9), "Fabric", name="JerkinGap")
    for i in range(4):
        for s in (1, -1):
            r.box(T, (0, 3.34 + i * 0.25, -0.55), (0.4, 0.045, 0.04), LINEN, "Fabric", (0, 0, 28 * s), "Lace")
    r.box(T, (0.05, 3.8, -0.56), (0.17, 1.9, 0.05), LEATHER_DARK, "Leather", (0, 0, 44), "ChestStrap")
    belt(r, LEATHER_DARK)
    skirt(r, wool)
    boots(r, LEATHER)
    wraps(r, "LowerLeg", LINEN, 1.42, 1.02, 3)
    wraps(r, "LowerArm", LINEN, 3.08, 2.76, 2, True, "ArmWrap")
    for side, n, x, _ in limbs(r):
        band(r, n + "LowerArm", x, 2.52, 0, ARM, 0.2, ARM, shade(LEATHER, 1.12), grow=0.09, name="GloveCuff")
    # What a ferrywoman carries.
    r.spindle(L, (-1.04, 2.98, -0.12), (-1.1, 2.6, -0.34), (0.24, 0.24), BONE, "SmoothPlastic", 0.06, "Horn")
    r.spindle(L, (-1.1, 2.64, -0.3), (-1.02, 2.48, -0.54), (0.14, 0.14), shade(BONE, 0.64), "SmoothPlastic", 0.05, "Horn")
    r.box(L, (1.03, 2.72, -0.1), (0.1, 0.62, 0.2), LEATHER_DARK, "Leather", (12, 0, 0), "KnifeSheath")
    r.box(L, (1.03, 3.12, -0.18), (0.1, 0.26, 0.12), (128, 100, 70), "Wood", (12, 0, 0), "KnifeHandle")
    for i in range(3):
        r.box(L, (0.5, 2.74 - 0.07 * i, 0.55 + 0.03 * i), (0.6 - 0.08 * i, 0.09, 0.1), shade(ROPE, 1 - 0.12 * i), "Fabric", (0, 0, 6 - 5 * i), "RopeCoil")
    # Shoulder cape and cloak, held by the one iron clasp.
    r.box(T, (0, 4.5, 0.02), (WIDE + 0.24, 0.3, DEEP + 0.24), coat, "Fabric", name="Mantle")
    for s in (1, -1):
        r.box(T, (0.5 * s, 4.28, -0.53), (0.8, 0.34, 0.09), shade(coat, 0.93), "Fabric", (0, 0, 9 * s), "Mantle")
        r.box(("Right" if s > 0 else "Left") + "UpperArm", (r.sh * s, 4.42, 0), (ARM + 0.14, 0.42, ARM + 0.18), shade(coat, 0.97), "Fabric", (0, 0, -4 * s), "MantleSleeve")
    cloak(r, coat, (1.86, 2.0, 2.14), (1.05, 0.98, 0.86))
    r.box(T, (0.02, 4.36, -0.6), (0.28, 0.28, 0.07), IRON, "Metal", (0, 0, 45), "Clasp")
    r.box(T, (0.02, 4.36, -0.64), (0.14, 0.14, 0.05), IRON_DARK, "Metal", (0, 0, 45), "Clasp")
    # Hood: a square shell, open in front, with a rolled rim.
    t, h = 4.6 + HEAD, HEAD / 2
    r.box(H, (0, t + 0.09, 0.08), (HEAD + 0.28, 0.16, HEAD + 0.2), coat, "Fabric", name="Hood")
    r.box(H, (0, t - 0.52, h + 0.1), (HEAD + 0.28, 1.36, 0.16), shade(coat, 0.88), "Fabric", name="Hood")
    r.box(H, (0, t - 0.1, h + 0.26), (0.7, 0.62, 0.22), shade(coat, 0.8), "Fabric", (-18, 0, 0), "Hood")
    for s in (1, -1):
        r.box(H, (s * (h + 0.08), t - 0.54, 0.08), (0.14, 1.32, HEAD + 0.16), shade(coat, 0.94), "Fabric", name="Hood")
        r.box(H, (s * (h + 0.07), t - 0.5, -h - 0.05), (0.2, 1.3, 0.16), shade(coat, 1.12), "Fabric", name="HoodRim")
        r.box(H, (s * (h - 0.11), t - 0.36, -h - 0.02), (0.2, 0.72, 0.08), hair, "Fabric", (0, 0, -5 * s), "Hair")
    r.box(H, (0, t + 0.08, -h - 0.05), (HEAD + 0.34, 0.22, 0.16), shade(coat, 1.12), "Fabric", name="HoodRim")
    r.box(H, (0.18, t - 0.11, -h - 0.03), (0.84, 0.18, 0.09), shade(hair, 1.12), "Fabric", (0, 0, -7), "Hair")
    # One square braid over the left shoulder.
    for i in range(6):
        d = 0.27 - 0.02 * i
        r.box(T, (-0.56, 4.4 - 0.21 * i, -0.66 + 0.01 * i), (d, 0.2, d * 0.8), shade(hair, 1.05 if i % 2 else 0.84), "Fabric", (0, 0, 10 * (-1) ** i), "Braid")
    r.box(T, (-0.56, 3.16, -0.6), (0.2, 0.08, 0.18), LEATHER_DARK, "Leather", name="BraidTie")
    # Tired grey-green eyes, wind-burnt cheeks, and a ferryman's tally inked under one eye.
    lid, brow = shade(skin, 0.86), shade(hair, 0.62)
    face(r, [*both((52, 164, 52, 26, (212, 146, 122), 0, 1)),
             *eye(80, 128, (232, 230, 222), (98, 122, 112), (24, 28, 30), lid, look=2), *eye(176, 128, (232, 230, 222), (98, 122, 112), (24, 28, 30), lid, look=2),
             (78, 98, 50, 10, brow, 5, 0.4), (178, 97, 50, 10, brow, -9, 0.4), *both((82, 150, 34, 4, shade(skin, 0.78), 4, 0.5)),
             (128, 166, 24, 8, shade(skin, 0.82), 0, 0.8), (128, 204, 58, 8, (142, 82, 74), -2, 0.6), (128, 216, 34, 4, shade(skin, 0.84), 0, 0.6),
             *[(192 + 9 * i, 162 + (2 * i), 4, 18, (62, 74, 84), 8) for i in range(4)],
             *[(x, y, 5, 5, (176, 126, 100), 0, 1) for x, y in ((100, 168), (112, 160), (148, 162), (158, 170), (90, 176))]])
    r.attach(T, "LanternAttachment", (-0.5, 3.35, -0.6))
    return r.finish()


def draugr() -> Inst:
    skin, rag, trouser = (142, 158, 150), (62, 66, 52), (54, 50, 42)
    r = body("Draugr", "Rower", 1.0, skin, skin, skin, shade(skin, 0.92), trouser, skin, (66, 48, 38), dict(shirt="SmoothPlastic", sleeve="SmoothPlastic", shin="SmoothPlastic"))
    # Ribs on the bare side, wet wool on the other, and the canvas they were sewn in.
    for i in range(4):
        r.box(T, (0.5, 3.42 + 0.23 * i, -0.49), (0.78, 0.085, 0.07), shade(skin, 1.22), "SmoothPlastic", (0, 0, 6), "Rib")
        r.box(T, (0.5, 3.31 + 0.23 * i, -0.475), (0.7, 0.07, 0.03), shade(skin, 0.5), "SmoothPlastic", (0, 0, 6), "RibGap")
    r.box(T, (-0.5, 3.86, 0), (0.98, 1.5, DEEP + 0.1), rag, "Fabric", name="TornTunic")
    r.box(T, (0.02, 4.42, 0), (1.3, 0.36, DEEP + 0.12), shade(rag, 0.9), "Fabric", (0, 0, -9), "TornTunic")
    for i, (x, ln) in enumerate(((-0.8, 0.34), (-0.42, 0.5), (-0.1, 0.24))):
        r.box(T, (x, 3.12 - ln / 2 + 0.12, -0.54), (0.32, ln, 0.07), shade(rag, 1.08 - 0.12 * i), "Fabric", (0, 0, (3, -4, 5)[i]), "TornTunic")
    r.box("LeftUpperArm", (-r.sh, 4.16, 0), (ARM + 0.08, 0.92, ARM + 0.12), shade(rag, 0.94), "Fabric", name="TornSleeve")
    r.box("LeftUpperArm", (-r.sh - 0.1, 3.62, -0.02), (ARM * 0.5, 0.3, ARM + 0.1), shade(rag, 0.84), "Fabric", (0, 0, 6), "TornSleeve")
    canvas = (150, 142, 118)
    r.box(T, (0.1, 3.72, 0), (WIDE + 0.12, 0.2, DEEP + 0.16), canvas, "Fabric", (0, 0, 24), "Canvas")
    for i in range(4):
        r.box(T, (-0.55 + 0.42 * i, 3.45 + 0.187 * i, -0.575), (0.04, 0.24, 0.03), (60, 50, 40), "Fabric", (0, 0, 24), "Stitch")
    belt(r, ROPE, rope=True)
    skirt(r, shade(rag, 0.86), 1.66, True)
    boots(r, (66, 48, 38), 0.7, False)
    wraps(r, "LowerLeg", (96, 88, 68), 1.4, 1.04, 2)
    kelp(r, T, -0.72, 4.62, -0.6, 1.3)
    kelp(r, "RightLowerArm", 1.0, 3.2, -0.44, 0.9, 0.12)
    barnacles(r, T, [(-0.9, 4.3, -0.52), (-0.74, 4.42, -0.54), (-0.95, 4.12, -0.5), (0.86, 3.3, 0.44)])
    barnacles(r, "RightUpperLeg", [(0.92, 2.2, -0.3), (0.94, 2.02, -0.2), (0.93, 2.1, -0.44)], 0.12)
    # Lank wet hair in square strands.
    hair = (46, 46, 38)
    hair_cap(r, hair, 0.2, 1.2, 0.5)
    for i, (x, ln) in enumerate(((-0.56, 1.06), (-0.4, 0.62), (0.44, 0.5), (0.58, 0.96))):
        r.box(H, (x, 5.8 - ln / 2, -0.66), (0.13, ln, 0.07), shade(hair, 1.2 - 0.14 * (i % 2)), "Fabric", (0, 0, (2, -3, 3, -2)[i]), "Hair")
    kelp(r, H, 0.3, 5.92, -0.7, 0.8, 0.1)
    # Drowned eyes and a mouth that somebody once closed with sail thread.
    hollow, thread = shade(skin, 0.52), (52, 44, 36)
    face(r, [*both((78, 126, 66, 52, hollow, 0, 0.7), (78, 128, 36, 26, (212, 224, 220), 0, 0.9), (80, 129, 12, 12, (150, 172, 172), 0, 1), (76, 100, 54, 9, shade(skin, 0.42), 10, 0.4),
                   (52, 182, 14, 52, shade(skin, 0.76), 8, 0.6)),
             (128, 164, 22, 16, hollow, 0, 0.6), (128, 208, 92, 14, (40, 44, 42), 3, 0.5),
             *[(92 + 18 * i, 208 + (i - 2), 4, 30, thread, (6, -8, 4, -5, 9)[i]) for i in range(5)],
             (182, 70, 60, 5, shade(skin, 0.66), 24, 0.5)])
    from .rigs import axe
    r.hold(axe("Weapon", 2.2, 0.55, 0.62))
    return r.finish()


def helmet(r, col, broken=False):
    t, h = 4.6 + HEAD, HEAD / 2
    r.box(H, (0, t + 0.02, 0), (HEAD + 0.2, 0.34, HEAD + 0.2), col, "CorrodedMetal", name="Helm")
    r.box(H, (0, t + 0.27, 0), (HEAD - 0.12, 0.2, HEAD - 0.12), shade(col, 1.08), "CorrodedMetal", name="Helm")
    r.box(H, (0, t - 0.14, 0), (HEAD + 0.28, 0.13, HEAD + 0.28), shade(col, 0.7), "Metal", name="HelmBand")
    if not broken:
        r.box(H, (0, t + 0.2, 0), (0.16, 0.36, HEAD + 0.24), shade(col, 0.74), "Metal", name="HelmRidge")
        r.box(H, (0, t + 0.41, 0), (0.2, 0.14, 0.2), shade(col, 0.8), "Metal", name="HelmKnob")
    r.box(H, (0, t - 0.44, -h - 0.09), (0.17, 0.6, 0.1), shade(col, 0.78), "Metal", name="NoseGuard")
    for s in (1, -1):
        for z in (-0.4, 0, 0.4):
            r.box(H, (s * (h + 0.15), t - 0.14, z), (0.05, 0.08, 0.08), shade(col, 1.3), "Metal", name="Rivet")


def shieldman() -> Inst:
    skin, coat, scale = (134, 146, 140), (98, 58, 44), (92, 88, 86)
    r = body("Shieldman", "Shield-Rower", 1.045, skin, coat, coat, shade(skin, 0.95), (56, 46, 42), shade(LINEN, 0.55), LEATHER_DARK, dict(shirt="Leather", sleeve="Leather"))
    for row in range(5):  # square scale armour, some plates gone
        for i in range(5):
            if (row * 5 + i) in (7, 18):
                continue
            x = (i - 2) * 0.37 + (0.08 if row % 2 else -0.02)
            for z in (-1, 1):
                r.box(T, (x, 4.32 - row * 0.25, z * 0.52), (0.35, 0.3, 0.06), shade(scale, 0.82 + 0.07 * ((row * 3 + i * 2) % 5)), "CorrodedMetal", (-5 * z, 0, 0), "ArmourPlate")
    for side, n, x, _ in limbs(r):
        for i in range(3):
            band(r, n + "UpperArm", x, 4.52 - 0.22 * i, 0, ARM, 0.24, ARM + 0.04, shade(LEATHER, 1.05 - 0.14 * i), grow=0.2 - 0.05 * i, name="Pauldron")
        band(r, n + "LowerArm", x, 2.84, 0, ARM, 0.5, ARM, shade(LEATHER, 0.8), grow=0.08, name="Bracer")
        for dy in (-0.16, 0.16):
            band(r, n + "LowerArm", x, 2.84 + dy, 0, ARM, 0.07, ARM, IRON, "Metal", 0.12, name="BracerRing")
    belt(r, LEATHER_DARK)
    skirt(r, shade(coat, 0.82), 1.7, mat="Leather")
    boots(r, LEATHER_DARK, 0.8)
    wraps(r, "LowerLeg", (120, 108, 84), 1.42, 1.0, 3)
    barnacles(r, T, [(0.7, 3.5, -0.58), (0.84, 3.4, -0.56), (0.62, 3.36, -0.58)])
    kelp(r, T, 0.6, 4.5, -0.6, 1.1)
    helmet(r, (104, 92, 84))
    for i in range(6):  # mail curtain
        r.box(H, (-0.55 + 0.22 * i, 5.22, 0.72), (0.2, 0.9, 0.07), shade(IRON, 0.7 + 0.08 * (i % 3)), "DiamondPlate", name="Aventail")
    for s in (1, -1):
        r.box(H, (s * 0.72, 5.26, 0.22), (0.07, 0.84, 0.94), shade(IRON, 0.74), "DiamondPlate", name="Aventail")
    beard = (120, 98, 68)
    r.box(H, (0, 4.72, -0.66), (0.94, 0.34, 0.12), beard, "Fabric", name="Beard")
    for i, x in enumerate((-0.3, 0, 0.3)):
        r.box(H, (x, 4.46 - 0.05 * (i % 2), -0.66), (0.24, 0.32, 0.12), shade(beard, 0.86 + 0.08 * i), "Fabric", (0, 0, (5, 0, -5)[i]), "Beard")
    hollow = shade(skin, 0.55)
    face(r, [*both((78, 132, 60, 34, hollow, 0, 0.6), (80, 134, 34, 16, (206, 214, 200), 0, 0.8), (84, 134, 10, 12, (96, 112, 110), 0, 1), (76, 110, 60, 12, (82, 66, 48), 14, 0.3),
                   (66, 168, 40, 5, shade(skin, 0.74), 20, 0.5)),
             (128, 196, 60, 9, (52, 48, 46), 0, 0.4), (52, 150, 6, 60, shade(skin, 1.25), 14, 0.5)])
    from .rigs import axe, shield
    r.hold(axe("Weapon", 2.45, 0.6, 0.7))
    shield(r, -(ARM / 2 - 0.12))
    return r.finish()


def hallvard() -> Inst:
    skin, coat, rime, vest = (150, 166, 172), (58, 62, 66), (206, 214, 216), (84, 56, 42)
    r = body("Hallvard", "Hallvard, First at the Oar", 1.36, skin, coat, skin, shade(skin, 0.95), (50, 50, 54), shade(LINEN, 0.55), LEATHER_DARK, dict(sleeve="SmoothPlastic"))
    r.box(T, (0, 3.74, 0), (WIDE + 0.08, 1.24, DEEP + 0.1), vest, "Leather", name="Vest")
    r.box(T, (0, 3.74, -0.535), (0.34, 1.16, 0.05), shade(coat, 0.9), "Fabric", name="VestGap")
    for i in range(3):  # bone toggles
        r.box(T, (0, 3.36 + 0.34 * i, -0.58), (0.5, 0.07, 0.07), BONE, "SmoothPlastic", (0, 0, (4, -3, 5)[i]), "Toggle")
    # A helmsman's collar of square fur, white with rime.
    for z, n in ((-0.56, 7), (0.58, 7)):
        for i in range(n):
            r.box(T, ((i - 3) * 0.33, 4.46 - 0.05 * (i % 2), z), (0.32, 0.42, 0.2), shade((112, 98, 80), 0.8 + 0.12 * (i % 3)), "Fabric", (0, 0, 7 * (-1) ** i), "Fur")
            if i % 2 == 0:
                r.box(T, ((i - 3) * 0.33, 4.66, z), (0.3, 0.07, 0.22), rime, "Snow", (0, 0, 7), "Rime")
    for side, n, x, _ in limbs(r):
        r.box(n + "UpperArm", (x, 4.36, 0), (ARM + 0.1, 0.62, ARM + 0.14), shade(coat, 0.9), "Fabric", name="TornSleeve")
        r.box(n + "UpperArm", (x + 0.12 * side, 3.98, -0.04), (ARM * 0.55, 0.3, ARM + 0.12), shade(coat, 0.78), "Fabric", (0, 0, 7 * side), "TornSleeve")
        for i in range(4):  # rope he bound himself to the helm with
            band(r, n + "LowerArm", x, 2.56 + 0.12 * i, 0, ARM, 0.1, ARM, shade(ROPE, (1, 0.82, 0.92)[i % 3]), "Fabric", 0.12, (0, 0, (4, -4)[i % 2]), "WristRope")
        r.box(n + "LowerArm", (x + 0.2 * side, 2.28, -0.48), (0.1, 0.62, 0.08), shade(ROPE, 0.9), "Fabric", (0, 0, 5 * side), "WristRope")
    belt(r, ROPE, rope=True)
    skirt(r, coat, 1.7, True)
    boots(r, LEATHER_DARK, 0.84)
    wraps(r, "LowerLeg", (112, 100, 78), 1.42, 1.04, 3)
    cloak(r, (60, 58, 54), (1.84, 1.98, 2.1), (1.05, 0.98, 0.84), torn=True)
    # A toy boat on the belt: his son's.
    r.box(L, (-0.5, 2.7, -0.58), (0.36, 0.1, 0.13), (150, 112, 72), "Wood", (0, 0, -4), "ToyBoat")
    r.box(L, (-0.5, 2.84, -0.58), (0.03, 0.22, 0.03), (120, 90, 60), "Wood", (0, 0, -4), "ToyBoat")
    r.box(L, (-0.45, 2.85, -0.58), (0.12, 0.13, 0.02), LINEN, "Fabric", (0, 0, -4), "ToyBoat")
    barnacles(r, "RightUpperArm", [(1.85, 4.3, 0.1), (1.87, 4.14, -0.06), (1.86, 4.2, 0.26)], 0.16)
    barnacles(r, T, [(-0.8, 3.44, -0.56), (-0.7, 3.3, -0.57), (-0.86, 3.28, -0.55)], 0.13)
    kelp(r, "LeftUpperArm", -1.5, 4.2, -0.5, 1.1)
    # Helm split on one side, long hair and a square beard hung with ice.
    helmet(r, (88, 82, 80), True)
    r.box(H, (0.42, 6.06, -0.3), (0.1, 0.5, 0.7), (40, 38, 38), "CorrodedMetal", (14, 0, 26), "HelmSplit")
    t = 4.6 + HEAD
    for i in range(5):
        r.box(H, (-0.52 + 0.26 * i, t - 0.78, 0.7), (0.23, 1.2 - 0.12 * (i % 2), 0.12), shade(rime, 0.76 + 0.07 * (i % 3)), "Fabric", name="Hair")
    for s in (1, -1):
        r.box(H, (s * 0.7, t - 0.66, 0.16), (0.11, 0.96, 0.8), shade(rime, 0.8), "Fabric", name="Hair")
    r.box(H, (0, 4.78, -0.68), (1.12, 0.42, 0.18), shade(rime, 0.94), "Fabric", name="Beard")
    for s in (1, -1):
        r.box(H, (s * 0.25, 5.02, -0.7), (0.46, 0.14, 0.14), rime, "Fabric", (0, 0, -13 * s), "Moustache")
    for i, (x, ln) in enumerate(((-0.42, 0.42), (-0.21, 0.66), (0, 0.84), (0.21, 0.62), (0.42, 0.46))):
        r.box(H, (x, 4.6 - ln / 2, -0.7), (0.2, ln, 0.16), shade(rime, 0.82 + 0.08 * (i % 3)), "Fabric", name="Beard")
        r.box(H, (x, 4.6 - ln - 0.1, -0.7), (0.07, 0.24, 0.07), ICE, "Ice", name="Icicle")
    # Pale kind eyes, a deep frown line, and tears that froze.
    hollow, old = shade(skin, 0.62), shade(skin, 0.78)
    face(r, [*both((78, 122, 62, 44, hollow, 0, 0.7), (78, 126, 40, 24, (226, 236, 240), 0, 0.8), (81, 127, 20, 21, (92, 158, 190), 0, 1), (81, 127, 8, 9, (34, 52, 66), 0, 1),
                   (76, 98, 64, 15, (198, 206, 208), -11, 0.3), (70, 148, 44, 5, old, 8, 0.5), (92, 162, 7, 30, (190, 220, 234), 2, 0.8), (76, 158, 5, 20, (190, 220, 234), 0, 0.8),
                   (112, 88, 5, 26, old, 8, 0.4)),
             (128, 66, 120, 5, old, 0, 0.5)])
    from .rigs import oar
    r.hold(oar("Weapon", k=1.5, drowned=True))
    r.model.attrs["IsBoss"] = True
    return r.finish()
