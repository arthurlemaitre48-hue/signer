#!/usr/bin/env python3
"""Hero mesh checks that need no Studio: python3 tests/test_meshes.py   (--dump writes the fixture for test_meshcodec.luau)"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
import numpy as np  # noqa: E402

from builder import mesh_detail, meshes, rigs, world  # noqa: E402
from builder.mesh_core import box_uv  # noqa: E402

PACKS, SOURCES = meshes.packs(), meshes.module_sources()


def unpacked(s):
    p = s["pos"] / 4095 * s["size"] - s["size"] / 2
    e = s["oct"] / 255 * 2 - 1
    z = 1 - np.abs(e).sum(1)
    n = np.column_stack([e + np.where(e >= 0, 1, -1) * np.minimum(z, 0)[:, None], z])
    return p, n / np.linalg.norm(n, axis=1, keepdims=True), box_uv(p + s["center"], s["chart"], int(s["long"]), float(s["uv_scale"]))


def dump(path):
    out = {"index": SOURCES["Index"], "modules": {k: v for k, v in SOURCES.items() if k != "Index"}, "meshes": {}}
    for i, secs in PACKS.items():
        rows = []
        for s in secs:
            p, n, uv = unpacked(s)
            pick = np.linspace(0, len(p) - 1, 40).astype(int)
            t = s["tri"].astype(np.int64)
            rows.append(dict(pick=pick.tolist(), pos=p[pick].tolist(), nrm=n[pick].tolist(), uv=uv[pick].tolist(), col=(s["col"][pick] / 255).tolist(),
                             tri=t[:: max(1, len(t) // 50)].tolist(), step=max(1, len(t) // 50), sum=int((t * [1, 2, 3]).sum())))
        out["meshes"][i] = rows
    nrm, rough = mesh_detail.maps("wood")
    s = mesh_detail.SETS["wood"]
    out["detail"] = dict(n=mesh_detail.N, bump=s.bump, low=s.rough_low, high=s.rough_high, normal=nrm[::17, ::13].tolist(), rough=rough[::17, ::13].tolist())
    path.parent.mkdir(exist_ok=True)
    path.write_text(json.dumps(out))


def main():
    fails = []

    def check(ok, what):
        if not ok:
            fails.append(what)

    check(set(PACKS) == meshes.SHIPPED, f"missing packs: {meshes.SHIPPED - set(PACKS)}")
    total = sum(map(len, SOURCES.values()))
    check(total < 6_000_000, f"{total} characters of mesh data")
    for name, src in SOURCES.items():
        check(src.startswith("--!strict"), f"{name} not strict")
        check(len(src) < 199_000, f"{name} too long for one script")
    check(not re.search(r"head_|torso|hand_|cloak", SOURCES["Index"]), "body meshes are shipped")
    for i, secs in PACKS.items():
        tris = sum(len(s["tri"]) for s in secs)
        check(2000 <= tris <= 25000, f"{i}: {tris} triangles")
        for s in secs:
            p, n, uv = unpacked(s)
            check(len(p) < 60_000 and len(s["tri"]) <= 20_000, f"{i}/{s['material']} over the EditableMesh limit")
            check(s["tri"].max() == len(p) - 1 and len(np.unique(s["tri"])) == len(p), f"{i}/{s['material']} loose vertices")
            check(np.isfinite(uv).all() and np.isfinite(n).all(), f"{i}/{s['material']} not finite")
            a, b, c = (p[s["tri"][:, k]] for k in range(3))
            face = np.cross(b - a, c - a)
            area = np.linalg.norm(face, axis=1)
            if s["material"] != "needle":  # two-sided blades have bent normals on purpose
                out = np.einsum("ij,ij->i", face, n[s["tri"]].mean(1)) > 0
                limit = 0.93 if s["material"] == "snow" else 0.97  # snow is drawn from both sides
                check((area * out).sum() / area.sum() > limit, f"{i}/{s['material']} wound the wrong way: {(area * out).sum() / area.sum():.3f}")
    # tags
    folders = rigs.build_rigs(), rigs.build_weapons()
    n = meshes.tag_rigs(*folders)
    check(n == 6, f"{n} weapon and shield hosts, expected 6")
    for f in folders:
        for i in f.walk():
            if "HeroMesh" in i.attrs or "HeroHides" in i.attrs:
                own = i.name.startswith("Shield") or i.attrs.get("HeroMesh") or i.attrs.get("Limb") == "Handle" or any(i in m.children for m in f.walk() if m.find("Handle"))
                check(own and i.attrs.get("HeroMesh", "axe") in meshes.SHIPPED, f"body part tagged: {i.name}")
    # the mesh edge has to sit where the trail attachments are
    axe = folders[1].find("Axe").find("Handle")
    iron = next(s for s in PACKS["axe"] if s["material"] == "iron")
    p = (unpacked(iron)[0] + iron["center"]) * axe.attrs["HeroScale"] + axe.attrs["HeroOffset"]
    trail = np.array(axe.find("TrailA")["CFrame"].p)
    check(np.linalg.norm(p - trail, axis=1).min() < 0.12, "TrailA is off the axe blade")
    w = world.build()
    m = meshes.tag_world(w)
    check(m > 50, f"only {m} world hosts")
    shown = 0
    for model in w.walk():
        b = model.find("Bounds")
        if b is None or "HeroMesh" not in b.attrs:
            continue
        shown += 1
        size = np.array(b["Size"])
        pts = np.concatenate([unpacked(s)[0] + s["center"] for s in PACKS[b.attrs["HeroMesh"]]]) * b.attrs["HeroScale"]
        check((np.ptp(pts, axis=0) < size * [2.1, 1.35, 1.6] + 0.6).all(), f"{model.name} {b.attrs['HeroMesh']} much larger than its box")
        check(any(q.attrs.get("HeroHides") for q in model.walk()), f"{model.name} hides nothing")
    print(f"{len(PACKS)} meshes, {total / 1e6:.2f} MB, {n} + {m} hosts, {len(fails)} failures")
    for f in fails:
        print("FAIL", f)
    return 1 if fails else 0


if __name__ == "__main__":
    if "--dump" in sys.argv:
        dump(ROOT / ".cache/mesh_fixture.json")
    else:
        sys.exit(main())
