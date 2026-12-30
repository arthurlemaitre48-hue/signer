#!/usr/bin/env python3
"""Render hero meshes with a lit PBR material (three.js, headless Chromium).

    python3 tools/mesh_preview.py head_ylva axe --out /tmp/x        one PNG per id
    python3 tools/mesh_preview.py head_ylva --yaw 0,35,90 --close   several angles
"""
from __future__ import annotations

import argparse
import base64
import http.server
import json
import subprocess
import sys
import threading
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
THREE = ROOT / ".cache/three/node_modules/three/build"
PAGE = r"""<!doctype html><style>body{margin:0;background:#222}</style>
<script type="importmap">{"imports":{"three":"/three.module.js"}}</script><script type="module">
import * as T from 'three';
const D=await (await fetch('/d.json')).json();
const b64=(s,C)=>{const b=Uint8Array.from(atob(s),c=>c.charCodeAt(0));return new C(b.buffer)};
const R=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});document.body.append(R.domElement);
R.shadowMap.enabled=true;R.shadowMap.type=T.PCFSoftShadowMap;R.toneMapping=T.ACESFilmicToneMapping;R.toneMappingExposure=1.05;
const S=new T.Scene();S.background=new T.Color(0x3a4048);
// winter sky for reflections
const E=new T.Scene();E.add(new T.Mesh(new T.SphereGeometry(50,32,16),new T.ShaderMaterial({side:T.BackSide,vertexShader:'varying vec3 d;void main(){d=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
fragmentShader:'varying vec3 d;void main(){vec3 n=normalize(d);vec3 c=mix(vec3(.62,.68,.76),vec3(.30,.38,.52),smoothstep(0.,.8,n.y));c=mix(vec3(.16,.16,.17),c,smoothstep(-.12,.05,n.y));c+=vec3(9.,6.8,4.6)*pow(max(dot(n,normalize(vec3(-.6,.55,-.7))),0.),70.);gl_FragColor=vec4(c,1.);}'})));
const pm=new T.PMREMGenerator(R);S.environment=pm.fromScene(E,.02).texture;S.environmentIntensity=.62;
const L=new T.DirectionalLight(0xffe2c4,3.1);L.castShadow=true;L.shadow.mapSize.set(2048,2048);L.shadow.normalBias=.012;L.shadow.radius=3;S.add(L,L.target);
const rim=new T.DirectionalLight(0x9fc0ee,1.5);S.add(rim,rim.target);
const tex={};for(const [k,m] of Object.entries(D.maps)){const mk=(s,c)=>{const t=new T.DataTexture(b64(s,Uint8Array),m.n,m.n);t.wrapS=t.wrapT=T.RepeatWrapping;t.magFilter=T.LinearFilter;t.minFilter=T.LinearMipmapLinearFilter;t.generateMipmaps=true;t.anisotropy=8;t.needsUpdate=true;return t};tex[k]={n:mk(m.normal),r:mk(m.rough),metal:m.metal}}
const MATS={};function mat(k){return MATS[k]??=new T.MeshStandardMaterial({side:(k==='needle'||k==='snow')?T.DoubleSide:T.FrontSide,vertexColors:true,normalMap:tex[k].n,normalScale:new T.Vector2(1,1),roughnessMap:tex[k].r,roughness:1,metalness:tex[k].metal})}
let G=[];
window.shoot=s=>{for(const g of G)S.remove(g);G=[];R.setSize(s.w,s.h);
 const box=new T.Box3();
 for(const it of s.items){const g=new T.Group();for(const m of D.meshes[it.id]){const q=new T.BufferGeometry();
  q.setAttribute('position',new T.BufferAttribute(b64(m.pos,Float32Array),3));q.setAttribute('normal',new T.BufferAttribute(b64(m.nrm,Float32Array),3));
  q.setAttribute('uv',new T.BufferAttribute(b64(m.uv,Float32Array),2));q.setAttribute('color',new T.BufferAttribute(b64(m.col,Float32Array),3));
  q.setIndex(new T.BufferAttribute(b64(m.tri,Uint32Array),1));const o=new T.Mesh(q,s.clay?new T.MeshStandardMaterial({color:0xb0aca6,roughness:.8,wireframe:!!s.wire}):mat(m.material));o.castShadow=o.receiveShadow=true;g.add(o)}
  g.position.set(...it.at);g.rotation.y=(it.yaw||0)*Math.PI/180;g.scale.setScalar(it.scale||1);S.add(g);G.push(g);g.updateMatrixWorld(true);box.expandByObject(g)}
 const c=s.target?new T.Vector3(...s.target):box.getCenter(new T.Vector3()),r=s.radius||box.getSize(new T.Vector3()).length()/2;
 const cam=new T.PerspectiveCamera(s.fov||12,s.w/s.h,.01,1000);const a=(s.yaw||0)*Math.PI/180,p=(s.pitch??8)*Math.PI/180,dist=r/Math.sin((s.fov||12)*Math.PI/360)*(s.zoom||1);
 cam.position.set(c.x+Math.sin(a)*Math.cos(p)*dist,c.y+Math.sin(p)*dist,c.z-Math.cos(a)*Math.cos(p)*dist);cam.lookAt(c);
 const rot=(x,y,z)=>new T.Vector3(x,y,z).applyAxisAngle(new T.Vector3(0,1,0),-(s.lightYaw??a));
 L.position.copy(c).add(rot(-.65,.62,-.75).multiplyScalar(r*4));L.target.position.copy(c);const k=r*1.3;Object.assign(L.shadow.camera,{left:-k,right:k,top:k,bottom:-k,near:r,far:r*8});L.shadow.camera.updateProjectionMatrix();
 rim.position.copy(c).add(rot(.8,.5,.9).multiplyScalar(r*4));rim.target.position.copy(c);
 R.render(S,cam)};
window.ready=true;</script>"""
NODE = """
const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const a=JSON.parse(fs.readFileSync(0,'utf8'));
const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--no-proxy-server']});
const p=await b.newPage({viewport:{width:2000,height:1600}});
p.on('console',m=>{if(m.type()==='error')console.error(m.text())});p.on('pageerror',e=>{console.error(e.message);process.exitCode=1});
await p.goto(a.url);await p.waitForFunction('window.ready===true',null,{timeout:120000});
for(const s of a.shots){await p.evaluate(s=>window.shoot(s),s);await p.locator('canvas').screenshot({path:s.path,timeout:120000,type:s.path.endsWith('.jpg')?'jpeg':'png',...(s.path.endsWith('.jpg')?{quality:86}:{})});}
await b.close();})().catch(e=>{console.error(e);process.exit(1)});
"""


