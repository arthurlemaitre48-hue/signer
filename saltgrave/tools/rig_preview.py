#!/usr/bin/env python3
"""Contact sheets of the rigs and of every clip, posed by the real Luau pose code.

    python3 tools/rig_preview.py out.png --turn Ylva Draugr           # rest pose from four sides
    python3 tools/rig_preview.py out.png --clips Ylva:Light1 Hallvard:BossSlam [--at 0,.6,1,1.5,2,2.5,3] [--view side]
    python3 tools/rig_preview.py out.jpg --faces [Orm Aud ...]        # face close-ups, straight on and from the side
    options: --weapon Oar  --cell 260x320  --zoom 1.0  --cols N  --yaws 0,35,90,180
A guard of another hall is Guard_Hollowness or Guard_Ternholt. A chain is swung from the start of the clip, as in play.
Poses come from Lune (tools/clip_dump.luau), drawing from three.js in headless Chromium.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
from builder.rbxlx import CF, cf  # noqa: E402
from builder.blocky_halls import guard  # noqa: E402
from builder.rigs import build_rigs, build_weapons, parts_of  # noqa: E402

LUNE = os.environ.get("LUNE") or shutil.which("lune") or "lune"

NODE = """
const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const a=JSON.parse(fs.readFileSync(0,'utf8'));
const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--allow-file-access-from-files']});
const p=await b.newPage({viewport:{width:a.size[0],height:a.size[1]}});
p.on('console',m=>{if(m.type()==='error')console.error(m.text())});p.on('pageerror',e=>{console.error(e.message);process.exitCode=1});
await p.goto('file://'+a.page);await p.waitForFunction('window.ready===true',null,{timeout:120000});
await p.screenshot({path:a.out,timeout:120000,...(a.out.endsWith('jpg')?{quality:72}:{})});
await b.close();})().catch(e=>{console.error(e);process.exit(1)});
"""

HTML = r"""<!doctype html><meta charset=utf-8><style>body{margin:0;background:#59616a}canvas{display:block}
div{position:absolute;font:12px sans-serif;color:#fff;text-shadow:0 0 3px #000}</style>
<script type="importmap">{"imports":{"three":"THREE_URL"}}</script><script id=d type="application/json">DATA</script>
<script type=module>
import * as T from 'three';
const D=JSON.parse(document.getElementById('d').textContent),[cw,ch]=D.cell,cols=D.cols,W=D.size[0],H=D.size[1];
const R=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});R.setSize(W,H);document.body.append(R.domElement);
R.shadowMap.enabled=true;R.shadowMap.type=T.PCFSoftShadowMap;R.toneMapping=T.ACESFilmicToneMapping;R.setScissorTest(true);
const h=.5,G={Block:new T.BoxGeometry(1,1,1),Ball:new T.SphereGeometry(.5,20,14),Cylinder:new T.CylinderGeometry(.5,.5,1,18).rotateZ(Math.PI/2)};
{const v=[[-h,-h,-h],[h,-h,-h],[-h,-h,h],[h,-h,h],[-h,h,h],[h,h,h]],t=[[0,1,3],[0,3,2],[2,3,5],[2,5,4],[0,5,1],[0,4,5],[0,2,4],[1,5,3]],p=[];
for(const f of t)for(const i of f)p.push(...v[i]);const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(p,3));g.computeVertexNormals();G.Wedge=g}
const M=a=>new T.Matrix4().set(a[3],a[4],a[5],a[0],a[6],a[7],a[8],a[1],a[9],a[10],a[11],a[2],0,0,0,1);
const mats={};function mat(c,m){const k=c+m;return mats[k]??=m==='Neon'?new T.MeshBasicMaterial({color:new T.Color(`rgb(${c})`)}):new T.MeshStandardMaterial({color:new T.Color(`rgb(${c})`),
 roughness:/Metal/.test(m)?.45:m==='SmoothPlastic'?.6:m==='Ice'?.15:.92,metalness:/Metal|Diamond/.test(m)?.55:0,side:T.DoubleSide})}
