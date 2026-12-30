#!/usr/bin/env python3
"""World checks that need no Studio: python3 tests/test_world.py"""
import base64
import math
import re
import sys
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
import numpy as np  # noqa: E402

from builder import lighting, terrain as T, world  # noqa: E402
from builder.rbxlx import CF, Inst, Writer, is_a  # noqa: E402

ROOT_INST = world.build()
FOLDERS = {c.name: c for c in ROOT_INST.children}
MARK = {m.name: m for m in FOLDERS["Markers"].children}
PARTS = [i for n in ("Props", "Fires") for i in FOLDERS[n].walk() if is_a(i.cls, "BasePart")]
SOLID = [p for p in PARTS if p["CanCollide"]]
SPACE = [(p, p["CFrame"].inverse(), tuple(v / 2 for v in p["Size"])) for p in SOLID]
FEET = [n for n in MARK if n.startswith(("Actor", "Enemy", "Spawn", "BossSpawn"))]


def inside(pt, grow=0.0, things=None):
    """First solid part whose box holds the point."""
    for p, inv, half in SPACE if things is None else things:
        q = inv.point(pt)
        if all(abs(q[i]) <= half[i] + grow for i in range(3)):
            return p
    return None


def test_markers():
    want = ["MenuCamera", "Spawn", "BossSpawn", "BossArena", "BossGate", "Actor_Ylva", "Actor_Hallvard", *(f"Actor_Dead{i}" for i in range(1, 5)), *world.CAMERAS]
    assert not [n for n in want if n not in MARK]
    assert MARK["BossArena"].attrs["Radius"] > 30
    kinds = [m.attrs["Kind"] for n, m in MARK.items() if n.startswith("Enemy_")]
    assert 10 <= len(kinds) <= 14 and set(kinds) == {"Draugr", "Shieldman"}, kinds
    for m in MARK.values():
        assert m["Anchored"] and not m["CanCollide"] and m["Transparency"] == 1, m.name
    assert len(MARK) == len(FOLDERS["Markers"].children), "duplicate marker names"


def test_fires():
    fires = {f.name: f for f in FOLDERS["Fires"].children}
    assert set(fires) == {"Landing", "Netmakers", "Shipgrave"}
    for n, f in fires.items():
        assert f.cls == "Model" and f.attrs["FireId"] == n and f.attrs["Title"] and "Shorefire" in f.tags
        x, y, z = f["PrimaryPart"]["CFrame"].p
        assert 0 < y - T.height_at(x, z) < 1.6
        s = f.find("Stand")["CFrame"].p
        assert abs(s[1] - T.height_at(s[0], s[2])) < 0.3 and not inside((s[0], s[1] + 3, s[2]), 1.2), n


def test_feet_on_ground():
    for n in FEET:
        x, y, z = MARK[n]["CFrame"].p
        ground = T.height_at(x, z)
        if n in ("Actor_Ylva", "Actor_Dead1", "Actor_Dead2", "Actor_Dead3", "Actor_Dead4"):  # they stand on wood
            decks = [p["CFrame"].point((0, p["Size"][1] / 2, 0))[1] for p, inv, half in SPACE
                     if all(abs(inv.point((x, y - 0.2, z))[i]) <= half[i] + 0.4 for i in range(3))]
            assert decks and min(abs(d - y) for d in decks) < 0.45, (n, y, decks)
        else:
            assert abs(y - ground) < 0.3 and y > 1, (n, y, ground)
        hit = inside((x, y + 3, z), 1.0)
        assert not hit, (n, "stands inside", hit.name)


def test_cameras():
    seen = [(p, p["CFrame"].inverse(), tuple(v / 2 for v in p["Size"])) for p in PARTS if p.props.get("Transparency", 0) < 1]
    for a, b in zip(["MenuCamera"] + world.CAMERAS[1::2], ["MenuCamera"] + world.CAMERAS[2::2]):
        for t in (0, 0.25, 0.5, 0.75, 1):  # the whole dolly, not only its ends
            pa, pb = MARK[a]["CFrame"].p, MARK[b]["CFrame"].p
            e = tuple(pa[i] + (pb[i] - pa[i]) * t for i in range(3))
            assert e[1] > max(T.height_at(e[0], e[2]), 0) + 1.2, (a, t)
            hit = inside(e, 0.4, seen)
            assert not hit, (a, t, hit.name)
        c = MARK[a]["CFrame"]
        for d in range(1, 12):
            q = c.point((0, 0, -d))
            assert q[1] > T.height_at(q[0], q[2]), (a, "looks into the ground")
    for n in ("End_2A", "End_2B"):  # the three jarls' sails all show
        c = MARK[n]["CFrame"].inverse()
        for i in (1, 2, 3):
            sail = next(m for m in FOLDERS["Props"].children if m.name == f"Sail_{i}")
            x, y, z = c.point(next(p for p in sail.walk() if p.name == "Mast")["CFrame"].p)
            assert z < 0 and abs(x / z) < math.tan(math.radians(26)) * 16 / 9, (n, i)


