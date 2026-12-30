#!/usr/bin/env python3
"""Render the build without Studio (three.js in headless Chromium).

    python3 tools/preview.py Spawn MenuCamera           # marker shots
    python3 tools/preview.py top --eye 0,300,-60 --target 0,0,0 --fov 60
    python3 tools/preview.py --all --out /tmp/shots
    python3 tools/preview.py --world halls --all        # chapter two

From Python:
    from tools.preview import render
    render([model, ...], [dict(name="front", eye=(0,3,-12), target=(0,3,0), fov=40)], out, terrain=False)
    # a shot may use marker="Spawn" instead of eye/target when a World is among the insts
Shapes, colour, sun direction and fog are close to Roblox. Materials, clouds, particles and exposure are not.
"""
from __future__ import annotations

import argparse
import http.server
import json
import subprocess
import sys
import threading
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
from builder import halls_land, lighting, terrain  # noqa: E402
from builder.rbxlx import CF, is_a  # noqa: E402

THREE = ROOT / ".cache/three/node_modules/three/build"
NODE = """
const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const a=JSON.parse(fs.readFileSync(0,'utf8'));
const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--no-proxy-server']});
const p=await b.newPage({viewport:{width:a.size[0],height:a.size[1]}});
p.on('console',m=>{if(m.type()==='error')console.error(m.text())});p.on('pageerror',e=>{console.error(e.message);process.exitCode=1});
await p.goto(a.url);await p.waitForFunction('window.ready===true',null,{timeout:120000});
for(const s of a.shots){await p.evaluate(s=>window.shoot(s),s);await p.screenshot({path:s.path,timeout:120000});}
await b.close();})().catch(e=>{console.error(e);process.exit(1)});
"""


def ensure_three():
    if not (THREE / "three.module.js").exists():
        d = ROOT / ".cache/three"
        d.mkdir(parents=True, exist_ok=True)
        subprocess.run(["npm", "install", "--prefix", str(d), "three@0.170.0"], check=True, capture_output=True)


def collect(insts):
    """Inst trees -> plain drawable lists. Joints need no solving: parts store world CFrames."""
    parts, lights, glows, beams, att, markers = [], [], [], [], {}, {}

    def visit(i, host):
        g = i.props.get
        if is_a(i.cls, "BasePart"):
            host = i
            c = g("CFrame", CF())
            markers.setdefault(i.name, c)
            a = 1 - g("Transparency", 0)
            if a > 0.01:
                shape = {"WedgePart": "Wedge", "CornerWedgePart": "CornerWedge"}.get(i.cls, g("Shape", "Block"))
                parts.append(dict(s=shape, m=g("Material", "Plastic"), a=round(a, 2), p=c.p, r=c.r, z=g("Size", (4, 1, 2)),
                                  c=g("Color", (163, 162, 165)), sh=int(g("CastShadow", True))))
        elif i.cls == "Attachment" and host:
            att[id(i)] = (host.props.get("CFrame", CF()) * g("CFrame", CF())).p
        elif is_a(i.cls, "Light") and g("Enabled", True) and host:
            lights.append(dict(p=host["CFrame"].p, c=g("Color", (255, 255, 255)), b=g("Brightness", 1), r=g("Range", 8)))
        elif i.cls == "Fire" and host:
            s, (x, y, z) = g("Size", 5), host["CFrame"].p
            glows.append(dict(p=(x, y + s * 0.35, z), c=(255, 120, 30), o=0.8, w=s * 0.7, h=s * 1.2, add=1))
            glows.append(dict(p=(x, y + s * 0.2, z), c=(255, 200, 110), o=0.9, w=s * 0.35, h=s * 0.6, add=1))
        elif i.cls == "ParticleEmitter" and host and i.name == "Mist":
            c, (sx, _, sz) = host["CFrame"], host["Size"]
            for k in range(5):
                q = c.point(((k / 4 - 0.5) * sx * 0.8, 1, ((k * 7 % 5) / 4 - 0.5) * sz * 0.8))
                glows.append(dict(p=q, c=(200, 208, 218), o=0.12, w=26, h=9, add=0))
        elif i.cls == "ParticleEmitter" and host and i.name == "Smoke" and g("Lifetime", (0, 0))[1] > 8:  # house smoke, leaning with the wind
            x, y, z = host["CFrame"].p
            for k in range(9):
                glows.append(dict(p=(x + k * k * 0.22, y + k * 3.4, z + k * k * 0.1), c=(150, 154, 162), o=0.5 * (1 - k / 9.5), w=g("Size")[-1][1] * (0.3 + k * 0.1), h=g("Size")[-1][1] * (0.42 + k * 0.1), add=0))
        elif i.cls == "Beam":
            beams.append(i)
        for k in i.children:
            visit(k, host)

    for i in insts:
        visit(i, None)
    out = []
    for b in beams:
        g = b.props.get
        a0, a1 = g("Attachment0"), g("Attachment1")
        if id(a0) in att and id(a1) in att:
            t = g("Transparency", 0)
            col = g("Color", (255, 255, 255))
            out.append(dict(a=att[id(a0)], b=att[id(a1)], w0=g("Width0", 1), w1=g("Width1", 1), c=col[0][1] if isinstance(col[0], (tuple, list)) else col,
                            t=[(0, t), (1, t)] if isinstance(t, (int, float)) else [k[:2] for k in t]))
    return dict(parts=parts, lights=lights, glows=glows, beams=out), markers


