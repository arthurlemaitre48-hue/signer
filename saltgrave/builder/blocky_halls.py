"""Chapter 2: the people of the three halls, Aud, and the one in canvas. Same avatars and drawn faces as blocky.py."""
from __future__ import annotations

import math

from .blocky import (ARM, DEEP, H, HEAD, IRON, L, LEATHER, LEATHER_DARK, LEG, LINEN, ROPE, T, WIDE, band, belt, body, boots,
                     both, cloak, eye, face, hair_cap, limbs, skirt, wraps)
from .blocky_arms import beacon, mallet, spear
from .rbxlx import Inst
from .rigkit import Rig, shade

TOP, HALF = 4.6 + HEAD, HEAD / 2
WHITE = (234, 232, 224)
# Ox-brown, ash-blue, sea-green. The client repaints parts that carry `HallShade` when a guard's `Hall` says so (PoseProps).
HALLS = {"Kaldvik": (120, 82, 56), "Hollowness": (106, 132, 158), "Ternholt": (52, 122, 106)}


def gown(r: Rig, col, low, mat="Fabric", grow=0.0):
    """Long cloth to below the knee: panels on the thigh, and more on the shin that slide under them."""
    for side, n, _, h in limbs(r):
        for part, y1, y0, g, f in (("UpperLeg", 2.62, 1.42, 0.05 + grow, 1.0), ("LowerLeg", 1.6, low, 0.02 + grow, 0.93)):
            for i in range(2):
                x = h + (i - 0.5) * LEG * 0.54
                for z in (-1, 1):
                    r.box(n + part, (x, (y1 + y0) / 2, z * (DEEP / 2 + g)), (LEG * 0.56, y1 - y0, 0.09), shade(col, f * (1.0, 0.9)[(i + (z > 0)) % 2]), mat, name="Gown")
            r.box(n + part, (h + side * (LEG / 2 + g), (y1 + y0) / 2, 0), (0.09, y1 - y0, DEEP + 2 * g), shade(col, f * 0.87), mat, name="Gown")


# -- hall guard --------------------------------------------------------------------
def guard(hall="Kaldvik") -> Inst:
    dye, skin, wool = HALLS[hall], (224, 186, 160), (112, 106, 96)
    r = body("Guard", "Hall Guard", 1.0, skin, dye, wool, skin, (74, 66, 58), shade(LINEN, 0.72), LEATHER)
    # A padded coat, quilted in squares, too big for him.
    r.box(T, (0, 3.72, 0), (WIDE + 0.12, 1.36, DEEP + 0.16), dye, "Fabric", name="Quilt")
    for z in (-1, 1):
        for x in (-0.48, 0, 0.48):
            r.box(T, (x, 3.72, z * 0.57), (0.05, 1.34, 0.03), shade(dye, 0.62), "Fabric", name="QuiltSeam")
        for y in (3.4, 3.78, 4.14):
            r.box(T, (0, y, z * 0.57), (WIDE + 0.1, 0.05, 0.03), shade(dye, 0.62), "Fabric", name="QuiltSeam")
    r.box(T, (0, 4.5, 0), (1.5, 0.22, DEEP + 0.24), shade(wool, 0.8), "Fabric", name="Scarf")
    r.box(T, (0.34, 4.24, -0.63), (0.26, 0.5, 0.07), shade(wool, 0.72), "Fabric", (0, 0, 8), "Scarf")
    for side, n, x, _ in limbs(r):
        band(r, n + "UpperArm", x, 4.3, 0, ARM, 0.7, ARM + 0.04, shade(dye, 0.9), "Fabric", 0.14, (0, 0, -3 * side), "Quilt")
        band(r, n + "UpperArm", x, 3.94, 0, ARM, 0.09, ARM + 0.04, shade(dye, 0.62), "Fabric", 0.18, name="QuiltSeam")
        band(r, n + "LowerArm", x, 2.58, 0, ARM, 0.36, ARM, LEATHER, grow=0.1, name="Bracer")
    belt(r, LEATHER_DARK)
    skirt(r, dye, 1.86)
    boots(r, LEATHER)
    wraps(r, "LowerLeg", LINEN, 1.42, 1.02, 3)
    r.box(L, (-1.02, 2.72, -0.1), (0.14, 0.42, 0.4), shade(LEATHER, 1.2), "Leather", name="Purse")
    # The round cap: felt over iron, a rolled brim in hall colour. It sits low, it was his brother's.
    felt = shade(wool, 0.72)
    for y, w, h in ((TOP - 0.03, HEAD + 0.14, 0.26), (TOP + 0.17, HEAD - 0.06, 0.18), (TOP + 0.31, HEAD - 0.42, 0.14)):
        r.box(H, (0, y, 0), (w, h, w), felt, "Fabric", name="Cap")
        felt = shade(felt, 1.1)
    r.box(H, (0, TOP - 0.17, 0), (HEAD + 0.3, 0.22, HEAD + 0.3), dye, "Fabric", name="CapBrim")
    r.ell(H, (0, TOP + 0.44, 0), (0.24, 0.18, 0.24), IRON, "Metal", name="CapKnob")
    hair = (176, 138, 88)
    r.box(H, (0, TOP - 0.5, HALF + 0.05), (HEAD + 0.06, 0.62, 0.12), hair, "Fabric", name="Hair")
    for s in (1, -1):
        r.box(H, (s * (HALF + 0.03), TOP - 0.46, 0.2), (0.1, 0.5, 0.8), shade(hair, 0.92), "Fabric", name="Hair")
        r.box(H, (s * 0.46, TOP - 0.33, -HALF - 0.03), (0.26, 0.2, 0.08), shade(hair, 1.08), "Fabric", (0, 0, 12 * s), "Hair")
        r.box(H, (s * (HALF + 0.05), 5.18, -0.12), (0.14, 0.26, 0.2), (222, 150, 128), "SmoothPlastic", name="Ear")
    # Nineteen at most. Eyes too wide, brows climbing, lip caught in his teeth.
    lid, brow = shade(skin, 0.9), shade(hair, 0.66)
    iris, pupil = (104, 128, 88), (24, 26, 26)
    face(r, [*both((46, 176, 38, 20, (226, 160, 138), 0, 1)),
             *eye(82, 138, (244, 242, 236), iris, pupil, lid, 46, 42, 0, 0.08), *eye(174, 138, (244, 242, 236), iris, pupil, lid, 46, 42, 0, 0.08),
             *both((80, 97, 44, 8, brow, -17, 0.5), (82, 165, 32, 4, shade(skin, 0.82), 0, 0.6)),
             (128, 170, 18, 9, shade(skin, 0.84), 0, 0.8), (129, 210, 27, 14, (112, 58, 56), 0, 0.8), (129, 202, 36, 5, (176, 112, 98), 0, 0.4), (107, 209, 5, 15, (176, 112, 98), 24, 0.5), (151, 209, 5, 15, (176, 112, 98), -24, 0.5), (128, 226, 26, 4, shade(skin, 0.84), 0, 0.6),
             (208, 192, 7, 7, (206, 104, 92), 0, 1), (120, 76, 60, 4, shade(skin, 0.84), 0, 0.6)])
    r.hold(spear(dye))
    # What the client has to repaint, and how dark each piece is.
    for p in r.model.walk():
        if p.name in ("Quilt", "QuiltSeam", "TunicHem", "CapBrim", "SpearCloth", "UpperTorso"):
            p.attrs["HallShade"] = round(sum(p["Color"]) / sum(dye), 3)
    r.model.attrs["Hall"] = hall
    return r.finish()


