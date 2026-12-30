#!/usr/bin/env python3
"""Checks of the Chapter Two world that need no Studio: python3 tests/test_halls.py"""
import base64
import hashlib
import math
import re
import sys
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
import numpy as np  # noqa: E402

from builder import halls, halls_land as L, terrain as T, world  # noqa: E402
from builder.rbxlx import Inst, Writer, is_a  # noqa: E402

WORLD = halls.build()
FOLDERS = {c.name: c for c in WORLD.children}
MARK = {m.name: m for m in FOLDERS["Markers"].children}
PARTS = [i for n in ("Props", "Fires") for i in FOLDERS[n].walk() if is_a(i.cls, "BasePart")]
box = lambda p: (p, p["CFrame"].inverse(), tuple(v / 2 for v in p["Size"]))
SOLID = [box(p) for p in PARTS if p["CanCollide"]]
SEEN = [box(p) for p in PARTS if p.props.get("Transparency", 0) < 1]
FIRES = {f.name: f for f in FOLDERS["Fires"].children}
STEP, SIZE = 1.5, int(512 / 1.5)
at = lambda i: -256 + (i + 0.5) * STEP
cell = lambda p: (int((p[2] + 256) / STEP), int((p[0] + 256) / STEP))
pos = lambda n: (FIRES[n].find("Stand") if n in FIRES else MARK[n])["CFrame"].p


def inside(pt, grow, things):
    for p, inv, half in things:
        q = inv.point(pt)
        if all(abs(q[i]) <= half[i] + grow for i in range(3)):
            return p
    return None


def cells(p, inv, half, grow=1.2):
    r = math.sqrt(sum(v * v for v in half)) + grow
    x, _, z = p["CFrame"].p
    for j in range(max(0, int((z - r + 256) / STEP)), min(SIZE, int((z + r + 256) / STEP) + 1)):
        for i in range(max(0, int((x - r + 256) / STEP)), min(SIZE, int((x + r + 256) / STEP) + 1)):
            yield j, i


def survey():
    """What feet stand on (terrain or a WalkDeck), and which cells a solid part blocks at knee, chest and head."""
    h = np.array([[L.height_at(at(i), at(j)) for i in range(SIZE)] for j in range(SIZE)])
    land = h.copy()
    for p, inv, half in SOLID:
        if p.name == "WalkDeck":
            top = p["CFrame"].point((0, half[1], 0))[1]
            for j, i in cells(p, inv, half):
                q = inv.point((at(i), top, at(j)))
                if abs(q[0]) <= half[0] and abs(q[2]) <= half[2] and land[j, i] < top:
                    h[j, i] = top
    free = np.ones((SIZE, SIZE), bool)
    for p, inv, half in SOLID:
        for j, i in cells(p, inv, half):
            if free[j, i]:
                for up in (1.3, 3.0, 4.8):
                    q = inv.point((at(i), h[j, i] + up, at(j)))
                    if all(abs(q[k]) <= half[k] + 0.8 for k in range(3)):
                        free[j, i] = False
                        break
    return free & (h > -3.5), h


FREE, HIGH = survey()


def without(*names):
    """The map with these markers standing in the way."""
    free = FREE.copy()
    for n in names:
        b = box(MARK[n])
        for j, i in cells(*b):
            q = b[1].point((at(i), HIGH[j, i] + 3, at(j)))
            if all(abs(q[k]) <= b[2][k] + 0.8 for k in range(3)):
                free[j, i] = False
    return free


def flood(free, start, climb=math.tan(math.radians(40)), drops=False):
    """Cells within reach. With drops, a body may also fall any distance."""
    s = cell(start)
    assert free[s], ("start is blocked", start)
    seen, q = {s}, deque([s])
    while q:
        j, i = q.popleft()
        for dj, di in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            c = (j + dj, i + di)
            if 0 <= c[0] < SIZE and 0 <= c[1] < SIZE and c not in seen and free[c]:
                up = HIGH[c] - HIGH[j, i]
                if up <= climb * STEP and (drops or up >= -climb * STEP - 0.3):
                    seen.add(c)
                    q.append(c)
    return seen


