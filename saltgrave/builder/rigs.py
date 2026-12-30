"""Characters and weapons, built from parts. See rigkit.py for the modelling verbs.

    build_rigs()    -> Folder "Rigs"    {Ylva, Draugr, Shieldman, Hallvard, Guard, Canvas, Asgrim, Thyra, Orm, Aud}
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


def axe(name="Axe", length=2.75, back=0.72, worn=1.0, k=1.0) -> Kit:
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


def oar(name="Oar", k=1.0, length=6.6, back=1.75, drowned=False) -> Kit:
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




def shield(r: Rig, out=0.0):
    """Round board shield, its face away from the back of the left hand (-X at rest)."""
    b = "LeftHand"
    x, y, z = r.hand(-1)
    x += out - 0.3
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


def build_rigs() -> Inst:
    from . import blocky, blocky_halls as halls
    return Inst("Folder", "Rigs", [blocky.ylva(), blocky.draugr(), blocky.shieldman(), blocky.hallvard(), halls.guard(), halls.canvas(),
                                   halls.asgrim(), halls.thyra(), halls.orm(), halls.aud()])


def build_weapons() -> Inst:
    return Inst("Folder", "Weapons", [axe().model, oar().model])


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
           "`CloakPanel1..3` hang on extra Motor6Ds `Cloak1..3` (UpperTorso, then each other) which the animator swings.",
           "Weapons of chapter 2 have a main part `Shaft` instead of `Handle`. The Canvas' chain is `Link1..4` and `Basket` inside `Weapon`, on",
           "Motor6Ds `Chain1..5`; at rest they lie in line with the shaft, in play PoseSolver.chain swings them.",
           "A Guard's hall is the Model attribute `Hall` (Kaldvik, Hollowness, Ternholt). Parts with attribute `HallShade` are repainted by",
           "PoseProps on each client: hall colour times `HallShade`. `blocky_halls.guard(hall)` builds one already painted.", ""]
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