# -- the jarls ---------------------------------------------------------------------
def asgrim() -> Inst:
    hide, wool, skin, grey = (106, 72, 50), (150, 128, 92), (204, 158, 132), (186, 182, 174)
    r = body("Asgrim", "Asgrim of Kaldvik", 1.0, skin, wool, hide, skin, (78, 62, 48), shade(LINEN, 0.66), LEATHER, dict(sleeve="Fabric"))
    # Ox-hair coat: overlapping shaggy rows, open down the front.
    r.box(T, (0, 3.76, 0.5), (WIDE + 0.06, 1.62, 0.08), shade(hide, 0.8), "Fabric", name="OxHair")
    for row in range(4):
        y = 4.32 - 0.36 * row
        for i in range(6):
            x, f = (i - 2.5) * 0.35, 0.84 + 0.1 * ((row * 2 + i) % 4)
            if i not in (2, 3):
                r.box(T, (x, y, -0.55), (0.37, 0.46, 0.12), shade(hide, f), "Fabric", (-6, 0, 5 * (-1) ** (i + row)), "OxHair")
            if i % 2 == row % 2:
                r.box(T, (x + 0.17, y, 0.55), (0.7, 0.46, 0.12), shade(hide, f), "Fabric", (6, 0, 4 * (-1) ** row), "OxHair")
    for side, n, x, h in limbs(r):
        for i, y in enumerate((4.4, 4.02)):
            band(r, n + "UpperArm", x, y, 0, ARM, 0.46, ARM + 0.04, shade(hide, (1.06, 0.88)[i]), "Fabric", 0.2 - 0.08 * i, (0, 0, -4 * side), "OxHair")
        band(r, n + "LowerArm", x, 2.52, 0, ARM, 0.26, ARM, shade(hide, 1.3), "Fabric", 0.14, name="FurCuff")
        for i in range(2):  # coat tails
            for z in (-1, 1):
                if z < 0 and (i == 0) == (side > 0):
                    continue
                r.box(n + "UpperLeg", (h + (i - 0.5) * 0.47, 2.06, z * 0.55), (0.48, 1.16 - 0.12 * i, 0.12), shade(hide, 0.86 + 0.14 * i), "Fabric", (-4 * z, 0, 3 * side), "OxHair")
        r.box(n + "UpperLeg", (h + side * 0.5, 2.06, 0), (0.12, 1.12, DEEP + 0.1), shade(hide, 0.8), "Fabric", (0, 0, 4 * side), "OxHair")
    r.box(T, (0, 4.52, 0.12), (1.72, 0.26, DEEP + 0.24), shade(hide, 1.55), "Fabric", name="FurCollar")
    for s in (1, -1):
        r.box(T, (0.42 * s, 4.26, -0.63), (0.28, 0.7, 0.14), shade(hide, 1.55), "Fabric", (0, 0, -12 * s), "FurCollar")
    belt(r, LEATHER_DARK, buckle=(150, 118, 66))
    boots(r, LEATHER)
    wraps(r, "LowerLeg", LINEN, 1.42, 1.04, 2)
    # The seed pouch, always half full, always leaking a little.
    r.box(L, (0.56, 2.66, -0.66), (0.62, 0.6, 0.34), (186, 152, 100), "Fabric", (0, 0, -4), "SeedPouch")
    r.box(L, (0.56, 2.98, -0.66), (0.68, 0.14, 0.4), (148, 114, 72), "Leather", (0, 0, -4), "SeedPouch")
    for i, (x, y) in enumerate(((0.4, 3.08), (0.56, 3.1), (0.7, 3.07), (0.36, 2.34), (0.5, 2.26))):
        r.box(L, (x, y, -0.72 - 0.03 * (i % 2)), (0.09, 0.07, 0.12), (228, 190, 96), "SmoothPlastic", (0, 30 * i, 0), "Seed")
    r.box(T, (0, 3.72, -0.53), (0.1, 1.2, 0.05), shade(wool, 0.8), "Fabric", name="ShirtSeam")
    # Bald on top, grey at the sides, a short square beard he forgets to trim.
    r.box(H, (0, TOP - 0.62, HALF + 0.05), (HEAD + 0.12, 0.82, 0.14), shade(grey, 0.86), "Fabric", name="Hair")
    for s in (1, -1):
        r.box(H, (s * (HALF + 0.05), TOP - 0.56, 0.12), (0.13, 0.72, HEAD - 0.12), grey, "Fabric", (0, 0, 3 * s), "Hair")
        r.box(H, (s * (HALF + 0.02), 4.9, -0.36), (0.12, 0.62, 0.5), shade(grey, 0.92), "Fabric", name="Beard")
        r.box(H, (s * 0.24, 5.005, -HALF - 0.05), (0.42, 0.13, 0.13), shade(grey, 1.12), "Fabric", (0, 0, -11 * s), "Moustache")
        r.box(H, (s * 0.44, 4.76, -HALF - 0.05), (0.38, 0.4, 0.14), shade(grey, 0.96), "Fabric", name="Beard")
    r.box(H, (0, 4.66, -HALF - 0.06), (0.62, 0.28, 0.16), grey, "Fabric", name="Beard")
    r.box(H, (0.06, 4.44, -HALF - 0.05), (0.4, 0.22, 0.13), shade(grey, 0.88), "Fabric", (0, 0, 4), "Beard")
    for x, y, turn in ((0.12, TOP + 0.04, 20), (-0.2, TOP + 0.03, -14)):
        r.box(H, (x, y, 0.1), (0.1, 0.09, 0.7), shade(grey, 1.05), "Fabric", (0, turn, 0), "Hair")
    # Brows that ask a question, folds that come from smiling at animals.
    lid, old = shade(skin, 0.88), shade(skin, 0.74)
    face(r, [*both((46, 160, 40, 26, (208, 142, 120), 0, 1)),
             *eye(82, 124, WHITE, (108, 88, 58), (32, 26, 22), lid, 38, 27, 2, 0.24), *eye(174, 124, WHITE, (108, 88, 58), (32, 26, 22), lid, 38, 27, 2, 0.24),
             *both((80, 88, 48, 13, (206, 202, 194), -19, 0.4), (82, 146, 34, 5, old, 5, 0.6), (80, 154, 26, 3, shade(skin, 0.82), 7, 0.6),
                   (47, 118, 20, 3, old, 20, 0.5), (46, 127, 22, 3, old, 0, 0.5), (48, 136, 19, 3, old, -18, 0.5), (96, 172, 6, 26, shade(skin, 0.82), 24, 0.6)),
             (128, 60, 116, 4, old, 0, 0.5), (128, 46, 90, 4, shade(skin, 0.82), 2, 0.5), (120, 75, 4, 14, old, 8, 0.5), (137, 75, 4, 14, old, -8, 0.5),
             (128, 153, 30, 16, (208, 144, 120), 0, 0.9), (128, 140, 15, 30, shade(skin, 1.05), 0, 0.6), (128, 207, 40, 8, (136, 78, 68), 0, 0.6)])
    return r.finish()