GATES = [f"Gate_{h}" for h in halls.HALLS]


def test_markers():
    want = ["Spawn2", "Ferry", *GATES, "BossSpawn", "BossArena", "BossGate", "Actor_Canvas", "Actor_YlvaBoss", "Actor_Ylva2", *halls.CAMERAS,
            *(f"Talk_{n}" for n in halls.TALKERS), *(f"Extra_{h}_{i}" for h in halls.HALLS for i in (1, 2))]
    assert not [n for n in want if n not in MARK], [n for n in want if n not in MARK]
    assert len(MARK) == len(FOLDERS["Markers"].children), "duplicate marker names"
    enemies = [m.attrs["Kind"] for n, m in MARK.items() if n.startswith("Enemy_")]
    assert 16 <= len(enemies) <= 20 and set(enemies) == {"Draugr", "Shieldman", "Guard"}
    assert all(m.attrs["Kind"] == "Guard" for n, m in MARK.items() if n.startswith("Extra_"))
    guards = [m for m in MARK.values() if m.attrs.get("Kind") == "Guard"]
    assert all(m.attrs["Hall"] in halls.HALLS and (m.name.startswith("Enemy") or m.attrs["Hall"] in m.name) for m in guards)
    assert {m.attrs["Hall"] for m in guards if m.name.startswith("Enemy")} == set(halls.HALLS)
    assert abs(MARK["BossArena"].attrs["Radius"] - 42) < 3
    for m in MARK.values():
        assert m["Anchored"] and m["Transparency"] == 1 and m["CanCollide"] == (m.name in GATES), m.name


def test_fires_and_gates():
    assert set(FIRES) == {"AudsFarm", "Kaldvik", "Hollowness", "Ternholt"}
    for n, f in FIRES.items():
        assert f.attrs["FireId"] == n and f.attrs["Title"] and "Shorefire" in f.tags and f.find("FireRing")["PrimaryPart"]
        x, y, z = f["PrimaryPart"]["CFrame"].p
        assert 0 < y - L.height_at(x, z) < 1.6, n
        s = pos(n)
        assert not inside((s[0], s[1] + 3, s[2]), 1.2, SOLID), n
    for h in halls.HALLS:
        g = FOLDERS["Props"].find(f"HallGate_{h}")
        assert g.cls == "Model" and all(g.find(n).find("Hinge") and not g.find(n)["CanCollide"] for n in ("LeafL", "LeafR"))


def test_feet_on_ground():
    for n in MARK:
        if n.startswith(("Enemy", "Extra", "Spawn2", "Talk_", "BossSpawn", "Actor_Canvas", "Actor_YlvaBoss")):
            x, y, z = pos(n)
            assert abs(y - HIGH[cell((x, y, z))]) < 0.75 and y > 1, (n, y, HIGH[cell((x, y, z))])
            if not n.startswith("Talk"):
                assert abs(y - L.height_at(x, z)) < 0.05, n
            hit = inside((x, y + 3, z), 1.0, SOLID)
            assert not hit, (n, "stands inside", hit.name)
    x, y, z = pos("Actor_Ylva2")
    deck = [p["CFrame"].p[1] for p, inv, half in SEEN if p.name == "Deck" and all(abs(inv.point((x, y, z))[i]) <= half[i] + 0.6 for i in range(3))]
    assert deck and min(abs(d - y) for d in deck) < 0.4, "Ylva does not sit in the boat"


