"""python3 -m unittest tests.test_rigs"""
import math
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from builder.rbxlx import Inst, Writer  # noqa: E402
from builder.rigkit import JOINTS  # noqa: E402
from builder.blocky_halls import HALLS, guard  # noqa: E402
from builder.rigs import build_rigs, build_weapons, describe, parts_of  # noqa: E402

RIGS = {m.name: m for m in build_rigs().children}
WEAPONS = {m.name: m for m in build_weapons().children}
ARMED = ("Draugr", "Shieldman", "Hallvard", "Guard", "Canvas", "Aud")
BUDGET = dict(Guard=130, Canvas=200, Asgrim=130, Thyra=130, Orm=130, Aud=130)
IDENTITY = (1, 0, 0, 0, 1, 0, 0, 0, 1)


def joints(m):
    return [i for i in m.walk() if i.cls in ("Motor6D", "Weld")]


def world_size_y(p):
    r = p["CFrame"].r
    return sum(abs(r[3 + i]) * p["Size"][i] for i in range(3)) / 2


class Rigs(unittest.TestCase):
    def test_names(self):
        self.assertEqual(set(RIGS), {"Ylva", "Draugr", "Shieldman", "Hallvard", *BUDGET})
        self.assertEqual(set(WEAPONS), {"Axe", "Oar"})

    def test_r15_motors(self):
        for name, m in RIGS.items():
            motors = {j.name: j for j in joints(m) if j.cls == "Motor6D"}
            for joint, (parent, child) in JOINTS.items():
                j = motors[joint]
                self.assertEqual((j["Part0"].name, j["Part1"].name), (parent, child), name)
                self.assertIn(j, j["Part1"].children)
            for j in motors.values():
                for c in ("C0", "C1"):
                    for a, b in zip(j[c].r, IDENTITY):
                        self.assertAlmostEqual(a, b, msg=f"{name}.{j.name}.{c} is rotated")

    def test_joints_agree_with_layout(self):
        for name, m in {**RIGS, **WEAPONS}.items():
            for j in joints(m):
                a, b = j["Part0"]["CFrame"] * j["C0"], j["Part1"]["CFrame"] * j["C1"]
                for x, y in zip(a.p + a.r, b.p + b.r):
                    self.assertAlmostEqual(x, y, 5, f"{name}.{j['Part1'].name} would jump")

    def test_everything_hangs_on_the_root(self):
        for name, m in {**RIGS, **WEAPONS}.items():
            links = joints(m)
            seen, more = {id(m["PrimaryPart"])}, True
            while more:
                more = False
                for j in links:
                    a, b = id(j["Part0"]), id(j["Part1"])
                    if (a in seen) != (b in seen):
                        seen |= {a, b}
                        more = True
            loose = [p.name for p in parts_of(m) if id(p) not in seen]
            self.assertEqual(loose, [], name)
            self.assertEqual(len(links), len(parts_of(m)) - 1, f"{name}: a part has two parents")

    def test_physics_flags(self):
        for name, m in RIGS.items():
            for p in parts_of(m):
                self.assertFalse(p["Anchored"])
                self.assertEqual(p["CanCollide"], p.name == "HumanoidRootPart", p.name)
                if p.attrs.get("Limb"):
                    self.assertTrue(p["Massless"] and not p["CanQuery"], p.name)
                    self.assertNotEqual(p.name, "Detail")
                    self.assertIn(p, [q for q in m.children] + m.find("Weapon").children if m.find("Weapon") else m.children)

    def test_standing_on_the_ground(self):
        heights = {"Ylva": 6.0, "Draugr": 6.0, "Shieldman": 6.35, "Hallvard": 8.4, "Guard": 6.3, "Canvas": 9.0, "Asgrim": 5.9, "Thyra": 5.9, "Orm": 6.2, "Aud": 6.0}
        for name, m in RIGS.items():
            hum, root = m.find("Humanoid"), m["PrimaryPart"]
            self.assertEqual(root.name, "HumanoidRootPart")
            self.assertAlmostEqual(root["CFrame"].p[1], hum["HipHeight"] + root["Size"][1] / 2)
            body = [p for p in m.children if p.cls in ("Part", "WedgePart")]
            low = min(p["CFrame"].p[1] - world_size_y(p) for p in body if "Foot" in p.name or "Foot" in p.attrs.get("Limb", ""))
            self.assertAlmostEqual(low, 0, delta=0.02, msg=name)
            top = max(p["CFrame"].p[1] + world_size_y(p) for p in body)
            self.assertAlmostEqual(top, heights[name], delta=0.35, msg=name)

    def test_attachments(self):
        self.assertTrue(RIGS["Ylva"].find("UpperTorso").find("LanternAttachment"))
        for m in RIGS.values():
            self.assertTrue(m.find("RightHand").find("Grip"))
        for n in ARMED:
            self.assertTrue(RIGS[n].find("RightHand").find("WeaponGrip"))
        handles = [w["PrimaryPart"] for w in WEAPONS.values()] + [RIGS[n].find("Weapon")["PrimaryPart"] for n in ARMED if n != "Canvas"]
        for h in handles:
            self.assertIn(h.name, ("Handle", "Shaft"))
            for a in ("Grip", "OffGrip", "TrailA", "TrailB"):
                self.assertTrue(h.find(a), a)
            self.assertLess(h.find("TrailA")["CFrame"].p[2], h.find("Grip")["CFrame"].p[2] - 1)

    def test_budget(self):
        for n, most in BUDGET.items():
            self.assertLessEqual(len(parts_of(RIGS[n])), most, n)

    def test_chain(self):
        w = RIGS["Canvas"].find("Weapon")
        links = {j.name: j for j in joints(w) if j.cls == "Motor6D"}
        self.assertEqual(sorted(links), [f"Chain{i}" for i in range(1, 6)])
        self.assertEqual([links[n]["Part1"].name for n in sorted(links)], ["Link1", "Link2", "Link3", "Link4", "Basket"])
        self.assertTrue(w["PrimaryPart"].find("ChainRoot") and w["PrimaryPart"].find("OffGrip"))
        self.assertTrue(w.find("Basket").find("TrailA"), "the blow is drawn by the basket")

    def test_halls(self):
        def dyed(m):
            return [(p["Color"], p.attrs["HallShade"]) for p in m.walk() if "HallShade" in p.attrs]
        looks = {h: dyed(guard(h)) for h in HALLS}
        self.assertEqual(RIGS["Guard"].attrs["Hall"], "Kaldvik")
        for hall, parts in looks.items():
            self.assertGreater(len(parts), 20)
            for colour, f in parts:  # what the client paints is what the builder painted
                for a, b in zip(colour, HALLS[hall]):
                    self.assertAlmostEqual(a, min(255, b * f), delta=2)
        source = (Path(__file__).resolve().parent.parent / "src/StarterPlayerScripts/Saltgrave/Play/PoseProps.luau").read_text()
        for hall, c in HALLS.items():
            self.assertIn(f"{hall} = Color3.fromRGB({c[0]}, {c[1]}, {c[2]})", source)

    def test_no_eyes_under_the_canvas(self):
        self.assertIsNone(RIGS["Canvas"].find("Head").find("Face"))

    def test_faces_are_drawn(self):
        seen = set()
        for name, m in RIGS.items():
            gui = next(i for i in m.walk() if i.name == "Face" and i.cls == "SurfaceGui")
            self.assertGreater(len(gui.children), 8, name)
            seen.add(tuple((f["Position"], f["Size"], f["BackgroundColor3"]) for f in gui.children))
        self.assertEqual(len(seen), len(RIGS), "two figures share a face")

    def test_serialises(self):
        doc = Writer().document([Inst("ServerStorage", "ServerStorage", [build_rigs(), build_weapons()])])
        self.assertIn("Icicle", doc)
        self.assertTrue(all(math.isfinite(v) for m in RIGS.values() for p in parts_of(m) for v in p["CFrame"].p))

    def test_part_list_is_current(self):
        doc = Path(__file__).resolve().parent.parent / "docs/RIGS.md"
        self.assertEqual(doc.read_text(), describe(), "run python3 -m builder.rigs")


if __name__ == "__main__":
    unittest.main()
