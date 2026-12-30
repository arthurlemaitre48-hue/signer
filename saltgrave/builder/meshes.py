"""Hero meshes: registry, packing, tagging. See docs/MESHES.md.

    module_sources() -> {module name: Luau source} for ReplicatedStorage.Saltgrave.MeshData
    tag_rigs(rigs_folder, weapons_folder)   marks weapons and the shield, never limbs, heads or cloaks
    tag_world(world)                        marks prows, rocks, stones, trees, driftwood and fire rings
    python3 -m builder.meshes [ids]                           sculpt again, write the packs and the .obj archive

Sculpting needs numpy, scipy, scikit-image and fast-simplification. The packed result lives in
assets/meshes/packed, so a normal build only needs numpy. Fighters are blocky avatars, so the body
meshes (mesh_body.py, mesh_heads.py) are kept as source and packs but are not shipped: see SHIPPED.
"""
from __future__ import annotations

import base64
import hashlib
import sys
import zipfile
from functools import cache
from pathlib import Path

import numpy as np

from .rbxlx import is_a

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets/meshes"
PACKED = OUT / "packed"
CHUNK = 180_000  # characters per ModuleScript; Studio's script editor stops at 200 000
FIELDS = ("pos", "oct", "chart", "col", "tri", "center", "size", "tint", "long", "uv_scale")

SHIPPED = {"axe", "oar", "oar_drowned", "shield", "prow_heron", "prow_spiral", "runestone", "pine1", "pine2", "driftwood", "fire_ring", "rock1", "rock2", "rock3", "rock4"}
KEEP = {"Horn", "Contact", "Coal", "Bounds", "Collider"}  # never hidden
# world model name -> (mesh ids, size of the box the mesh was sculpted in)
WORLD = {"Rock": (("rock1", "rock2", "rock3", "rock4"), (4.5, 3.0, 4.2)), "Pine": (("pine1", "pine2"), (8.4, 20.0, 8.4)), "Runestone": (("runestone",), (3.91, 7.0, 1.4)),
         "Driftwood": (("driftwood",), (7.5, 1.6, 4.0)), "FireRing": (("fire_ring",), (5.6, 1.4, 5.6)), "Prow": (("prow_heron", "prow_spiral"), (1.3, 8.2, 5.1))}


# ------------------------------------------------------------------- registry
def registry() -> dict:
    """id -> function that sculpts it. Imports the sculpting code, so only call it when needed."""
    from . import mesh_body, mesh_heads, mesh_props
    reg = {"head_ylva": mesh_heads.ylva, "head_rower": mesh_heads.rower, "head_shieldman": mesh_heads.shieldman, "head_hallvard": mesh_heads.hallvard, **mesh_body.registry()}
    return {**reg, **mesh_props.registry()}


def _files(mesh_id):
    if mesh_id in SHIPPED:
        return ("mesh_core", "mesh_heads", "mesh_body", "mesh_props")
    return ("mesh_core", "mesh_heads") if mesh_id.startswith("head_") else ("mesh_core", "mesh_heads", "mesh_body")


@cache
def _stamp(files):
    return hashlib.sha256(b"".join((HERE / f"{f}.py").read_bytes() for f in files)).hexdigest()[:16]


def sections(mesh_id):
    from .mesh_core import unwrap
    return [unwrap(s) for s in registry()[mesh_id]()]


def _sculpt(mesh_id):
    from .mesh_core import pack
    out = {"stamp": np.array(_stamp(_files(mesh_id)))}
    parts = [pack(s) for s in registry()[mesh_id]()]
    out["materials"] = np.array([p.material for p in parts])
    for i, p in enumerate(parts):
        for f in FIELDS:
            out[f"{f}{i}"] = getattr(p, f)
    PACKED.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(PACKED / f"{mesh_id}.npz", **out)
    return mesh_id


def refresh(ids=None, force=False) -> None:
    """Sculpt what is missing or older than its source."""
    todo = []
    for i in ids or sorted(SHIPPED):
        f = PACKED / f"{i}.npz"
        if force or not f.exists() or str(np.load(f)["stamp"]) != _stamp(_files(i)):
            todo.append(i)
    if not todo:
        return
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor() as ex:
        for done in ex.map(_sculpt, todo):
            print("sculpted", done, flush=True)


def available() -> set[str]:
    return {i for i in SHIPPED if (PACKED / f"{i}.npz").exists()}


def packs() -> dict[str, list[dict]]:
    """id -> sections, each a dict of arrays, from assets/meshes/packed. Only what ships."""
    out = {}
    for f in (PACKED / f"{i}.npz" for i in sorted(available())):
        z = np.load(f)
        out[f.stem] = [dict(material=str(m), **{k: z[f"{k}{i}"] for k in FIELDS}) for i, m in enumerate(z["materials"])]
    return out