def b64(a, t):
    return base64.b64encode(np.ascontiguousarray(a, t).tobytes()).decode()


def srgb_to_linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def render(meshes: dict, shots: list[dict]):
    """meshes: id -> [Section, ...] with uv. shots: dict(path, w, h, items=[dict(id, at, yaw)], yaw, pitch, ...)"""
    from builder import mesh_detail
    maps = {}
    for k in {s.material for m in meshes.values() for s in m}:
        n, r = (m[::-1] for m in mesh_detail.maps(k))  # GL samples from the bottom row
        full = np.full(n.shape[:2] + (4,), 255, np.uint8)
        full[..., :3] = n
        rough = np.repeat(r[..., None], 4, 2)
        maps[k] = dict(n=n.shape[0], normal=b64(full, "u1"), rough=b64(rough, "u1"), metal=mesh_detail.SETS[k].metal)
    data = json.dumps(dict(maps=maps, meshes={i: [dict(material=s.material, pos=b64(s.pos, "f4"), nrm=b64(s.nrm, "f4"), uv=b64(s.uv * [1, -1], "f4"),
                                                      col=b64(srgb_to_linear(s.col), "f4"), tri=b64(s.tri, "u4")) for s in m] for i, m in meshes.items()})).encode()

    class H(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            body, kind = {"/": (PAGE.encode(), "text/html"), "/d.json": (data, "application/json")}.get(self.path, (None, "text/javascript"))
            if body is None:
                p = THREE / Path(self.path).name
                if not p.exists():
                    return self.send_error(404)
                body = p.read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", kind)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *_):
            pass

    for s in shots:
        s["path"] = str(Path(s["path"]).resolve())
        Path(s["path"]).parent.mkdir(parents=True, exist_ok=True)
        s.setdefault("w", 900), s.setdefault("h", 900)
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    try:
        r = subprocess.run(["node", "-e", NODE], input=json.dumps(dict(url=f"http://127.0.0.1:{srv.server_port}/", shots=shots), default=float), text=True, capture_output=True, timeout=600)
    finally:
        srv.shutdown()
    err = "\n".join(l for l in r.stderr.splitlines() if "favicon" not in l and "404" not in l)
    if err or r.returncode:
        raise RuntimeError(err or "preview failed")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="+")
    ap.add_argument("--out", default=str(ROOT / ".cache/mesh_preview"))
    ap.add_argument("--yaw", default="25")
    ap.add_argument("--pitch", type=float, default=8)
    ap.add_argument("--clay", action="store_true")
    ap.add_argument("--zoom", type=float, default=1)
    ap.add_argument("--gap", type=float, default=1.1, help="spacing when several angles share one picture")
    ap.add_argument("--size", default="900x900")
    a = ap.parse_args()
    from builder import meshes
    got = {i: meshes.sections(i) for i in a.ids}
    w, h = (int(v) for v in a.size.split("x"))
    yaws = [float(y) for y in a.yaw.split(",")]
    shots = []
    for i, m in got.items():
        span = max(np.ptp(np.concatenate([s.pos for s in m]), axis=0)[[0, 2]].max() * a.gap, 0.1)
        mid = (np.concatenate([s.pos for s in m]).min(0) + np.concatenate([s.pos for s in m]).max(0)) / 2
        items = [dict(id=i, at=[-(k - (len(yaws) - 1) / 2) * span, 0, 0], yaw=y) for k, y in enumerate(yaws)]
        r = max(np.ptp(np.concatenate([s.pos for s in m])[:, 1]) / 2 * 1.08, span * len(yaws) / 2 / (w / h))
        shots.append(dict(path=f"{a.out}/{i}{'_clay' if a.clay else ''}.png", w=w, h=h, items=items, pitch=a.pitch, clay=a.clay, zoom=a.zoom, radius=r, target=[0, float(mid[1]), 0]))
    render(got, shots)
    for s in shots:
        print(s["path"])


if __name__ == "__main__":
    main()