def thyra() -> Inst:
    dress, apron, skin, hair = (84, 106, 132), (206, 200, 184), (222, 188, 170), (52, 42, 42)
    raw = (206, 122, 104)
    r = body("Thyra", "Thyra of Hollowness", 0.985, skin, dress, skin, raw, dress, shade(dress, 0.8), LEATHER_DARK,
             dict(sleeve="SmoothPlastic", hand="SmoothPlastic"))
    gown(r, dress, 0.5)
    # A sick-room apron: pinned bib, long skirt, washed until it no longer comes white.
    r.box(T, (0, 3.86, -0.52), (1.16, 1.1, 0.07), apron, "Fabric", name="Apron")
    for s in (1, -1):
        r.box(T, (0.46 * s, 4.52, 0), (0.18, 0.09, DEEP + 0.14), shade(apron, 0.9), "Fabric", name="ApronStrap")
        r.box(T, (0.46 * s, 3.9, 0.5), (0.16, 1.3, 0.05), shade(apron, 0.86), "Fabric", (0, 0, 18 * s), "ApronStrap")
    band(r, L, 0, 3.08, 0, WIDE, 0.22, DEEP, shade(apron, 0.84), "Fabric", 0.1, name="ApronTie")
    for s in (1, -1):
        r.box(L, (0.12 * s, 2.8, 0.55), (0.14, 0.6, 0.05), shade(apron, 0.88), "Fabric", (0, 0, 12 * s), "ApronTie")
    for side, n, _, h in limbs(r):
        for part, y1, y0, z in (("UpperLeg", 2.7, 1.44, -0.62), ("LowerLeg", 1.58, 0.84, -0.585)):
            r.box(n + part, (h - side * 0.08, (y1 + y0) / 2, z), (LEG * 0.88, y1 - y0, 0.06), shade(apron, 0.98 if side > 0 else 0.93), "Fabric", name="Apron")
    r.box("RightUpperLeg", (0.34, 2.06, -0.655), (0.36, 0.3, 0.02), (164, 150, 122), "Fabric", (0, 0, 14), "Stain")
    r.box("LeftUpperLeg", (-0.28, 1.74, -0.655), (0.24, 0.36, 0.02), (172, 158, 130), "Fabric", (0, 0, -9), "Stain")
    # Sleeves rolled up past the elbow and left there for weeks. The hands are split by lye.
    for side, n, x, _ in limbs(r):
        band(r, n + "UpperArm", x, 4.14, 0, ARM, 0.94, ARM + 0.04, dress, "Fabric", 0.08, name="Sleeve")
        for i, y in enumerate((3.72, 3.56)):
            band(r, n + "UpperArm", x, y, 0, ARM, 0.17, ARM + 0.04, shade(dress, (1.24, 1.1)[i]), "Fabric", 0.2 - 0.03 * i, (0, 0, (4, -5)[i] * side), "SleeveRoll")
        band(r, n + "LowerArm", x, 2.52, 0, ARM, 0.24, ARM, (216, 152, 132), "SmoothPlastic", 0.0, name="RawSkin")
        for i, (dx, dy, t) in enumerate(((-0.2, 0.06, 24), (0.06, -0.04, -18), (0.24, 0.09, 40))):
            r.box(n + "Hand", (x + dx, 2.22 + dy, -0.42), (0.035, 0.2, 0.02), (136, 48, 42), "SmoothPlastic", (0, 0, t), "Crack")
            r.box(n + "Hand", (x + side * 0.4, 2.22 + dy, dx), (0.02, 0.2, 0.035), (136, 48, 42), "SmoothPlastic", (t, 0, 0), "Crack")
    # A wet cloth over one shoulder.
    r.box(T, (-0.66, 4.56, 0), (0.44, 0.08, DEEP + 0.28), shade(apron, 1.12), "Fabric", (0, 0, 3), "Cloth")
    r.box(T, (-0.66, 4.16, -0.6), (0.42, 0.84, 0.07), shade(apron, 1.12), "Fabric", (0, 0, 3), "Cloth")
    r.box(T, (-0.66, 4.26, 0.6), (0.42, 0.64, 0.07), shade(apron, 1.02), "Fabric", (0, 0, -3), "Cloth")
    boots(r, LEATHER_DARK, 0.6, False)
    # Kerchief tied behind, a knot of dark hair that has come half undone.
    ker = shade(apron, 0.94)
    r.box(H, (0, TOP + 0.04, 0.0), (HEAD + 0.2, 0.2, HEAD + 0.24), ker, "Fabric", name="Kerchief")
    r.box(H, (0, TOP - 0.17, -HALF + 0.12), (HEAD + 0.2, 0.3, 0.34), shade(ker, 0.93), "Fabric", (-10, 0, 0), "Kerchief")
    r.box(H, (0, TOP - 0.36, HALF + 0.07), (HEAD + 0.18, 0.74, 0.18), shade(ker, 0.9), "Fabric", name="Kerchief")
    for s in (1, -1):
        r.box(H, (s * (HALF + 0.05), TOP - 0.32, 0.12), (0.12, 0.62, HEAD - 0.14), shade(ker, 0.88), "Fabric", name="Kerchief")
        r.box(H, (0.14 * s, 5.0, HALF + 0.22), (0.2, 0.46, 0.07), shade(ker, 1.04), "Fabric", (0, 0, 20 * s), "Kerchief")
        r.box(H, (s * (HALF + 0.02), 5.02, 0.1), (0.1, 0.36, 0.66), hair, "Fabric", name="Hair")
    r.box(H, (0.05, 5.16, HALF + 0.3), (0.58, 0.52, 0.38), hair, "Fabric", (0, 0, 8), "HairKnot")
    r.box(H, (0.3, 4.86, HALF + 0.26), (0.12, 0.44, 0.12), shade(hair, 1.3), "Fabric", (0, 0, 16), "Hair")
    for x, ln, t in ((-0.56, 0.78, 2), (0.57, 0.6, -3), (0.47, 0.36, -6)):
        r.box(H, (x, TOP - 0.24 - ln / 2, -HALF - 0.035), (0.1, ln, 0.06), shade(hair, 1.2), "Fabric", (0, 0, t), "Hair")
    # Lids that will not stay up, blue-grey hollows, a jaw held by habit.
    lid, bag, brow = shade(skin, 0.8), (184, 150, 152), shade(hair, 1.05)
    face(r, [*both((82, 149, 46, 17, bag, 5, 0.8), (84, 155, 34, 4, (160, 124, 132), 7, 0.6), (60, 196, 6, 40, shade(skin, 0.88), 14, 0.6)),
             *eye(82, 128, (236, 224, 218), (92, 112, 134), (26, 28, 34), lid, 44, 28, -1, 0.52), *eye(174, 128, (236, 224, 218), (92, 112, 134), (26, 28, 34), lid, 44, 28, -1, 0.44),
             (80, 98, 46, 7, brow, -4, 0.5), (176, 95, 46, 7, brow, 6, 0.5), *both((82, 142, 38, 3, (190, 134, 128), 0, 0.5)),
             (128, 146, 11, 40, shade(skin, 0.95), 0, 0.6), (128, 167, 22, 7, shade(skin, 0.8), 0, 0.8),
             (128, 205, 46, 7, (166, 100, 96), 1, 0.6), (128, 215, 28, 4, shade(skin, 0.84), 0, 0.6), (122, 80, 3, 13, shade(skin, 0.8), 4, 0.5)])
    return r.finish()


