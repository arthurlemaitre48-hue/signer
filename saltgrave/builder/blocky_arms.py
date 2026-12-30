"""What the people of the halls carry: a guard's spear, Aud's fencing mallet, and the beacon basket on its chain.

The main part is called `Shaft`, not `Handle`: meshes.py lays a sculpted axe or oar over every `Handle`.
"""
from __future__ import annotations

import math

from .rbxlx import CF, Inst, cf
from .rigkit import Kit, shade

ASH, OAK, IRON, IRON_DARK, EDGE = (136, 108, 76), (92, 70, 50), (98, 98, 102), (58, 56, 58), (170, 174, 178)
RUST, LEATHER, ROPE = (112, 74, 52), (74, 52, 38), (130, 118, 95)
S = "Shaft"
LINKS = 4  # hinged pieces of chain between the haft and the basket


def shaft(kit: Kit, length, back, w, h, col, mat="Wood"):
    """Haft along Z with the grip at the origin; `back` studs lie behind the hand."""
    p = kit._part("Part", S, (w, h, length), cf(0, 0, back - length / 2), col, mat)
    p["Massless"] = True
    kit.model.add(p)
    kit.model["PrimaryPart"] = p
    kit.bones[S] = p
    kit.attach(S, "Grip", (0, 0, 0))
    return p


def spear(cloth, length=6.5, back=2.35) -> Kit:
    kit = Kit("Spear")
    shaft(kit, length, back, 0.15, 0.15, ASH)
    tip = back - length
    kit.box(S, (0, 0, back - length / 2), (0.145, 0.145, length * 0.99), shade(ASH, 0.88), "Wood", (0, 0, 45), "Haft")
    for i in range(3):
        kit.box(S, (0, 0, 0.16 - i * 0.16), (0.2, 0.2, 0.13), shade(LEATHER, 1 - 0.13 * (i % 2)), "Leather", (0, 0, 6 * i), "GripWrap")
    # Long leaf blade, a socket, and a strip of hall cloth under it.
    kit.box(S, (0, 0, tip + 0.02), (0.2, 0.2, 0.42), IRON_DARK, "Metal", name="SpearSocket")
    kit.box(S, (0, 0, tip - 0.42), (0.07, 0.3, 0.5), IRON, "Metal", name="SpearBlade")
    for s in (0, 180):
        kit.wedge(S, (0, 0.075 if not s else -0.075, tip - 0.96), (0.07, 0.15, 0.6), EDGE, "Metal", (0, 0, s), "SpearPoint")
    kit.box(S, (0, 0, tip - 0.5), (0.11, 0.07, 0.8), shade(IRON, 0.8), "Metal", name="SpearRidge")
    kit.box(S, (0, 0, tip + 0.36), (0.22, 0.22, 0.16), cloth, "Fabric", name="SpearCloth")
    kit.box(S, (0.02, -0.26, tip + 0.4), (0.04, 0.44, 0.15), shade(cloth, 0.86), "Fabric", (8, 0, 0), "SpearCloth")
    kit.box(S, (0, 0, back - 0.08), (0.19, 0.19, 0.2), IRON_DARK, "Metal", name="SpearButt")
    kit.attach(S, "TrailA", (0, 0, tip - 1.2))
    kit.attach(S, "TrailB", (0, 0, tip + 0.1))
    kit.attach(S, "OffGrip", (0, 0, -1.25))
    return kit


def mallet() -> Kit:
    """A fence-builder's mallet, its faces mushroomed from years of posts."""
    kit = Kit("Mallet")
    shaft(kit, 2.3, 0.45, 0.15, 0.18, ASH)
    head = 0.45 - 2.3 + 0.12
    kit.box(S, (0, 0, head), (0.52, 1.0, 0.56), shade(OAK, 1.12), "Wood", name="MalletHead")
    for y in (0.5, -0.5):
        kit.box(S, (0, y, head), (0.58, 0.12, 0.62), shade(ASH, 1.1), "Wood", (0, 5, 0), "MalletFace")
    for y in (0.3, -0.3):
        kit.box(S, (0, y, head), (0.55, 0.09, 0.59), IRON_DARK, "CorrodedMetal", name="MalletBand")
    for i in range(3):
        kit.box(S, (0, 0, 0.18 - i * 0.15), (0.19, 0.22, 0.12), shade(LEATHER, 1 - 0.13 * (i % 2)), "Leather", (0, 0, 5 * i), "GripWrap")
    kit.attach(S, "TrailA", (0, -0.5, head))
    kit.attach(S, "TrailB", (0, 0.5, head))
    kit.attach(S, "OffGrip", (0, 0, -0.9))
    return kit


