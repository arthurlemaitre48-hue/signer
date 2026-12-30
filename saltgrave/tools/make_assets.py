"""Regenerate every texture and sound. Same code in, same files out.

    python3 tools/make_assets.py               everything (about 3 minutes)
    python3 tools/make_assets.py basalt parry  only these
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
from builder import audio, textures  # noqa: E402


def main(argv):
    known = set(textures.SETS) | set(audio.SFX) | set(audio.MUSIC)
    if bad := set(argv) - known:
        sys.exit(f"Unknown: {', '.join(sorted(bad))}\nKnown: {', '.join(sorted(known))}")
    tex = [n for n in textures.SETS if not argv or n in argv]
    snd = [n for n in (*audio.SFX, *audio.MUSIC) if not argv or n in argv]
    done = []
    for n in tex:
        done += textures.write_all(ROOT / "assets/textures", [n])
        print(n)
    for n in snd:
        done += audio.write_all(ROOT / "assets/audio", [n])
        print(n)
    print(f"{len(done)} files, {sum(p.stat().st_size for p in done) / 1e6:.1f} MB")


if __name__ == "__main__":
    main(sys.argv[1:])