def walkable_grid():
    """1.5-stud cells: gentle enough, not in deep water, no solid thing between knee and head."""
    step = 1.5
    n = int(512 / step)
    ok = np.zeros((n, n), bool)
    at = lambda i: -256 + (i + 0.5) * step
    h = np.array([[T.height_at(at(i), at(j)) for i in range(n)] for j in range(n)])
    gz, gx = np.gradient(h, step)
    ok = (np.degrees(np.arctan(np.hypot(gx, gz))) < 40) & (h > -3.5)
    for p, inv, half in SPACE:
        r = math.sqrt(sum(v * v for v in half)) + 1.2
        x, y, z = p["CFrame"].p
        for j in range(max(0, int((z - r + 256) / step)), min(n, int((z + r + 256) / step) + 1)):
            for i in range(max(0, int((x - r + 256) / step)), min(n, int((x + r + 256) / step) + 1)):
                if ok[j, i]:
                    for up in (1.3, 3.0, 4.8):
                        q = inv.point((at(i), h[j, i] + up, at(j)))
                        if all(abs(q[k]) <= half[k] + 0.9 for k in range(3)):
                            ok[j, i] = False
                            break
    return ok, h, step


def flood(ok, h, step, start):
    cell = lambda p: (int((p[2] + 256) / step), int((p[0] + 256) / step))
    seen, q = {cell(start)}, deque([cell(start)])
    while q:
        j, i = q.popleft()
        for dj, di in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            c = (j + dj, i + di)
            if 0 <= c[0] < ok.shape[0] and 0 <= c[1] < ok.shape[1] and c not in seen and ok[c] and abs(h[c] - h[j, i]) < 1.5:
                seen.add(c)
                q.append(c)
    return seen, cell


def test_walk():
    ok, h, step = walkable_grid()
    seen, cell = flood(ok, h, step, MARK["Spawn"]["CFrame"].p)
    goals = {n: MARK[n]["CFrame"].p for n in MARK if n.startswith("Enemy_") or n in ("BossGate", "BossSpawn")}
    for f in FOLDERS["Fires"].children:
        goals[f.name] = f.find("Stand")["CFrame"].p
    lost = [n for n, p in goals.items() if cell(p) not in seen]
    assert not lost, f"cannot be reached on foot: {lost}"
    edge = [c for c in seen if min(c) == 0 or max(c) == ok.shape[0] - 1]
    assert not edge, "the player can walk off the map"
    # with the gate shut, nobody leaves the arena by land
    shut = ok.copy()
    gx, _, gz = MARK["BossGate"]["CFrame"].p
    for j in range(ok.shape[0]):
        for i in range(ok.shape[1]):
            if abs(-256 + (i + .5) * step - gx) < 1.6 and abs(-256 + (j + .5) * step - gz) < 7.75:
                shut[j, i] = False
    held, _ = flood(shut, h, step, MARK["BossSpawn"]["CFrame"].p)
    assert cell(MARK["Spawn"]["CFrame"].p) not in held, "the arena leaks"


def test_path_slope():
    worst = max(T.slope_at(x, z) for x, z, _ in T.path_samples())
    assert worst < 40, worst
    a = [T.height_at(T.ARENA[0] + r * math.cos(t), T.ARENA[1] + r * math.sin(t)) for r in (0, 15, 30, 41) for t in range(7)]
    assert max(a) - min(a) < 0.05, "arena is not flat"


def test_budget():
    s = world.stats(ROOT_INST)
    assert 5000 <= s["parts"] <= 7000, s
    assert s["lights"] < 60
    lights = [i for i in ROOT_INST.walk() if is_a(i.cls, "Light")]
    assert sum(bool(i.props.get("Shadows")) for i in lights) <= 6
    assert all(i.props.get("Range", 8) <= 60 for i in lights)
    for i in ROOT_INST.walk():
        if is_a(i.cls, "BasePart"):
            assert i["Anchored"], i.name
            assert all(0.05 <= v < 200 for v in i["Size"]), (i.name, i["Size"])


def test_swappable_models():
    """Props a sculpted mesh may replace: own Model, invisible PrimaryPart as bounds."""
    n = {}
    for m in FOLDERS["Props"].walk():
        for kind in ("Prow", "Rock", "Runestone", "Pine", "Driftwood"):
            if m.cls == "Model" and re.fullmatch(kind + r"(_\w+)?", m.name):
                assert m["PrimaryPart"] in m.children and m["PrimaryPart"]["Transparency"] == 1, m.name
                n[kind] = n.get(kind, 0) + 1
    assert len(n) == 5, n
    assert all(f.find("FireRing") and f.find("FireRing")["PrimaryPart"] for f in FOLDERS["Fires"].children)


def test_terrain_module():
    src = T.module_source()
    assert src.startswith("--!strict") and len(src) < 190_000
    raw = b"".join(base64.b64decode(c) for c in re.findall(r'\t\t"([A-Za-z0-9+/=]+)",', src))
    assert len(raw) == T.N * T.N * 3
    h, m = T.maps()
    back = np.frombuffer(raw[: T.N * T.N * 2], "<u2").reshape(T.N, T.N) / T.HEIGHT_SCALE - T.HEIGHT_OFFSET
    assert np.abs(back - h).max() < 0.01 and (np.frombuffer(raw[T.N * T.N * 2:], "u1") == m.ravel()).all()


def test_writes():
    ws = Inst("Workspace", "Workspace", [ROOT_INST], **lighting.workspace_props())
    text = Writer().document([ws, *lighting.services()])
    assert "NaN" not in text and len(text) > 1e6
    assets = set(re.findall(r"(rbxassetid[^<]*|rbxasset://[^<]*)", text))
    assert all(a.startswith("rbxasset://textures/particles/") for a in assets), assets
    assert abs(math.sqrt(sum(v * v for v in lighting.SUN)) - 1) < 0.01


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
    print(world.stats(ROOT_INST))
    sys.exit(bool(bad))
