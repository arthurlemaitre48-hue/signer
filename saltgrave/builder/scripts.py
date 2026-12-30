"""Turns src/ into Script instances and into a sourcemap for luau-lsp."""
from pathlib import Path

from .rbxlx import Inst

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"


def classify(path: Path):
    n = path.name
    if n.endswith(".server.luau"):
        return "Script", n[: -len(".server.luau")]
    if n.endswith(".client.luau"):
        return "LocalScript", n[: -len(".client.luau")]
    return "ModuleScript", n[: -len(".luau")]


def load(folder: Path) -> list[Inst]:
    out = []
    for p in sorted(folder.iterdir()):
        if p.is_dir():
            out.append(Inst("Folder", p.name, load(p)))
        elif p.suffix == ".luau":
            cls, name = classify(p)
            out.append(Inst(cls, name, Source=p.read_text()))
    return out


def sourcemap() -> dict:
    def node(p: Path):
        if p.is_dir():
            return {"name": p.name, "className": "Folder", "children": [node(c) for c in sorted(p.iterdir()) if c.is_dir() or c.suffix == ".luau"]}
        cls, name = classify(p)
        return {"name": name, "className": cls, "filePaths": [str(p.relative_to(ROOT))]}

    kids = {s: [node(c) for c in sorted((SRC / s).iterdir())] for s in ("ReplicatedStorage", "ServerScriptService", "StarterPlayerScripts") if (SRC / s).exists()}
    return {"name": "Saltgrave", "className": "DataModel", "children": [
        {"name": "ReplicatedStorage", "className": "ReplicatedStorage", "children": kids["ReplicatedStorage"]},
        {"name": "ServerScriptService", "className": "ServerScriptService", "children": kids["ServerScriptService"]},
        {"name": "StarterPlayer", "className": "StarterPlayer", "children": [
            {"name": "StarterPlayerScripts", "className": "StarterPlayerScripts", "children": kids["StarterPlayerScripts"]}]},
    ]}
