#!/usr/bin/env python3
"""Builds Saltgrave.rbxlx. Usage: python3 build.py [--out FILE]"""
import argparse
import copy
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))

from builder import assetids, lighting, meshes, rigs, scripts, terrain, world  # noqa: E402
from builder.rbxlx import Inst, Writer, is_a  # noqa: E402

try:
    from builder import halls  # chapter 2; the place still builds without it
except ModuleNotFoundError as e:
    if e.name != "builder.halls":
        raise
    halls = None


def clone(inst: Inst) -> Inst:
    """Deep copy that keeps Refs inside the copy pointing at the copy."""
    return copy.deepcopy(inst)


# Knotwork belongs on things somebody carved, not on every log.
CARVED = ("carv", "prow", "post", "totem", "bargeboard", "pillar", "door", "haft")


def apply_variants(root: Inst, path: str = "") -> int:
    n = 0
    path = f"{path}/{root.name}".lower()
    if is_a(root.cls, "BasePart") and "Material" in root.props:
        v = assetids.variant_for(root["Material"])
        if v and (root["Material"] != "Wood" or any(w in path for w in CARVED)):
            root["MaterialVariant"] = v
            n += 1
    for c in root.children:
        n += apply_variants(c, path)
    return n


def place() -> list[Inst]:
    shared = scripts.load(ROOT / "src/ReplicatedStorage")
    salt = next(c for c in shared if c.name == "Saltgrave")
    salt.children = [c for c in salt.children if c.name != "AssetIds"]
    salt.add(Inst("ModuleScript", "AssetIds", Source=assetids.module_source()))
    salt.add(Inst("ModuleScript", "TerrainData", Source=terrain.module_source()))

    worlds = Inst("Folder", "Worlds")
    if halls:
        salt.add(Inst("ModuleScript", "TerrainDataHalls", Source=halls.module_source()))
        other = halls.build()
        other.name = "Halls"  # called World while it is open
        meshes.tag_world(other)
        worlds.add(other)
    salt.add(Inst("Folder", "MeshData", [Inst("ModuleScript", n, Source=src) for n, src in sorted(meshes.module_sources().items())]))

    rig_folder, weapon_folder = rigs.build_rigs(), rigs.build_weapons()
    meshes.tag_rigs(rig_folder, weapon_folder)
    actors = Inst("Folder", "ActorRigs", [clone(r) for r in rig_folder.children if r.name not in ("Shieldman", "Guard")])

    workspace = Inst("Workspace", SignalBehavior="Deferred")
    for k, v in lighting.workspace_props().items():
        workspace[k] = v
    shore = workspace.add(world.build())
    meshes.tag_world(shore)

    services = [
        workspace,
        Inst("Players", CharacterAutoLoads=False),
        *lighting.services(),
        Inst("MaterialService", children=assetids.material_variants(), **{k: v for k, v in assetids.service_overrides().items() if k != "WoodName"}),
        Inst("ReplicatedStorage", children=[*shared, actors]),
        Inst("ServerScriptService", children=scripts.load(ROOT / "src/ServerScriptService")),
        Inst("ServerStorage", children=[rig_folder, weapon_folder, worlds]),
        Inst("StarterGui", ResetPlayerGuiOnSpawn=False, ShowDevelopmentGui=True),
        Inst("StarterPlayer", CreateDefaultPlayerModule=False, EnableMouseLockOption=False, CharacterWalkSpeed=11,
             LoadCharacterAppearance=False, UserEmotesEnabled=False, CharacterBreakJointsOnDeath=False,
             children=[Inst("StarterPlayerScripts", children=scripts.load(ROOT / "src/StarterPlayerScripts")),
                       Inst("StarterCharacterScripts")]),
        Inst("SoundService"),
    ]
    for s in services:
        apply_variants(s)
    return services


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "Saltgrave.rbxlx"))
    out = Path(ap.parse_args().out)
    services = place()
    out.write_text(Writer().document(services), encoding="utf-8")
    total = sum(1 for s in services for _ in s.walk())
    parts = sum(1 for i in services[0].walk() if is_a(i.cls, "BasePart"))
    print(f"{out.name}: {out.stat().st_size / 1e6:.1f} MB, {total} instances, {parts} world parts")


if __name__ == "__main__":
    main()
