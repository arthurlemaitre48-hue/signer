#!/usr/bin/env python3
"""Strict type check of every .luau file in src/. Downloads tools on first run."""
import json, os, subprocess, sys, urllib.request, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
from builder.scripts import SRC, sourcemap  # noqa: E402

CACHE = ROOT / ".cache"
LSP = "1.71.0"


def fetch():
    CACHE.mkdir(exist_ok=True)
    exe, types = CACHE / "luau-lsp", CACHE / "globalTypes.d.luau"
    if not exe.exists():
        z = CACHE / "lsp.zip"
        urllib.request.urlretrieve(f"https://github.com/JohnnyMorganz/luau-lsp/releases/download/{LSP}/luau-lsp-linux-x86_64.zip", z)
        zipfile.ZipFile(z).extract("luau-lsp", CACHE)
        exe.chmod(0o755)
        z.unlink()
    if not types.exists():
        urllib.request.urlretrieve(f"https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/{LSP}/scripts/globalTypes.d.luau", types)
    return exe, types


def main():
    exe, types = fetch()
    sm = CACHE / f"sourcemap-{os.getpid()}.json"
    sm.write_text(json.dumps(sourcemap()))
    files = sorted(SRC.rglob("*.luau"))
    lax = [f for f in files if not f.read_text().startswith("--!strict")]
    for f in lax:
        print(f"{f.relative_to(ROOT)}: must start with --!strict")
    # Optional args: only show problems in paths containing one of these words.
    want = sys.argv[1:]
    r = subprocess.run([str(exe), "analyze", f"--sourcemap={sm}", f"--definitions=@roblox={types}", "--no-strict-dm-types", str(SRC)],
                       cwd=ROOT, capture_output=True, text=True)
    sm.unlink()
    lines = [l for l in (r.stdout + r.stderr).splitlines() if l.strip() and not l.startswith("[")]
    if want:
        lines = [l for l in lines if any(w in l for w in want)]
    print("\n".join(lines))
    print(f"{len(files)} files, {len(lines)} lines of findings, analyzer exit {r.returncode}")
    return 1 if lines or lax or (r.returncode and not want) else 0


if __name__ == "__main__":
    sys.exit(main())