def orm() -> Inst:
    sea, seal, skin, hair = (42, 108, 96), (70, 74, 82), (214, 160, 130), (62, 50, 44)
    gold = (196, 142, 52)
    r = body("Orm", "Orm of Ternholt", 1.04, skin, sea, sea, skin, (62, 58, 60), shade(LINEN, 0.6), (64, 58, 54))
    # A broad man under a sealskin vest that stopped closing some years ago.
    r.box(T, (0, 3.5, -0.08), (WIDE + 0.36, 1.0, DEEP + 0.5), sea, "Fabric", name="Belly")
    r.box(T, (0, 4.12, 0), (WIDE + 0.22, 0.7, DEEP + 0.2), shade(sea, 1.08), "Fabric", name="Belly")
    r.box(L, (0, 2.96, -0.06), (WIDE + 0.28, 0.42, DEEP + 0.4), shade(sea, 0.86), "Fabric", name="Belly")
    for s in (1, -1):
        r.box(T, (0.86 * s, 3.6, -0.76), (0.5, 1.28, 0.1), seal, "Leather", (0, 0, -4 * s), "SealVest")
        r.box(T, (1.14 * s, 3.56, 0), (0.1, 1.22, DEEP + 0.4), shade(seal, 0.86), "Leather", name="SealVest")
        r.box(T, (0.8 * s, 4.32, -0.58), (0.6, 0.42, 0.12), shade(seal, 1.12), "Leather", (0, 0, -10 * s), "SealVest")
        for y in (3.86, 3.5, 3.2):
            r.box(T, (0.68 * s, y, -0.83), (0.1, 0.1, 0.05), gold, "Metal", (0, 0, 45), "Stud")
    r.box(T, (0, 3.78, 0.54), (WIDE + 0.3, 1.5, 0.12), shade(seal, 0.92), "Leather", name="SealVest")
    # Yellow scarf, wound twice. He owes somebody for it.
    r.box(T, (0, 4.5, 0), (1.62, 0.24, DEEP + 0.4), gold, "Fabric", (0, 0, 3), "Scarf")
    r.box(T, (0, 4.32, -0.02), (1.5, 0.2, DEEP + 0.44), shade(gold, 0.84), "Fabric", (0, 0, -4), "Scarf")
    r.box(T, (-0.4, 3.98, -0.8), (0.3, 0.62, 0.07), shade(gold, 0.95), "Fabric", (0, 0, -7), "Scarf")
    for side, n, x, _ in limbs(r):
        band(r, n + "UpperArm", x, 4.36, 0, ARM, 0.56, ARM + 0.04, shade(seal, 1.05), "Leather", 0.2, (0, 0, -4 * side), "SealVest")
        band(r, n + "LowerArm", x, 2.56, 0, ARM, 0.28, ARM, shade(gold, 0.8), "Fabric", 0.1, name="Cuff")
    band(r, L, 0, 2.8, -0.06, WIDE + 0.28, 0.2, DEEP + 0.4, LEATHER_DARK, grow=0.06, name="Belt")
    r.box(L, (0, 2.8, -0.79), (0.42, 0.34, 0.08), gold, "Metal", name="Buckle")
    skirt(r, shade(sea, 0.82), 1.72)
    boots(r, (64, 58, 54))
    # The stick with nineteen marks, worn where he can cover it with his hand.
    r.box(L, (-0.72, 2.36, -0.83), (0.17, 1.5, 0.15), (208, 178, 128), "Wood", (0, 0, 8), "TallyStick")
    for i in range(7):
        r.box(L, (-0.72 + 0.018 * (i - 3), 2.0 + 0.12 * i, -0.92), (0.15, 0.03, 0.02), (72, 48, 32), "Wood", (0, 0, 8), "TallyMark")
    r.box(L, (-0.8, 2.84, -0.84), (0.27, 0.1, 0.2), LEATHER_DARK, "Leather", (0, 0, 8), "TallyLoop")
    # Thick dark curls going grey, and a moustache that does half the smiling.
    hair_cap(r, hair, 0, 0.94, 0.5)
    for i, (x, y, s) in enumerate(((-0.5, 0.03, 0.34), (-0.2, 0.08, 0.38), (0.14, 0.05, 0.36), (0.46, 0.02, 0.34))):
        r.box(H, (x, TOP + y, -HALF + 0.05), (s, 0.27, 0.36), shade(hair, 1.0 + 0.16 * (i % 2)), "Fabric", (0, 0, (14, -9, 11, -12)[i]), "Hair")
    for i, (x, z) in enumerate(((-0.4, 0.2), (0.08, 0.34), (0.42, 0.1))):
        r.box(H, (x, TOP + 0.13, z), (0.44, 0.18, 0.44), shade(hair, 1.1 - 0.1 * i), "Fabric", (0, 22 * i, 6), "Hair")
    for s in (1, -1):
        r.box(H, (s * (HALF + 0.05), TOP - 0.5, -0.32), (0.13, 0.66, 0.3), (128, 118, 110), "Fabric", name="Sideburn")
        r.box(H, (s * 0.23, 5.02, -HALF - 0.07), (0.44, 0.17, 0.16), shade(hair, 1.15), "Fabric", (0, 0, -7 * s), "Moustache")
        r.box(H, (s * 0.5, 5.04, -HALF - 0.07), (0.2, 0.17, 0.14), (134, 122, 112), "Fabric", (0, 0, 28 * s), "Moustache")
    # The mouth laughs. The eyes have been up since the ship.
    lid, bag = shade(skin, 0.84), (178, 126, 116)
    face(r, [*both((48, 166, 46, 30, (218, 142, 116), 0, 1), (84, 146, 44, 15, bag, 5, 0.8), (83, 151, 34, 4, shade(skin, 0.7), 6, 0.6)),
             *eye(84, 126, (234, 226, 214), (76, 112, 110), (26, 28, 28), lid, 38, 25, 0, 0.4), *eye(172, 126, (234, 226, 214), (76, 112, 110), (26, 28, 28), lid, 38, 25, 0, 0.4),
             (80, 93, 48, 12, hair, -7, 0.4), (176, 84, 48, 12, hair, 10, 0.4),
             *both((47, 122, 16, 3, shade(skin, 0.72), 24, 0.5), (46, 130, 18, 3, shade(skin, 0.72), 0, 0.5), (78, 190, 5, 32, shade(skin, 0.74), 26, 0.6)),
             (128, 152, 38, 24, (222, 144, 116), 0, 0.9), (128, 204, 74, 25, (104, 44, 42), 0, 0.9), (128, 199, 58, 10, (240, 232, 214), 0, 0.4), (128, 238, 36, 5, shade(skin, 0.8), 0, 0.7),
             (128, 64, 80, 4, shade(skin, 0.8), 0, 0.5)])
    return r.finish()


