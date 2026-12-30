#!/usr/bin/env python3
"""Builds Saltgrave.rbxlx. Usage: python3 build.py [--out FILE]"""
import argparse
import copy
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))

from builder import assetids, lighting, rigs, scripts, terrain, world  # noqa: E402
from builder.rbxlx import Inst, Writer, is_a  # noqa: E402


def clone(inst: Inst) -> Inst:
    """Deep copy that keeps Refs inside the copy pointing at the copy."""
    return copy.deepcopy(inst)


def apply_variants(root: Inst) -> int:
    n = 0
    for i in root.walk():
        if is_a(i.cls, "BasePart") and "Material" in i.props:
            v = assetids.variant_for(i.props["Material"])
            if v:
                i["MaterialVariant"] = v
                n += 1
    return n


def place() -> list[Inst]:
    shared = scripts.load(ROOT / "src/ReplicatedStorage")
    salt = next(c for c in shared if c.name == "Saltgrave")
    salt.children = [c for c in salt.children if c.name != "AssetIds"]
    salt.add(Inst("ModuleScript", "AssetIds", Source=assetids.module_source()))
    salt.add(Inst("ModuleScript", "TerrainData", Source=terrain.module_source()))

    rig_folder, weapon_folder = rigs.build_rigs(), rigs.build_weapons()
    actors = Inst("Folder", "ActorRigs", [clone(r) for r in rig_folder.children if r.name != "Shieldman"])

    workspace = Inst("Workspace", SignalBehavior="Deferred")
    for k, v in lighting.workspace_props().items():
        workspace[k] = v
    workspace.add(world.build())

    services = [
        workspace,
        Inst("Players", CharacterAutoLoads=False),
        *lighting.services(),
        Inst("MaterialService", children=assetids.material_variants()),
        Inst("ReplicatedStorage", children=[*shared, actors]),
        Inst("ServerScriptService", children=scripts.load(ROOT / "src/ServerScriptService")),
        Inst("ServerStorage", children=[rig_folder, weapon_folder]),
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