D.cells.forEach((c,n)=>{
 const S=new T.Scene();S.background=new T.Color(0x767e86);S.add(new T.HemisphereLight(0xc4d2e6,0x5b5650,1.5));
 const s=new T.DirectionalLight(0xffe6c8,3);{const q=(c.yaw+38)*Math.PI/180;s.position.set(-Math.sin(q)*11,12,-Math.cos(q)*11)};s.castShadow=true;s.shadow.mapSize.set(1024,1024);
 Object.assign(s.shadow.camera,{left:-12,right:12,top:12,bottom:-12});s.shadow.bias=-.002;S.add(s);
 const g=new T.Mesh(new T.PlaneGeometry(60,60).rotateX(-Math.PI/2),new T.MeshStandardMaterial({color:0x8b8f90,roughness:1}));g.receiveShadow=true;S.add(g);
 const gr=new T.GridHelper(60,60,0x5a5f62,0x747a7d);gr.position.y=.005;S.add(gr);
 const r=D.rigs[c.rig],w={HumanoidRootPart:M([0,r.root,0,1,0,0,0,1,0,0,0,1])};
 for(const j of r.joints){const m=w[j.p].clone().multiply(M(j.c0));if(c.pose&&c.pose[j.n])m.multiply(M(c.pose[j.n]));w[j.c]=m.multiply(M(j.c1).invert())}
 for(const p of r.parts){const m=w[p.b].clone().multiply(M(p.l)).scale(new T.Vector3(...p.z));const o=new T.Mesh(G[p.s],mat(p.c,p.m));o.matrixAutoUpdate=false;o.matrix.copy(m);o.castShadow=o.receiveShadow=true;S.add(o)}
 const k=r.root/3,z=9.5*k/(c.zoom??D.zoom),a=c.yaw*Math.PI/180,C=new T.PerspectiveCamera(40,cw/ch,.1,200),ty=(c.ty??2.7)*k;
 C.position.set(-Math.sin(a)*z,ty+(c.up??1.2)*k,-Math.cos(a)*z);C.lookAt(0,ty,0);
 const x=(n%cols)*cw,y=Math.floor(n/cols)*ch;R.setViewport(x,H-y-ch,cw-1,ch-1);R.setScissor(x,H-y-ch,cw-1,ch-1);R.render(S,C);
 const l=document.createElement('div');l.style.left=x+5+'px';l.style.top=y+3+'px';l.textContent=c.label;document.body.append(l)});
