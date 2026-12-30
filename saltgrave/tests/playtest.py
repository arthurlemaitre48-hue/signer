#!/usr/bin/env python3
"""Builds the place and lets a bot play it in the fake engine. Needs lune on PATH or $LUNE."""
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
from builder import terrain  # noqa: E402

(ROOT / ".cache").mkdir(exist_ok=True)
xs = range(-256, 257, 4)
(ROOT / ".cache/ground.json").write_text(json.dumps([[round(float(terrain.height_at(x, z)), 3) for z in xs] for x in xs]))
if "--no-build" not in sys.argv:
    subprocess.run([sys.executable, str(ROOT / "build.py")], check=True)
sys.exit(subprocess.run([os.environ.get("LUNE", "lune"), "run", "tests/engine/bot.luau"], cwd=ROOT).returncode)