def beacon(k) -> Kit:
    """The headland light he steered for: an iron basket of coals on a chain, on a stump of its own pole.

    `Link1..4` and `Basket` hang on Motor6Ds `Chain1..5`, each reaching along -Z from its joint. In the file they lie
    in one straight line; in play PoseSolver.chain lets them hang, trail and swing."""
    kit = Kit("Beacon", k)
    shaft(kit, 2.5, 0.95, 0.2, 0.2, shade(OAK, 0.8))
    end = 0.95 - 2.5
    for z in (0.7, 0.55, -1.2):
        kit.box(S, (0, 0, z), (0.25, 0.25, 0.1), IRON_DARK, "CorrodedMetal", name="ShaftBand")
    for i in range(5):
        kit.box(S, (0, 0, 0.24 - i * 0.13), (0.27, 0.27, 0.11), shade(ROPE, 1 - 0.1 * (i % 3)), "Fabric", (0, 0, (5, -4)[i % 2]), "GripRope")
    kit.box(S, (0, 0, end), (0.28, 0.28, 0.22), IRON_DARK, "CorrodedMetal", name="ShaftCap")
    kit.attach(S, "ChainRoot", (0, 0, end - 0.1))
    kit.attach(S, "OffGrip", (0, 0, 0.75))

    parent, z, step = S, end - 0.1, 0.72
    for i in range(LINKS + 1):
        last = i == LINKS
        name = "Basket" if last else f"Link{i + 1}"
        size, mid = ((0.72, 0.72, 0.1), z - 0.98) if last else ((0.09, 0.09, 0.3), z - step / 2)
        p = kit._part("Part", name, size, cf(0, 0, mid), IRON_DARK, "CorrodedMetal")
        p["Massless"] = True
        base = kit.bones[parent]
        a, b, j = kit.frames[id(base)].p, kit.frames[id(p)].p, (0, 0, z * k)
        p.add(Inst("Motor6D", f"Chain{i + 1}", Part0=base, Part1=p, C0=CF([j[n] - a[n] for n in range(3)]), C1=CF([j[n] - b[n] for n in range(3)])))
        kit.bones[name] = p
        kit.model.add(p)
        if not last:
            for n, dz in enumerate((-0.18, 0.18)):  # two forged links, turned against each other
                for s in (1, -1):
                    off = (0.13 * s, 0) if n else (0, 0.13 * s)
                    kit.box(name, (*off, mid + dz), (0.08, 0.08, 0.42), shade(IRON, 0.85 + 0.12 * n), "CorrodedMetal", name="ChainLink")
                for s in (1, -1):
                    kit.box(name, (0, 0, mid + dz + 0.19 * s), (0.33, 0.08, 0.08) if n else (0.08, 0.33, 0.08), shade(IRON, 0.85 + 0.12 * n), "CorrodedMetal", name="ChainLink")
            z -= step
        parent = name
    B = "Basket"  # opening towards the chain, foot away from it
    kit.box(B, (0, 0, z - 0.06), (0.2, 0.2, 0.14), IRON_DARK, "CorrodedMetal", name="BasketRing")
    for s in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        kit.tube(B, (0, 0, z - 0.06), (0.42 * s[0], 0.42 * s[1], z - 0.52), 0.06, IRON, "CorrodedMetal", name="BasketStay")
        kit.tube(B, (0.46 * s[0], 0.46 * s[1], z - 0.5), (0.3 * s[0], 0.3 * s[1], z - 1.4), 0.1, shade(RUST, 0.8), "CorrodedMetal", name="BasketBar")
    for s in (1, -1):
        kit.tube(B, (0.5 * s, 0, z - 0.5), (0.33 * s, 0, z - 1.4), 0.09, shade(RUST, 0.95), "CorrodedMetal", name="BasketBar")
        kit.tube(B, (0, 0.5 * s, z - 0.5), (0, 0.33 * s, z - 1.4), 0.09, shade(RUST, 0.95), "CorrodedMetal", name="BasketBar")
    for dz, w in ((0.52, 1.0), (0.98, 0.84)):
        for s in (1, -1):
            kit.box(B, (0, s * w / 2, z - dz), (w + 0.08, 0.09, 0.12), IRON_DARK, "CorrodedMetal", name="BasketHoop")
            kit.box(B, (s * w / 2, 0, z - dz), (0.09, w + 0.08, 0.12), IRON_DARK, "CorrodedMetal", name="BasketHoop")
    kit.box(B, (0, 0, z - 1.4), (0.74, 0.74, 0.12), IRON_DARK, "CorrodedMetal", name="BasketFoot")
    # What is left of the fire: charred wood with a red heart.
    kit.box(B, (0, 0, z - 1.12), (0.56, 0.56, 0.44), (255, 116, 40), "Neon", (0, 0, 20), "Embers")
    for i, (x, y, turn) in enumerate(((0.16, 0.1, 30), (-0.18, 0.04, -25), (0.02, -0.18, 70))):
        kit.box(B, (x, y, z - 0.86 - 0.05 * i), (0.2, 0.2, 0.56), shade((44, 36, 32), 1 + 0.2 * (i % 2)), "Slate", (turn / 3, turn, turn), "Charcoal")
    kit.bones[B].add(Inst("PointLight", "Glow", Color=(255, 138, 66), Brightness=1.3, Range=16, Shadows=False))
    kit.attach(B, "TrailA", (0, 0, z - 1.4))
    kit.attach(B, "TrailB", (0, 0, z - 0.3))
    return kit