window.ready=true;
</script>"""


WEAPONS = dict(Hallvard="Oar", Guard="Spear", Canvas="Chain", Aud="Mallet", Asgrim="None", Thyra="None", Orm="None")  # Clips.weaponOf


def all_rigs(halls=False):
    out = build_rigs().children
    if halls:
        for hall in ("Hollowness", "Ternholt"):
            g = guard(hall)
            g.name = f"Guard_{hall}"
            out.append(g)
    return out


def move_times():
    """Move id -> windup, active, recover, from Moves.luau."""
    text = (ROOT / "src/ReplicatedStorage/Saltgrave/Moves.luau").read_text()
    return {m[1]: [float(m[i]) for i in (2, 3, 4)] for m in re.finditer(r'= move\("(\w+)", ([\d.]+), ([\d.]+), ([\d.]+)', text)}


def rig_data(weapon=None, halls=False):
    """Rigs as plain numbers. Every joint C0/C1 and every part relative to the limb it follows."""
    out = {}
    weapons = {m.name: m for m in build_weapons().children}
    for m in all_rigs(halls):
        ps = parts_of(m)
        joints, handle = [], m.find("Weapon") and m.find("Weapon")["PrimaryPart"]
        if m.name == "Ylva":
            w = weapons[weapon or "Axe"]
            handle = w["PrimaryPart"]
            ps = ps + parts_of(w)
        by_id = {id(p): p for p in ps}
        called = lambda p: "Handle" if p is handle else p.name  # noqa: B023,E731
        for p in ps:
            for j in p.children:
                if j.cls == "Motor6D":
                    joints.append(dict(n=j.name, p=called(j["Part0"]), c=called(j["Part1"]), c0=j["C0"].p + j["C0"].r, c1=j["C1"].p + j["C1"].r))
        if m.name == "Ylva":
            c0, c1 = m.find("RightHand").find("Grip")["CFrame"], handle.find("Grip")["CFrame"]
            joints.append(dict(n="WeaponGrip", p="RightHand", c="Handle", c0=c0.p + c0.r, c1=c1.p + c1.r))
        done, order = {"HumanoidRootPart"}, []
        while joints:
            nxt = [j for j in joints if j["p"] in done]
            assert nxt, joints
            order += nxt
            done |= {j["c"] for j in nxt}
            joints = [j for j in joints if j["c"] not in done]
        parts = []
        for p in ps:
            if p.props.get("Transparency") == 1:
                continue
            weld = p.find("Weld")
            bone, l = (weld["Part0"], weld["C0"]) if weld else (p, CF())
            assert id(bone) in by_id
            mesh = p.find("Mesh")
            size = tuple(a * b for a, b in zip(p["Size"], mesh["Scale"])) if mesh else p["Size"]
            shape = "Ball" if mesh else {"WedgePart": "Wedge"}.get(p.cls, p.props.get("Shape", "Block"))
            parts.append(dict(b=called(bone), l=l.p + l.r, z=size, s=shape, c="%d,%d,%d" % p["Color"], m=p["Material"]))
            gui = p.find("Face")
            for i, f in enumerate(gui.children if gui else ()):  # the drawn face, as thin plates in front of the head
                (_, x, _, y), (_, w, _, h) = f["Position"], f["Size"]
                a, (sx, sy, sz) = gui["CanvasSize"][0], p["Size"]
                c = l * cf((0.5 - x / a) * sx, (0.5 - y / a) * sy, -sz / 2 - 0.004 * (i + 1), 0, 0, f["Rotation"])
                corner = f.find("Corner")
                parts.append(dict(b=called(bone), l=c.p + c.r, z=(w / a * sx, h / a * sy, 0.004), s="Ball" if corner and corner["TopLeftRadius"][0] >= 0.35 else "Block",
                                  c="%d,%d,%d" % f["BackgroundColor3"], m="Fabric"))
        hum = m.find("Humanoid")
        at = lambda part, name: part.find(name)["CFrame"].p if part is not None and part.find(name) else None  # noqa: E731
        basket = next((p for p in ps if p.name == "Basket"), None)
        out[m.name] = dict(root=hum["HipHeight"] + m["PrimaryPart"]["Size"][1] / 2, joints=order, parts=parts,
                           weapon=(weapon or "Axe") if m.name == "Ylva" else WEAPONS.get(m.name.split("_")[0], "Axe"),
                           off=at(handle, "OffGrip"), tip=at(handle, "TrailA") or at(handle, "ChainRoot"), end=at(basket, "TrailA"),
                           gripR=m.find("RightHand").find("Grip")["CFrame"].p, foot=dict(size=m.find("RightFoot")["Size"]))
    return out


def poses(rigs, wanted):
    """wanted: [{rig, clip, t}] -> [{joint: 12 numbers}] through the real Luau code."""
    slim = {k: {a: b for a, b in v.items() if a != "parts"} for k, v in rigs.items()}
    with tempfile.TemporaryDirectory() as d:
        a, b = Path(d) / "in.json", Path(d) / "out.json"
        a.write_text(json.dumps(dict(rigs=slim, wanted=wanted)))
        subprocess.run([LUNE, "run", str(ROOT / "tools/clip_dump.luau"), str(a), str(b)], check=True, cwd=ROOT)
        return json.loads(b.read_text())


def sheet(out, cells, rigs, cell=(260, 320), cols=6, zoom=1.0):
    from tools.preview import THREE, ensure_three
    ensure_three()
    out = Path(out).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    rows = -(-len(cells) // cols)
    data = dict(cells=cells, rigs=rigs, cell=cell, cols=cols, zoom=zoom, size=(cell[0] * cols, cell[1] * rows))
    with tempfile.TemporaryDirectory() as d:
        page = Path(d) / "p.html"
        page.write_text(HTML.replace("THREE_URL", (THREE / "three.module.js").as_uri()).replace("DATA", json.dumps(data)))
        env = dict(os.environ, NODE_PATH=subprocess.run(["npm", "root", "-g"], capture_output=True, text=True).stdout.strip())
        subprocess.run(["node", "-e", NODE], input=json.dumps(dict(page=str(page), out=str(out), size=data["size"])), text=True, check=True, env=env)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--turn", nargs="*")
    ap.add_argument("--faces", nargs="*")
    ap.add_argument("--yaws", default="0,35,90,180")
    ap.add_argument("--dump", action="store_true", help="write the rig numbers as JSON, for tests/test_clips.luau")
    ap.add_argument("--clips", nargs="*")
    ap.add_argument("--at", default="0,.5,1,1.5,2,2.5,3")
    ap.add_argument("--view", default="side", help="comma list of front side back three left or a number (yaw)")
    ap.add_argument("--weapon")
    ap.add_argument("--cell", default="260x320")
    ap.add_argument("--zoom", type=float, default=1)
    ap.add_argument("--cols", type=int)
    ap.add_argument("--ty", type=float, default=2.7)
    a = ap.parse_args()
    rigs = rig_data(a.weapon, not a.dump)
    if a.dump:
        rigs["YlvaOar"] = rig_data("Oar")["Ylva"]
        for r in rigs.values():
            del r["parts"]
        Path(a.out).parent.mkdir(exist_ok=True)
        Path(a.out).write_text(json.dumps(rigs))
        return
    cell = tuple(int(v) for v in a.cell.split("x"))
    # yaw 0 looks at the face; side = seen from the figure's right (+X), it faces left... from -X it faces right
    yaws = {"front": 0, "three": 35, "side": 90, "back": 180, "left": -90, "right": 90}
    views = [yaws.get(v) if v in yaws else float(v) for v in a.view.split(",")]
    cells = []
    if a.turn is not None:
        names, turns = a.turn or list(rigs), [float(y) for y in a.yaws.split(",")]
        idle = [n for n in names if rigs[n]["weapon"] == "Chain"]  # only hangs right when it is swung
        got = dict(zip(idle, poses(rigs, [dict(rig=n, clip="Stand", t=0.0) for n in idle]))) if idle else {}
        for n in names:
            cells += [dict(rig=n, yaw=y, label=f"{n.replace('_', ' of ')} {y:g}", ty=a.ty, **(dict(pose=got[n]) if n in got else {})) for y in turns]
        cols = a.cols or len(turns)
    elif a.faces is not None:
        for n in a.faces or [n for n in rigs if "_" not in n]:
            cells += [dict(rig=n, yaw=y, label=n if y == 0 else "", ty=5.25, up=0.15, zoom=3.3) for y in (0, 38)]
        cols = a.cols or 4
    else:
        ts = [float(t) for t in a.at.split(",")]
        want = [dict(rig=c.split(":")[0], clip=c.split(":")[1], t=t) for c in a.clips for t in ts]
        times = move_times()
        for w in want:
            if w["clip"] in times:
                w["times"] = times[w["clip"]]
        got = poses(rigs, want)
        for i, w in enumerate(want):
            cells += [dict(rig=w["rig"], yaw=y, label=f"{w['rig']} {w['clip']} {w['t']:g}", pose=got[i], ty=a.ty) for y in views]
        cols = a.cols or len(ts) * len(views)
    sheet(a.out, cells, rigs, cell, cols, a.zoom)


if __name__ == "__main__":
    main()