# -- Aud ---------------------------------------------------------------------------
def aud() -> Inst:
    wool, skin, hair, hide = (200, 152, 62), (164, 114, 82), (40, 32, 30), (112, 78, 52)
    r = body("Aud", "Aud, Hroar's Daughter", 0.99, skin, wool, wool, skin, (88, 76, 62), shade(LINEN, 0.72), (82, 62, 46))
    # Mustard work shirt, mended in three other wools, and a hide half-apron with fence pegs in it.
    r.box(T, (0, 3.74, -0.01), (0.34, 0.9, DEEP + 0.03), shade(wool, 0.84), "Fabric", name="ShirtPlacket")
    r.box(T, (0, 4.5, 0), (1.12, 0.16, DEEP + 0.12), shade(wool, 0.78), "Fabric", name="ShirtCollar")
    r.box(T, (0.62, 3.5, -0.485), (0.42, 0.4, 0.04), (128, 116, 88), "Fabric", (0, 0, 5), "Patch")
    r.box("LeftUpperArm", (-1.4, 3.52, -0.43), (0.5, 0.44, 0.05), (92, 104, 90), "Fabric", (0, 0, -6), "Patch")
    for i in range(3):
        r.box(T, (0.45 + 0.17 * i, 3.72, -0.515), (0.03, 0.09, 0.02), (56, 44, 34), "Fabric", name="Stitch")
    for s in (1, -1):  # carrying straps for the turf basket have worn the shoulders pale
        r.box(T, (0.56 * s, 3.86, 0), (0.2, 1.46, DEEP + 0.07), hide, "Leather", name="Strap")
    for side, n, x, h in limbs(r):
        band(r, n + "LowerArm", x, 2.98, 0, ARM, 0.3, ARM, shade(wool, 0.82), "Fabric", 0.12, (0, 0, 4 * side), "SleeveRoll")
        band(r, n + "LowerArm", x, 2.6, 0, ARM, 0.46, ARM, skin, "SmoothPlastic", 0.02, name="Forearm")
        band(r, n + "LowerLeg", h, 1.24, 0, LEG, 0.44, DEEP, (118, 104, 78), "Fabric", 0.06, name="KneePatch")
    band(r, "LeftLowerArm", -r.sh, 2.52, 0, ARM, 0.2, ARM, LINEN, "Fabric", 0.08, (0, 0, 5), "Bandage")
    belt(r, ROPE, rope=True)
    skirt(r, shade(wool, 0.88), 2.02)
    for side, n, _, h in limbs(r):
        r.box(n + "UpperLeg", (h - side * 0.03, 2.2, -0.585), (0.82, 0.96, 0.07), shade(hide, 1 - 0.08 * (side > 0)), "Leather", (-2, 0, 0), "HideApron")
    r.box(L, (-0.52, 2.74, -0.6), (0.7, 0.36, 0.14), shade(hide, 1.18), "Leather", name="PegPocket")
    for i in range(4):
        r.box(L, (-0.76 + 0.17 * i, 3.0 + 0.04 * (i % 2), -0.62), (0.09, 0.42, 0.09), shade((176, 146, 104), 1 - 0.07 * i), "Wood", (0, 0, (5, -4, 3, -6)[i]), "FencePeg")
    boots(r, (82, 62, 46), 0.94)
    for side, n, _, h in limbs(r):
        r.box(n + "Foot", (h, 0.1, -0.1), (LEG + 0.09, 0.13, DEEP + 0.24), (64, 74, 44), "Ground", name="Turf")
    # Hair cropped by herself with sheep shears, held by a strip of cloth.
    hair_cap(r, hair, 0, 0.62, 0.42)
    for i, (x, ln, t) in enumerate(((-0.5, 0.26, 6), (-0.24, 0.2, -4), (0.02, 0.24, 8), (0.28, 0.17, -7), (0.52, 0.25, -3))):
        r.box(H, (x, TOP - ln / 2 + 0.03, -HALF - 0.03), (0.28, ln, 0.1), shade(hair, 1.1 + 0.18 * (i % 2)), "Fabric", (0, 0, t), "Hair")
    for i, (x, z, t) in enumerate(((-0.36, 0.3, 14), (0.3, 0.36, -16), (0.0, -0.1, 9), (0.42, -0.2, -10))):
        r.box(H, (x, TOP + 0.13, z), (0.34, 0.16, 0.34), shade(hair, 1.0 + 0.14 * (i % 2)), "Fabric", (8, 20 * i, t), "Hair")
    band(r, H, 0, TOP - 0.31, 0, HEAD, 0.13, HEAD, (150, 62, 46), "Fabric", 0.14, name="HeadCloth")
    r.box(H, (-0.3, TOP - 0.52, HALF + 0.12), (0.13, 0.42, 0.05), (150, 62, 46), "Fabric", (0, 0, 9), "HeadCloth")
    # She looks at you as she would at weather: straight, and for as long as it takes.
    lid, brow = shade(skin, 0.8), (36, 28, 26)
    face(r, [*eye(82, 130, (232, 226, 214), (74, 48, 32), (22, 18, 18), lid, 46, 25, 0, 0.3), *eye(174, 130, (232, 226, 214), (74, 48, 32), (22, 18, 18), lid, 46, 25, 0, 0.3),
             *both((80, 104, 54, 12, brow, 2, 0.3), (82, 149, 38, 4, shade(skin, 0.8), 3, 0.6), (50, 120, 14, 3, shade(skin, 0.76), 14, 0.5)),
             (128, 142, 14, 46, shade(skin, 1.09), 0, 0.5), (128, 168, 28, 9, shade(skin, 0.76), 0, 0.8),
             (128, 206, 60, 9, (122, 66, 56), 0, 0.4), (128, 217, 42, 4, shade(skin, 0.78), 0, 0.6),
             (196, 184, 4, 34, shade(skin, 1.24), 24, 0.5), (203, 176, 13, 3, shade(skin, 1.2), 24, 0.5), (128, 82, 3, 14, shade(skin, 0.78), 0, 0.5)])
    r.hold(mallet())
    return r.finish()