# ------------------------------------------------------------------- modules
def _leb(codes) -> bytes:
    out = bytearray()
    for c in codes:
        while c > 127:
            out.append(c & 127 | 128)
            c >>= 7
        out.append(c)
    return bytes(out)


def encode_indices(tri) -> bytes:
    """High-water-mark coding: 0 means 'the next new vertex', n means 'n back from it'."""
    codes, high = [], 0
    for v in tri.ravel().tolist():
        codes.append(high - v)
        high += v == high
    return _leb(codes)


def encode_positions(pos) -> bytes:
    """Step from the vertex before, zigzag."""
    d = np.diff(pos.astype(np.int32), axis=0, prepend=np.zeros((1, 3), np.int32)).ravel()
    return _leb((np.where(d < 0, -2 * d - 1, 2 * d)).tolist())


def encode_section(s) -> bytes:
    """normals (2 bytes each), charts, colours (5-6-5), positions, triangles."""
    c = s["col"].astype(np.uint32)
    c565 = (np.round(c[:, 0] * 31 / 255).astype(np.uint32) << 11) | (np.round(c[:, 1] * 63 / 255).astype(np.uint32) << 5) | np.round(c[:, 2] * 31 / 255).astype(np.uint32)
    return s["oct"].tobytes() + s["chart"].tobytes() + c565.astype("<u2").tobytes() + encode_positions(s["pos"]) + encode_indices(s["tri"])


def _lua(v):
    return "{" + ",".join(f"{float(x):.5g}" for x in v) + "}"


def _data_module(text):
    return f'--!strict\n-- Generated by builder/meshes.py. Do not edit.\nreturn "{text}"\n'


def module_sources() -> dict[str, str]:
    """Everything for ReplicatedStorage.Saltgrave.MeshData."""
    from . import mesh_detail
    out, index = {}, ["--!strict", "-- Generated by builder/meshes.py. Do not edit.", "export type Section = {",
                      "\tmaterial: string, vertices: number, triangles: number, offset: number,", "\tcenter: { number }, size: { number }, tint: { number }, long: number, scale: number,", "}",
                      "export type Entry = { modules: { string }, sections: { Section } }", "local meshes: { [string]: Entry } = {}"]
    used = set()
    for mesh_id, secs in packs().items():
        blob, rows = b"", []
        for s in secs:
            used.add(s["material"])
            rows.append(f'\t{{ material = "{s["material"]}", vertices = {len(s["pos"])}, triangles = {len(s["tri"])}, offset = {len(blob)}, center = {_lua(s["center"])}, '
                        f'size = {_lua(s["size"])}, tint = {_lua(s["tint"])}, long = {int(s["long"])}, scale = {float(s["uv_scale"]):.4g} }},')
            blob += encode_section(s)
        step = CHUNK // 4 * 3
        names = []
        for i in range(0, len(blob), step):
            names.append(f"{mesh_id}_{i // step + 1}")
            out[names[-1]] = _data_module(base64.b64encode(blob[i:i + step]).decode())
        index += [f'meshes.{mesh_id} = {{ modules = {{ {", ".join(chr(34) + n + chr(34) for n in names)} }}, sections = {{', *rows, "} }"]
    index.append("local details: { [string]: { bump: number, low: number, high: number, metal: number, size: number, module: string? } } = {}")
    for kind in sorted(used):
        d = mesh_detail.SETS[kind]
        flat = d.bump == 0
        if not flat:
            out[f"detail_{kind}"] = _data_module(base64.b64encode(mesh_detail.height(kind).tobytes()).decode())
        module = "nil" if flat else f'"detail_{kind}"'
        index.append(f"details.{kind} = {{ bump = {d.bump}, low = {d.rough_low}, high = {d.rough_high}, metal = {d.metal}, size = {mesh_detail.N}, module = {module} }}")
    index.append("return { meshes = meshes, details = details }")
    out["Index"] = "\n".join(index) + "\n"
    return out


# ------------------------------------------------------------------- tags
def _mark(host, mesh_id, scale, offset, tint=None):
    host.attrs["HeroMesh"] = mesh_id
    host.attrs["HeroScale"] = tuple(float(v) for v in scale)
    host.attrs["HeroOffset"] = tuple(float(v) for v in offset)
    if tint:
        host.attrs["HeroTint"] = tuple(float(v) for v in tint)
    if "Hero" not in host.tags:
        host.tags.append("Hero")


def _parts(model):
    return [c for c in model.children if is_a(c.cls, "BasePart")]


def _tag_weapon(model, known, worn):
    """Mesh origin is the grip; the haft of the mesh is fitted to the length of `Handle`."""
    handle = next((p for p in _parts(model) if p.name == "Handle"), None)
    if handle is None:
        return
    names = {p.name for p in _parts(model)}
    is_oar = "BladeRidge" in names
    drowned = "Barnacle" in names
    mesh_id = ("oar_drowned" if drowned else "oar") if is_oar else "axe"
    if mesh_id not in known:
        return
    length, mid, width = (5.0, -0.75, 0.18) if is_oar else (2.75, -0.655, 0.14)
    k = handle["Size"][0] / width
    kz = handle["Size"][2] / length
    _mark(handle, mesh_id, (k, k, kz), (0, 0, -mid * kz), tint=(0.80, 0.66, 0.58) if worn and not is_oar else None)
    for p in _parts(model):
        if p is not handle and p.name not in KEEP:
            p.attrs["HeroHides"] = mesh_id