def test_ways():
    start = pos("Spawn2")
    shut = flood(without(*GATES, "BossGate"), start)
    goals = [n for n in MARK if n.startswith(("Enemy_", "Extra_", "Talk_"))] + list(FIRES) + ["Ferry"]
    lost = [n for n in goals if cell(pos(n)) not in shut]
    assert not lost, f"not reached by the long way: {lost}"
    # short ways: the long one is walled off, and only the open gate lets anyone through
    X, Z = np.meshgrid([at(i) for i in range(SIZE)], [at(j) for j in range(SIZE)])
    for h, long_way in (("Kaldvik", (Z > 30) & (X < -30)), ("Hollowness", (X > 32) & (Z > 30) | (X < -14) & (Z > 30) & (Z < 150)), ("Ternholt", (Z > 34) & (X > 40) | (Z > 6) & (X > 40) & (X < 125))):
        wall = without(*[g for g in GATES if g != f"Gate_{h}"], "BossGate")
        wall[long_way] = False
        assert cell(pos(f"Talk_{ {v: k for k, v in halls.TALKERS.items()}[h] }")) in flood(wall, start), (h, "short way does not go through")
        closed = wall & without(f"Gate_{h}")
        assert cell(pos(h)) not in flood(closed, start, math.tan(math.radians(45)), True), (h, "the gate can be walked round")


def test_beach_is_shut():
    hard = math.tan(math.radians(55))
    for free in (without("BossGate"),):  # every hall gate open, any fall allowed
        seen = flood(free, pos("Spawn2"), hard, True)
        assert cell(pos("BossSpawn")) not in seen, "the beach can be reached with its gate shut"
        held = flood(free, pos("BossSpawn"), hard, True)
        assert cell(pos("Ternholt")) not in held and max(math.hypot(at(i) - L.ARENA[0], at(j) - L.ARENA[1]) for j, i in held) < 52, "the arena leaks"
    assert cell(pos("BossSpawn")) in flood(FREE, pos("Spawn2"))
    a = [L.height_at(L.ARENA[0] + r * math.cos(t), L.ARENA[1] + r * math.sin(t)) for r in (0, 15, 30, 41) for t in range(7)]
    assert max(a) - min(a) < 0.05, "arena is not flat"


def test_no_way_off_and_no_traps():
    hard = math.tan(math.radians(55))
    seen = flood(FREE, pos("Spawn2"), hard, True)
    assert not [c for c in seen if min(c) == 0 or max(c) == SIZE - 1], "the player can walk off the map"
    # wherever a fall may end, there is a walk back to a fire
    back = set()
    for f in FIRES:
        back |= flood(FREE, pos(f), hard)
    stuck = [c for c in seen if c not in back]
    pockets = []
    left = set(stuck)
    while left:
        c = next(iter(left))
        grp, q = {c}, [c]
        while q:
            j, i = q.pop()
            for o in ((j + 1, i), (j - 1, i), (j, i + 1), (j, i - 1)):
                if o in left and o not in grp:
                    grp.add(o)
                    q.append(o)
        left -= grp
        out = flood(FREE, (at(c[1]), 0, at(c[0])), hard, True)
        if len(grp) > 2 and not out & back:
            pockets.append((len(grp), round(at(c[1])), round(at(c[0]))))
    assert not pockets, f"no way back from {pockets}"


def test_cameras():
    dollies = halls.PAIRS + [(c, c) for c in halls.TALKCAMS]
    for a, b in dollies:
        for t in (0, 0.25, 0.5, 0.75, 1):
            pa, pb = pos(a), pos(b)
            e = tuple(pa[i] + (pb[i] - pa[i]) * t for i in range(3))
            assert e[1] > max(L.height_at(e[0], e[2]), 0) + 1.2, (a, t)
            hit = inside(e, 0.4, SEEN)
            assert not hit, (a, t, hit.name)
    # the subject is in the picture and nothing stands before the face
    for cam, who, up, fov in [(f"TalkCam_{n}", f"Talk_{n}", 4.7, 45) for n in halls.TALKERS] + [("BossCam_A", "Actor_Canvas", 7, 45), ("BossCam_B", "Actor_Canvas", 7, 45), ("Row_2A", "Actor_Ylva2", 3.6, 42), ("Row_2B", "Actor_Ylva2", 3.6, 42)]:
        x, y, z = pos(who)
        face, eye = (x, y + up, z), pos(cam)
        q = MARK[cam]["CFrame"].inverse().point(face)
        k = math.tan(math.radians(fov / 2))
        assert q[2] < 0 and abs(q[0] / q[2]) < k * 16 / 9 * 0.8 and abs(q[1] / q[2]) < k * 0.9, (cam, "does not see", who)
        for s in range(1, 30):
            e = tuple(eye[i] + (face[i] - eye[i]) * s / 31 for i in range(3))
            hit = inside(e, 0.1, SEEN)
            assert not hit, (cam, hit.name, "in front of the face")