def render(insts, shots, out_dir, terrain_on=None, size=(1280, 720), **kw) -> list[Path]:
    """Write one PNG per shot, named after shot['name']. terrain defaults to on when a World is given.

    land="halls" draws chapter two's terrain. A shot with indoor=True loses most of the sky light, as under a real roof."""
    ensure_three()
    out_dir = Path(out_dir).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    on = kw.get("terrain", terrain_on)
    if on is None:
        on = any(i.name == "World" for i in insts)
    scene, markers = collect(insts)
    scene.update(size=size, sun=lighting.SUN if on else (0.5, 0.6, -0.65), studio=not on)
    if on:
        halls = kw.get("land") == "halls"
        h, m = (halls_land if halls else terrain).maps()
        scene["terrain"] = dict(n=terrain.N, cell=terrain.CELL, x0=-terrain.HALF + terrain.CELL / 2, h=[round(float(v), 3) for v in h.ravel()],
                                m=[int(v) for v in m.ravel()], colors=[c for _, c in (halls_land if halls else terrain).MATERIALS])
    jobs = []
    for s in shots:
        s = dict(s)
        if "marker" in s:
            c = markers[s["marker"]]
            s.update(eye=c.p, target=c.point((0, 0, -10)), up=c.vec((0, 1, 0)))
            s.setdefault("name", s["marker"])
        s["path"] = str(out_dir / f"{s['name']}.png")
        jobs.append(s)
    data = json.dumps(scene).encode()

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            files = {"/": (ROOT / "tools/preview.html", "text/html"), "/three.module.js": (THREE / "three.module.js", "text/javascript")}
            if self.path == "/scene.json":
                body, kind = data, "application/json"
            elif self.path in files:
                body, kind = files[self.path][0].read_bytes(), files[self.path][1]
            else:
                return self.send_error(404)
            if self.path == "/":  # sky light is weaker indoors
                body = body.replace(b"S.add(new T.HemisphereLight(0xb6c8e2, 0x6b6660, 1.5));", b"const hemi=new T.HemisphereLight(0xb6c8e2, 0x6b6660, 1.5); S.add(hemi);")
                body = body.replace(b"R.render(S,cam); return true;", b"hemi.intensity=s.indoor?.4:1.5; R.toneMappingExposure=s.indoor?1.25:1; R.render(S,cam); return true;")
            self.send_response(200)
            self.send_header("Content-Type", kind)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *_):
            pass

    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    try:
        r = subprocess.run(["node", "-e", NODE], input=json.dumps(dict(url=f"http://127.0.0.1:{srv.server_port}/", shots=jobs, size=size)),
                           text=True, capture_output=True, timeout=900)
    finally:
        srv.shutdown()
    if r.returncode or r.stderr.strip():
        print(r.stderr, file=sys.stderr)
    if r.returncode:
        raise RuntimeError("preview failed")
    return [Path(j["path"]) for j in jobs]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*", help="marker names, or a file name when --eye is given")
    ap.add_argument("--eye")
    ap.add_argument("--target")
    ap.add_argument("--fov", type=float, default=60)
    ap.add_argument("--span", type=float)
    ap.add_argument("--all", action="store_true", help="every camera marker")
    ap.add_argument("--world", choices=("shore", "halls"), default="shore")
    ap.add_argument("--indoor", action="store_true")
    ap.add_argument("--out", default=str(ROOT / ".cache/preview"))
    ap.add_argument("--size", default="1280x720")
    a = ap.parse_args()
    from builder import halls, world
    world = halls if a.world == "halls" else world
    w = world.build()
    vec = lambda t: tuple(float(v) for v in t.split(","))
    if a.eye:
        shots = [dict(name=(a.names or ["shot"])[0], eye=vec(a.eye), target=vec(a.target), fov=a.fov)]
    else:
        names = a.names or (world.CAMERAS if a.all else [world.CAMERAS[0]])
        shots = [dict(marker=n, fov=a.fov) for n in names]
    if a.span:
        shots = [dict(s, span=a.span) for s in shots]
    hall_cams = ("TalkCam_Asgrim", "TalkCam_Thyra", "TalkCam_Orm")
    shots = [dict(s, indoor=a.indoor or s.get("marker") in hall_cams) for s in shots]
    for p in render([w], shots, a.out, land=a.world, size=tuple(int(v) for v in a.size.split("x"))):
        print(p)


if __name__ == "__main__":
    main()
