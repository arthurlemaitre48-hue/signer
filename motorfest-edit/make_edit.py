#!/usr/bin/env python3
"""Cut a folder of gameplay clips into a beat-synced 16:9 edit.

  python3 make_edit.py CLIPS_DIR SONG_FILE OUT.mp4 [--title "TEXT"] [--sub "TEXT"] [--plan plan.json]

Clips are placed by how much they move: calm ones open, fast ones hit the drop.
To force a clip into a role, start its file name with intro_, launch_, hero_ or end_.
--plan picks every shot by hand: a list with one [file, start seconds, zoom, centre x, centre y] per slot.
Needs: ffmpeg, numpy, opencv-python-headless, pillow
"""
import argparse, glob, json, os, subprocess, sys, tempfile
from multiprocessing import get_context
import cv2, numpy as np
from PIL import Image, ImageDraw, ImageFont

cv2.setNumThreads(1)      # one worker per core; OpenCV threads would fight them

W, H, FPS = 1920, 1080, 60
DROP, STEP, HIT, END = 3.69, 0.7291, 20.78, 22.8      # measured from the song
k = lambda n: DROP + STEP * n
KICKS = [k(n) for n in range(24)] + [HIT]
# start, end, role, (speed at start, speed at end)
SLOTS = [(0, 1.9, 'intro', (.8, .8)), (1.9, 3.55, 'intro', (.8, .6)),
         (k(0), k(2), 'launch', (2.4, .9)), (k(2), k(3), 'fast', (1.6, 1)), (k(3), k(4), 'fast', (1.6, 1)),
         (k(4), k(6), 'fast', (2.2, .7)), (k(6), k(7), 'fast', (1.6, 1)), (k(7), k(8), 'fast', (1.6, 1)),
         (k(8), k(9), 'fast', (1.6, 1)), (k(9), k(11), 'fast', (.6, 2.2)), (k(11), k(14), 'hero', (.5, .4)),
         (k(14), k(15), 'fast', (1.8, 1)), (k(15), k(16), 'fast', (1.8, 1)), (k(16), k(17), 'fast', (1.8, 1)),
         (k(17), k(18), 'fast', (1.8, 1)), (k(18), k(19), 'fast', (1.8, 1)), (k(19), k(19.5), 'fast', (1.5, 1.5)),
         (k(19.5), k(20), 'fast', (1.5, 1.5)), (k(20), k(20.5), 'fast', (1.5, 1.5)), (k(20.5), k(21), 'fast', (1.5, 1.5)),
         (k(21), k(22), 'fast', (1.8, 1)), (k(22), k(23), 'fast', (1, 2.4)), (HIT, END, 'end', (.5, .4))]
fr = lambda t: int(round(t * FPS))


def analyse(path):
    """Motion per 0.1 s and hard cuts, from a tiny copy of the clip."""
    w, h = 96, 54
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-an', '-vf', f'fps=10,scale={w}:{h},format=gray',
                          '-f', 'rawvideo', '-'], stdout=subprocess.PIPE, check=True).stdout
    a = np.frombuffer(raw, np.uint8).reshape(-1, h, w).astype(np.float32)
    d = np.abs(np.diff(a, axis=0)).mean((1, 2)) if len(a) > 1 else np.zeros(1)
    med = np.median(d) + 1e-3
    cuts = [i + 1 for i, x in enumerate(d) if x > 25 and x > 5 * med]
    dark = a.mean((1, 2)) < 10
    return dict(path=path, n=len(a), motion=np.append(d, d[-1]), cuts=cuts, dark=dark,
                tag=os.path.basename(path).lower().split('_')[0])


def plan(clips):
    """Give every slot its own stretch of footage; reuse only when there is nothing left."""
    used, uses, out, prev = {}, {}, {}, {}
    order = sorted(range(len(SLOTS)), key=lambda i: {'end': 0, 'hero': 1, 'launch': 2, 'intro': 3}.get(SLOTS[i][2], 4))
    roles = {'intro', 'launch', 'hero', 'end'}
    top = max(np.percentile(c['motion'], 90) for c in clips) + 1e-3
    for i in order:
        a, b, role, sp = SLOTS[i]
        need = int(np.ceil((b - a) * (sp[0] + sp[1]) / 2 * 10)) + 2
        best = None
        for ci, c in enumerate(clips):
            if c['tag'] in roles and c['tag'] != role and role != 'fast':
                continue
            for s in range(0, max(1, c['n'] - need), 2):
                e = min(s + need, c['n'])
                if any(s < q < e for q in c['cuts']) or c['dark'][s:e].mean() > .5:
                    continue
                m = c['motion'][s:e].mean() / top
                score = -m if role == 'intro' else m * .5 if role in ('hero', 'end') else m
                score -= 3 * any(s < y and e > x for x, y in used.get(ci, []))
                score -= .45 * uses.get(ci, 0) + .8 * (ci in (prev.get(i - 1), prev.get(i + 1)))
                score += 5 * (c['tag'] == role) - 1.5 * (c['tag'] in roles and c['tag'] != role)
                score -= 2 * (c['n'] < need)
                if best is None or score > best[0]:
                    best = (score, ci, s, e)
        if best is None:
            best = (0, i % len(clips), 0, clips[i % len(clips)]['n'])
        _, ci, s, e = best
        used.setdefault(ci, []).append((s, e)); uses[ci] = uses.get(ci, 0) + 1; prev[i] = ci
        out[i] = (clips[ci]['path'], s / 10)
    return [out[i] for i in range(len(SLOTS))]