def tag_rigs(rigs_folder, weapons_folder) -> int:
    """Weapons and the shield. Returns how many hosts were marked. Call before the rigs are cloned."""
    known, n = available(), 0
    for model in rigs_folder.children:
        root = model.find("HumanoidRootPart")
        shield = [p for p in model.walk() if is_a(p.cls, "BasePart") and p.name.startswith("Shield")]
        brace = next((p for p in shield if p.name == "ShieldBrace"), None)
        if root is not None and brace is not None and "shield" in known:
            k = brace["Size"][2] / 2.0
            _mark(brace, "shield", (k, k, k), (-0.1 * k, 0, 0))
            for p in shield:
                p.attrs["HeroHides"] = "shield"
        weapon = model.find("Weapon")
        if weapon is not None:
            _tag_weapon(weapon, known, True)
        n += sum("HeroMesh" in i.attrs for i in model.walk())
    for w in weapons_folder.children:
        _tag_weapon(w, known, False)
        n += sum("HeroMesh" in i.attrs for i in w.walk())
    return n


def tag_world(world) -> int:
    known, seen, n = available(), {}, 0
    for model in world.walk():
        if model.name not in WORLD or model.cls != "Model":
            continue
        bounds = model.find("Bounds")
        if bounds is None:
            continue
        ids, box = WORLD[model.name]
        turn = seen[model.name] = seen.get(model.name, -1) + 1
        if model.name == "Prow":
            mesh_id = "prow_spiral" if model.find("Spiral") else "prow_heron"
        else:
            mesh_id = ids[turn * 7 % 11 % len(ids)]
        if mesh_id not in known:
            continue
        size = bounds["Size"]
        _mark(bounds, mesh_id, tuple(a / b for a, b in zip(size, box)), (0, 0, 0))
        back = bounds["CFrame"].inverse()
        for p in model.walk():
            if is_a(p.cls, "BasePart") and p.name not in KEEP and p.props.get("Transparency", 0) < 1:
                # the foot of a stem runs down into the hull, below the box: that part stays
                if model.name == "Prow" and back.point(p["CFrame"].p)[1] < -size[1] / 2:
                    continue
                p.attrs["HeroHides"] = mesh_id
        n += 1
    return n


# ------------------------------------------------------------------- .obj for a later upload
def write_obj_archive() -> Path:
    """One zip with an .obj per mesh (a group per material, vertex colours as x y z r g b) and a shared .mtl."""
    from .mesh_core import box_uv
    path = OUT / "saltgrave_meshes_obj.zip"
    mats = set()
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for mesh_id, secs in packs().items():
            lines, base = ["mtllib saltgrave.mtl"], 1
            for i, s in enumerate(secs):
                p = s["pos"] / 4095 * s["size"] + s["center"] - s["size"] / 2
                e = s["oct"] / 255 * 2 - 1
                nz = 1 - np.abs(e).sum(1)
                t = np.maximum(-nz, 0)[:, None]
                nrm = np.column_stack([e - np.sign(e) * t, nz])
                nrm /= np.linalg.norm(nrm, axis=1, keepdims=True)
                uv = box_uv(p, s["chart"], int(s["long"]), float(s["uv_scale"]))
                col = s["col"] / 255 * s["tint"]
                mats.add(s["material"])
                lines += [f"o {mesh_id}_{i + 1}_{s['material']}", f"usemtl {s['material']}"]
                lines += ["v %.4f %.4f %.4f %.3f %.3f %.3f" % (*a, *b) for a, b in zip(p, col)]
                lines += ["vt %.4f %.4f" % (a, 1 - b) for a, b in uv]
                lines += ["vn %.3f %.3f %.3f" % tuple(a) for a in nrm]
                lines += ["f %d/%d/%d %d/%d/%d %d/%d/%d" % tuple(np.repeat(f + base, 3)) for f in s["tri"].astype(int)]
                base += len(p)
            z.writestr(f"{mesh_id}.obj", "\n".join(lines) + "\n")
        z.writestr("saltgrave.mtl", "".join(f"newmtl {m}\nKd 1 1 1\n" for m in sorted(mats)))
    return path


def main():
    refresh(sys.argv[1:] or None)
    src = module_sources()
    total = sum(map(len, src.values()))
    p = packs()
    print(f"{len(p)} meshes, {sum(len(s['tri']) for m in p.values() for s in m)} triangles, {len(src)} modules, {total / 1e6:.2f} MB of source")
    a = write_obj_archive()
    print(f"{a.name}: {a.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