# -- the one in canvas -------------------------------------------------------------
def canvas() -> Inst:
    sail, thread, damp, red = (188, 176, 146), (58, 46, 36), (124, 118, 100), (150, 44, 38)
    skin = (146, 162, 158)
    r = body("Canvas", "The One in Canvas", 1.5, sail, sail, shade(sail, 0.95), skin, shade(sail, 0.9), red, shade(red, 0.9),
             dict(shin="Fabric", boot="Fabric"))

    def seam(bone, x, y, z, length, turn=0, n=4, face_z=-1):
        """A sewn edge: the dark line, and stitches across it."""
        r.box(bone, (x, y, z), (0.05, length, 0.04), shade(sail, 0.55), "Fabric", (0, 0, turn), "Seam")
        a = math.radians(turn)
        for i in range(n):
            u = (i + 0.5) / n * length - length / 2
            r.box(bone, (x - math.sin(a) * u, y + math.cos(a) * u, z + 0.02 * face_z), (0.22, 0.05, 0.05), thread, "Fabric", (0, 0, turn + (9, -7, 4)[i % 3]), "Stitch")

    # A man sewn into sailcloth from two widths and whatever else there was.
    r.box(T, (0.26, 3.8, 0), (1.5, 1.62, DEEP + 0.16), shade(sail, 1.05), "Fabric", (0, 0, 2), "Sailcloth")
    r.box(T, (-0.6, 3.76, 0), (0.84, 1.58, DEEP + 0.22), shade(sail, 0.86), "Fabric", (0, 0, -3), "Sailcloth")
    r.box(T, (0.52, 3.36, -0.57), (0.62, 0.56, 0.06), (150, 132, 100), "Fabric", (0, 0, 8), "SailPatch")
    for s in (1, -1):
        r.box(T, (0.52 + 0.31 * s, 3.36, -0.61), (0.05, 0.5, 0.04), thread, "Fabric", (0, 0, 8), "Stitch")
    seam(T, -0.2, 3.8, -0.62, 1.5, -4, 6)
    seam(T, 0.1, 3.8, 0.6, 1.46, 5, 5, 1)
    r.box(T, (0, 3.2, 0), (WIDE + 0.24, 0.5, DEEP + 0.25), damp, "Fabric", name="Damp")
    # Turned round with rope, as they were for the rowing over; it has slipped to the hips.
    for i in range(3):
        band(r, L, 0, 3.12 - 0.17 * i, 0, WIDE, 0.12, DEEP, shade(ROPE, (0.95, 0.78, 0.88)[i]), "Fabric", 0.3, (0, 0, (5, -4, 7)[i]), "Lashing")
    r.box(L, (0.42, 2.96, -0.66), (0.3, 0.32, 0.2), ROPE, "Fabric", (0, 0, 20), "Lashing")
    r.box(L, (0.52, 2.4, -0.68), (0.11, 0.94, 0.1), shade(ROPE, 0.9), "Fabric", (0, 0, 7), "Lashing")
    band(r, T, 0, 4.3, 0, WIDE + 0.08, 0.12, DEEP + 0.14, shade(ROPE, 0.84), "Fabric", 0.12, (0, 0, -7), "Lashing")
    # The sack was cut at the knee by somebody who wanted his feet free. Torn hems, no boots.
    for side, n, x, h in limbs(r):
        for i in range(2):
            for z in (-1, 1):
                ln = (1.24, 0.96, 1.1, 1.3)[(i + (z > 0) + (side > 0) * 2) % 4]
                r.box(n + "UpperLeg", (h + (i - 0.5) * 0.48, 2.66 - ln / 2, z * 0.54), (0.5, ln, 0.1), shade(sail, 0.84 + 0.09 * ((i + (z > 0)) % 3)), "Fabric", (-3 * z, 0, 3 * side), "SailHem")
        r.box(n + "UpperLeg", (h + side * 0.48, 2.12, 0), (0.1, 1.06, DEEP + 0.06), shade(sail, 0.8), "Fabric", (0, 0, 3 * side), "SailHem")
        # Red socks. Darned by someone patient: small square weaves, each in the wool she had that year.
        band(r, n + "LowerLeg", h, 1.44, 0, LEG, 0.2, DEEP, shade(red, 1.2), "Fabric", 0.09, name="SockCuff")
        band(r, n + "LowerLeg", h, 0.62, 0, LEG, 0.09, DEEP, shade(red, 0.74), "Fabric", 0.03, name="SockRib")
        r.box(n + "Foot", (h, 0.04, -0.06), (LEG + 0.02, 0.09, DEEP + 0.12), shade(red, 0.5), "Fabric", name="SockSole")
        # Arms: sewn close, bound at the wrist, the hands worked free.
        band(r, n + "UpperArm", x, 4.14, 0, ARM, 0.98, ARM + 0.04, shade(sail, 1.03 if side > 0 else 0.88), "Fabric", 0.14, (0, 0, -2 * side), "Sailcloth")
        for i in range(3):
            r.box(n + "UpperArm", (x + side * 0.49, 3.82 + 0.28 * i, 0), (0.05, 0.05, 0.24), thread, "Fabric", ((8, -6, 5)[i], 0, 0), "Stitch")
        for i in range(2):
            band(r, n + "LowerArm", x, 2.6 - 0.14 * i, 0, ARM, 0.11, ARM, shade(ROPE, 0.92 - 0.12 * i), "Fabric", 0.14, (0, 0, (6, -5)[i]), "WristCord")
        r.box(n + "LowerArm", (x + 0.1 * side, 2.94, -0.02), (ARM * 0.7, 0.42, ARM + 0.1), damp, "Fabric", (0, 0, 6 * side), "Damp")
    for bone, x, y, z, c in (("RightLowerLeg", 0.6, 1.08, -0.47, (206, 104, 72)), ("LeftLowerLeg", -0.36, 0.84, -0.47, (128, 46, 58)), ("LeftFoot", -0.62, 0.42, -0.42, (214, 132, 92))):
        r.box(bone, (x, y, z), (0.36, 0.32, 0.06) if "Leg" in bone else (0.38, 0.06, 0.34), c, "Fabric", name="Darn")
        for d in (-0.1, 0.02, 0.13):
            r.box(bone, (x + d, y + (0 if "Leg" in bone else 0.02), z - (0.02 if "Leg" in bone else 0)), (0.035, 0.34, 0.04) if "Leg" in bone else (0.035, 0.05, 0.36), shade(c, 0.66), "Fabric", name="Darn")
    # Loose sailcloth down the back.
    cloak(r, shade(sail, 0.8), (1.5, 1.66, 1.8), (0.95, 0.9, 0.8), top=4.4, torn=True)
    # Head: a sewn sack, its corners standing up where the cloth was gathered, drawn shut at the throat.
    r.box(H, (0, 5.26, 0), (HEAD + 0.1, 1.12, HEAD + 0.1), sail, "Fabric", name="Sack")
    r.box(H, (0, TOP + 0.04, 0.04), (HEAD - 0.14, 0.2, HEAD - 0.1), shade(sail, 0.92), "Fabric", (0, 0, 3), "Sack")
    for s, y, t in ((1, 0.1, -32), (-1, 0.02, 40)):
        r.box(H, (0.56 * s, TOP + y, 0.06), (0.26, 0.42, 0.5), shade(sail, 0.84), "Fabric", (0, 0, t), "SackCorner")
        r.box(H, (0.6 * s, TOP - 0.02, 0.06), (0.3, 0.07, 0.56), thread, "Fabric", (0, 0, t), "SackTie")
    r.box(H, (0.03, 5.18, HALF + 0.06), (0.05, 1.0, 0.04), shade(sail, 0.55), "Fabric", (0, 0, -4), "Seam")
    for i in range(3):
        band(r, H, 0, 4.72 - 0.1 * i, 0, HEAD - 0.06 * i, 0.09, HEAD - 0.06 * i, shade(ROPE, (1.05, 0.82, 0.95)[i]), "Fabric", 0.22, ((3, -3, 2)[i], 0, (4, -5, 3)[i]), "DrawCord")
    r.box(H, (0.2, 4.64, -HALF - 0.16), (0.24, 0.22, 0.16), ROPE, "Fabric", (0, 0, 30), "DrawCord")
    for x, ln, t in ((0.12, 0.62, -8), (0.3, 0.84, 6)):
        r.box(H, (x, 4.6 - ln / 2, -HALF - 0.18), (0.08, ln, 0.08), shade(ROPE, 0.92), "Fabric", (0, 0, t), "DrawCord")
    # No eyes. Two widths of cloth meet across them. Where the mouth would be it is wet, and it moves in and out.
    line, dark, wet = shade(sail, 0.5), shade(sail, 0.8), shade(damp, 0.9)
    marks = [(74, 100, 90, 70, shade(sail, 0.93), 6, 0.7), (180, 104, 84, 62, shade(sail, 0.95), -8, 0.7),
             # the stain: soaked through in patches, darkest low down, run out towards the cord
             (126, 206, 118, 52, shade(sail, 0.82), 4, 0.6), (100, 220, 92, 58, shade(sail, 0.8), -9, 0.7), (158, 226, 84, 54, shade(sail, 0.79), 7, 0.6),
             (124, 218, 78, 44, shade(sail, 0.68), -5, 0.7), (142, 236, 66, 36, shade(sail, 0.66), 6, 0.6), (104, 240, 40, 30, shade(sail, 0.67), 0, 0.6), (128, 232, 44, 26, wet, 3, 0.7),
             (118, 92, 5, 190, line, 5, 0.3), (190, 112, 134, 5, line, -9, 0.3), (58, 128, 116, 5, line, 7, 0.3), (44, 216, 80, 5, line, -38, 0.3)]
    marks += [(125 - 1.6 * i, 14 + 21 * i, 25, 5, thread, (9, -6, 14, -10)[i % 4], 0.3) for i in range(8)]
    marks += [(136 + 19 * i, 121 - 3 * i, 5, 23, thread, (6, -12, 4)[i % 3], 0.3) for i in range(6)]
    marks += [(18 + 20 * i, 123 + 2.4 * i, 5, 23, thread, (-8, 10, 3)[i % 3], 0.3) for i in range(5)]
    marks += [(26, 226, 5, 20, thread, 46, 0.3), (46, 214, 5, 20, thread, 58, 0.3), (64, 200, 5, 20, thread, 50, 0.3),
              (214, 60, 48, 4, dark, 28, 0.5), (40, 56, 52, 4, dark, -22, 0.5), (212, 176, 40, 4, dark, 60, 0.5)]
    face(r, marks, "Sack")
    r.hold(beacon(1.5))
    r.model.attrs["IsBoss"] = True
    return r.finish()