def grade_tables():
    """Warm highlights, teal shadows, more contrast and colour, as fast lookups."""
    luma = np.array([.114, .587, .299]); sat, tone = 1.18, np.array([-.07, 0, .07])          # BGR
    m = np.eye(3) * sat + np.outer(1 - sat + tone, luma)
    v = np.arange(256) / 255; curve = v * .55 + v * v * (3 - 2 * v) * .45
    lut = {r: (np.clip(curve * g, 0, 1) * 255).round().astype(np.uint8) for r, g in (('intro', .88), ('', 1))}
    return np.hstack([m, (-.5 * tone * 255)[:, None]]).astype(np.float32), lut


COLOR, LUT = grade_tables()
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
VIG = 1 - .38 * np.clip((((xx / W - .5) ** 2 + (yy / H - .5) ** 2) * 2.2), 0, 1) ** 1.3
VIG = np.dstack([(VIG * 255).astype(np.uint8)] * 3)
GRAIN = [np.dstack([cv2.resize(np.random.default_rng(q).normal(8, 3, (H // 2, W // 2)).clip(0, 16).astype(np.uint8), (W, H),
                               interpolation=cv2.INTER_NEAREST)] * 3) for q in range(6)]


def font(size):
    for p in ('/usr/share/fonts/opentype/inter/InterDisplay-BlackItalic.otf', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default(size)


def title_layer(title, sub):
    size = 230
    while size > 40 and font(size).getlength(title) > W * .82:
        size -= 6
    im = Image.new('L', (W, H), 0); d = ImageDraw.Draw(im)
    d.text((W / 2, H / 2), title, 255, font(size), anchor='mm')
    d.text((W / 2, H / 2 + size * .72), sub, 220, font(46), anchor='mm')
    return np.asarray(im, np.float32)[..., None] / 255


def fit(f, z=1, cx=.5, cy=.5):
    h, w = f.shape[:2]
    if z > 1:
        cw, ch = int(w / z), int(h / z); x, y = int((w - cw) * cx), int((h - ch) * cy)
        f = f[y:y + ch, x:x + cw]; h, w = ch, cw
    s = max(W / w, H / h)
    f = cv2.resize(f, (int(np.ceil(w * s)), int(np.ceil(h * s))), interpolation=cv2.INTER_AREA if s < 1 else cv2.INTER_CUBIC)
    y, x = (f.shape[0] - H) // 2, (f.shape[1] - W) // 2
    return f[y:y + H, x:x + W]


def between(a, b, t, flow):
    if t < .03: return a
    if t > .97: return b
    fw, bw = flow
    A = cv2.remap(a, xx - fw[..., 0] * t, yy - fw[..., 1] * t, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
    B = cv2.remap(b, xx - bw[..., 0] * (1 - t), yy - bw[..., 1] * (1 - t), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
    return cv2.addWeighted(A, 1 - t, B, t, 0)


def optical(a, b):
    g = [cv2.resize(cv2.cvtColor(q, cv2.COLOR_BGR2GRAY), (W // 3, H // 3)) for q in (a, b)]
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_FAST)
    return [cv2.resize(dis.calc(p, q, None), (W, H)) * 3 for p, q in ((g[0], g[1]), (g[1], g[0]))]


def render(job):
    i, (path, src0, *crop), tmp, title, sub = job
    a, b, role, (s0, s1) = SLOTS[i]
    f0 = fr(a); f1 = fr(SLOTS[i + 1][0]) if i + 1 < len(SLOTS) else fr(END)
    out = os.path.join(tmp, f'{i:02d}.mp4')
    enc = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'bgr24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-',
                            '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '19', '-threads', '1', '-pix_fmt', 'yuv420p', out], stdin=subprocess.PIPE)
    cap = cv2.VideoCapture(path); sf = cap.get(cv2.CAP_PROP_FPS) or 60
    cap.set(cv2.CAP_PROP_POS_FRAMES, int(src0 * sf))
    ok, cur = cap.read()
    if not ok:
        sys.exit(f'cannot read {path}')
    cur = fit(cur, *crop); ok, nx = cap.read(); nx = fit(nx, *crop) if ok else cur; pos = 0; flow = None
    T = title_layer(title, sub) if role == 'end' else None
    dur = b - a
    for f in range(f0, f1):
        t = f / FPS; u = t - a
        if u > dur + 1e-6:                                  # breath of black before the drop / last hit
            enc.stdin.write(bytes(W * H * 3)); continue
        p = u / dur; e = p * p * (3 - 2 * p)
        want = (s0 * u + (s1 - s0) * dur * (p ** 3 - p ** 4 / 2)) * sf   # integral of the eased speed
        while pos + 1 <= want:
            cur = nx; ok, q = cap.read(); nx = fit(q, *crop) if ok else cur; pos += 1; flow = None
        speed = s0 + (s1 - s0) * e; frac = want - pos
        if speed * sf / FPS < .95:
            flow = flow or optical(cur, nx); img = between(cur, nx, frac, flow)
        else:
            img = cur
        since = min([t - q for q in KICKS if t >= q - 1e-6] or [9])
        beat = np.exp(-since * 9) if role not in ('intro',) else 0
        big = np.exp(-(t - DROP) * 5) if DROP <= t < DROP + 1 else np.exp(-(t - HIT) * 5) if t >= HIT else 0
        zoom = 1.05 + .05 * beat + .12 * big + (.04 * p if role in ('intro', 'hero', 'end') else .11 * (1 - p) ** 2)
        sh = (0 if role in ('intro', 'hero') else 7 * beat) + 26 * big
        dx, dy = sh * np.sin(t * 71 + i), sh * np.cos(t * 83 + i * 2)
        M = np.float32([[zoom, 0, (1 - zoom) * W / 2 + dx], [0, zoom, (1 - zoom) * H / 2 + dy]])
        img = cv2.warpAffine(img, M, (W, H), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
        blur = int(max(0, 1 - u / .1) * 70) if role == 'fast' else 0       # whip-pan entry
        if blur > 2:
            img = cv2.blur(img, (blur, 1))
        split = int(round(5 * beat + 16 * big))
        if split:
            img = np.dstack([np.roll(img[..., 0], -split, 1), img[..., 1], np.roll(img[..., 2], split, 1)])
        x = cv2.LUT(cv2.transform(img, COLOR), LUT['intro' if role == 'intro' else ''])
        x = cv2.multiply(x, VIG, scale=1 / 255)
        x = cv2.subtract(cv2.add(x, GRAIN[f % 6]), (8, 8, 8, 0))
        if role == 'end':
            y = T * min(1, u / .05); x = (x * .5 * (1 - y) + 255 * y).astype(np.uint8)
        gain = min(1, u / .5) if i == 0 else float(np.clip((END - t) / .7, 0, 1)) if role == 'end' else 1
        if big > .02 or gain < 1:
            x = cv2.convertScaleAbs(x, alpha=gain, beta=big * 140 * gain)
        bar = int(H * .115 * (1 if t < DROP else max(0, 1 - (t - DROP) / .18)))   # wide bars open on the drop
        if bar:
            x[:bar] = 0; x[H - bar:] = 0
        enc.stdin.write(x.tobytes())
    enc.stdin.close()
    if enc.wait():
        sys.exit('encoder failed')
    return out


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('clips'); ap.add_argument('song'); ap.add_argument('out')
    ap.add_argument('--title', default='ISLAND RUN'); ap.add_argument('--sub', default='')
    ap.add_argument('--plan')
    ap.add_argument('--jobs', type=int, default=os.cpu_count()); o = ap.parse_args()
    files = sorted(f for f in glob.glob(os.path.join(o.clips, '*')) if f.lower().endswith(('.mp4', '.mov', '.mkv', '.webm', '.m4v')))
    if not files:
        sys.exit('no clips found')
    with get_context('spawn').Pool(o.jobs) as pool, tempfile.TemporaryDirectory() as tmp:
        if o.plan:
            cuts = [[os.path.join(o.clips, c[0]), *c[1:]] for c in json.load(open(o.plan))]
            if len(cuts) != len(SLOTS):
                sys.exit(f'the plan needs {len(SLOTS)} shots, it has {len(cuts)}')
        else:
            cuts = plan(pool.map(analyse, files))
        for s, c in zip(SLOTS, cuts):
            print(f'{s[0]:6.2f}-{s[1]:5.2f} {s[2]:6} {os.path.basename(c[0])} @ {c[1]:.1f}s')
        parts = pool.map(render, [(i, c, tmp, o.title, o.sub) for i, c in enumerate(cuts)], chunksize=1)
        lst = os.path.join(tmp, 'l.txt'); open(lst, 'w').write(''.join(f"file '{p}'\n" for p in parts))
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', lst, '-i', o.song, '-map', '0:v', '-map', '1:a',
                        '-c:v', 'copy', '-c:a', 'aac', '-b:a', '256k',
                        '-af', f'afade=t=out:st={END - .15}:d=0.15', '-t', str(END), '-movflags', '+faststart', o.out], check=True)


if __name__ == '__main__':
    main()
