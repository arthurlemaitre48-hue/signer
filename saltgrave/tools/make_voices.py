#!/usr/bin/env python3
"""Records every fixed scene line with Kokoro (open text-to-speech model) into assets/audio/voice/.

    pip install kokoro-onnx soundfile
    python3 tools/make_voices.py MODEL.onnx VOICES.bin

The voices are the model's own stock voices, blended and treated. They imitate no actor. Lines with a name filled in at
run time ({name}, {fallen}) cannot be recorded ahead; the game speaks those with Roblox text-to-speech.
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/audio/voice"
# speaker: (stock voices and their weights, speed, ffmpeg treatment)
CAST = {
    "ylva": ({"bf_emma": 0.65, "bf_isabella": 0.35}, 0.86, "asetrate=24000*0.955,aresample=44100,aecho=0.9:0.5:38:0.07"),
    "later": ({"bm_lewis": 0.5, "bm_fable": 0.5}, 0.88, "asetrate=24000*0.98,aresample=44100,aecho=0.9:0.5:38:0.07"),
    "hallvard": ({"bm_george": 0.6, "bm_lewis": 0.4}, 0.84, "asetrate=24000*0.85,aresample=44100,bass=g=4:f=120,aecho=0.8:0.6:55|110:0.16|0.08"),
}
LEVEL = ",loudnorm=I=-18:TP=-1.5:LRA=9,aresample=44100"


def main():
    import soundfile
    from kokoro_onnx import Kokoro
    model = Kokoro(sys.argv[1], sys.argv[2])
    scenes = json.loads(subprocess.run(["lune", "run", "tools/scene_lines.luau"], cwd=ROOT, capture_output=True, text=True, check=True).stdout)
    OUT.mkdir(parents=True, exist_ok=True)
    styles = {who: sum(model.get_voice_style(v) * w for v, w in mix.items()) for who, (mix, _, _) in CAST.items()}
    done, live = [], 0
    for sid, scene in sorted(scenes.items()):
        for i, shot in enumerate(scene["shots"], 1):
            for j, line in enumerate(shot["lines"], 1):
                if "{" in line["text"]:
                    live += 1
                    continue
                who = "hallvard" if line.get("speaker") == "Hallvard" else "later" if sid.endswith("Later") else "ylva"
                _, speed, fx = CAST[who]
                audio, rate = model.create(line["text"], voice=styles[who], speed=speed, lang="en-gb")
                target = OUT / f"{sid}_{i}_{j}.ogg"
                with tempfile.NamedTemporaryFile(suffix=".wav") as f:
                    soundfile.write(f.name, audio, rate)
                    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f.name, "-af", fx + LEVEL, "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", str(target)], check=True)
                got = soundfile.info(str(target))
                done.append((target.stem, got.duration, line["seconds"]))
    for name, real, shown in done:
        print(f"{name:22} {real:5.1f}s spoken, {shown:4.1f}s on screen{'   LONGER THAN SUBTITLE' if real > shown else ''}")
    print(f"{len(done)} lines recorded, {live} spoken live")


if __name__ == "__main__":
    main()