def test_budget():
    s = world.stats(WORLD)
    assert s["parts"] <= 6000, s
    lights = [i for i in WORLD.walk() if is_a(i.cls, "Light")]
    assert len(lights) < 60 and sum(bool(i.props.get("Shadows")) for i in lights) <= 7, (len(lights), sum(bool(i.props.get("Shadows")) for i in lights))
    assert all(i.props.get("Range", 8) <= 60 for i in lights)
    for i in WORLD.walk():
        if is_a(i.cls, "BasePart"):
            assert i["Anchored"] and all(0.05 <= v < 200 for v in i["Size"]), i.name


def test_swappable_models():
    n = {}
    for m in FOLDERS["Props"].walk():
        if m.cls == "Model" and m.name in ("Prow", "Rock", "Runestone", "Pine", "Driftwood"):
            assert m["PrimaryPart"] in m.children and m["PrimaryPart"]["Transparency"] == 1, m.name
            n[m.name] = n.get(m.name, 0) + 1
    assert len(n) == 5, n


def test_nothing_floats():
    """Every model that stands on land has something at or under the ground."""
    for m in FOLDERS["Props"].children:
        if m.name in ("ArenaEdge", "MapEdge", "Bridge", "Boat_Ferry", "Jetty", "Wreck_Heron"):
            continue
        gap = min((p["CFrame"].p[1] - 0.5 * sum(abs(p["CFrame"].r[3 + a]) * p["Size"][a] for a in range(3)) - L.height_at(p["CFrame"].p[0], p["CFrame"].p[2])
                   for p in m.walk() if is_a(p.cls, "BasePart")), default=0)
        assert gap < 0.1, (m.name, gap)


def test_terrain_module():
    src = halls.module_source()
    assert src.startswith("--!strict") and len(src) < 190_000 and max(map(len, src.split("\n"))) < 4100
    raw = b"".join(base64.b64decode(c) for c in re.findall(r'\t\t"([A-Za-z0-9+/=]+)",', src))
    h, m = L.maps()
    assert len(raw) == T.N * T.N * 3 and src.count("material = Enum.Material.") == len(L.MATERIALS) > m.max()
    back = np.frombuffer(raw[: T.N * T.N * 2], "<u2").reshape(T.N, T.N) / T.HEIGHT_SCALE - T.HEIGHT_OFFSET
    assert np.abs(back - h).max() < 0.01 and (np.frombuffer(raw[T.N * T.N * 2:], "u1") == m.ravel()).all()


def test_same_twice():
    text = Writer().document([Inst("Workspace", "Workspace", [WORLD])])
    assert "NaN" not in text
    assert hashlib.sha256(Writer().document([halls.build()]).encode()).digest() == hashlib.sha256(Writer().document([halls.build()]).encode()).digest()
    assets = set(re.findall(r"(rbxassetid[^<]*|rbxasset://[^<]*)", text))
    assert all(a.startswith("rbxasset://textures/particles/") for a in assets), assets


if __name__ == "__main__":
    bad = 0
    for name, fn in list(globals().items()):
        if name.startswith("test_"):
            try:
                fn()
                print("ok  ", name)
            except AssertionError as e:
                bad += 1
                print("FAIL", name, e)
    print(world.stats(WORLD))
    sys.exit(bool(bad))
