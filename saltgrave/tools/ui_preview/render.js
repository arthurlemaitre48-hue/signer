// Turns the JSON from stage.luau into absolutely placed HTML and takes a screenshot of each.
// node render.js <folder with json> <folder with node_modules/@fontsource> <scene> [scene ...]
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const [dir, fonts, ...scenes] = process.argv.slice(2);
// em = TextSize / ratio: Roblox's TextSize is the height of a line, not of the em box.
const FONTS = {
  GrenzeGotisch: { css: 'Grenze Gotisch', pkg: 'grenze-gotisch', ratio: 1.48 },
  Merriweather: { css: 'Merriweather', pkg: 'merriweather', ratio: 1.257 },
};
const WEIGHT = { Regular: 400, Medium: 500, SemiBold: 600, Bold: 700 };
function faces() {
  let s = '';
  for (const f of Object.values(FONTS)) for (const w of [400, 500, 700]) for (const st of ['normal', 'italic']) {
    const p = path.join(fonts, 'node_modules/@fontsource', f.pkg, 'files', `${f.pkg}-latin-${w}-${st}.woff2`);
    if (fs.existsSync(p)) s += `@font-face{font-family:'${f.css}';font-weight:${w};font-style:${st};src:url(data:font/woff2;base64,${fs.readFileSync(p).toString('base64')})}`;
  }
  return s;
}
const lerp = (a, b, t) => a + (b - a) * t;
function at(list, t) {
  for (let i = 1; i < list.length; i++) if (t <= list[i][0] + 1e-6) {
    const [a, va] = list[i - 1], [b, vb] = list[i], k = b > a ? (t - a) / (b - a) : 1;
    return Array.isArray(va) ? va.map((x, j) => lerp(x, vb[j], k)) : lerp(va, vb, k);
  }
  return list[list.length - 1][1];
}
function gradient(g, base, alpha) {
  const ts = [...new Set([...g.color, ...g.alpha].map(c => c[0]))].sort((a, b) => a - b);
  const stops = ts.map(t => {
    const c = g.color.length ? at(g.color, t) : [255, 255, 255], a = g.alpha.length ? at(g.alpha, t) : 0;
    return `rgba(${c.map((x, i) => Math.round(x * base[i] / 255)).join(',')},${((1 - a) * (1 - alpha)).toFixed(4)}) ${(t * 100).toFixed(2)}%`;
  });
  return `linear-gradient(${90 + g.rot}deg,${stops.join(',')})`;
}
const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
function node(o, W, H) {
  const kids = o.k || [], find = c => kids.find(k => k.c === c);
  const s = find('UIScale')?.s ?? 1, g = find('UIGradient'), corner = find('UICorner');
  const w = o.size[0] * W + o.size[1], h = o.size[2] * H + o.size[3];
  const x = o.pos[0] * W + o.pos[1] - o.anchor[0] * w * s, y = o.pos[2] * H + o.pos[3] - o.anchor[1] * h * s;
  const css = [`left:${x}px`, `top:${y}px`, `width:${Math.max(0, w)}px`, `height:${Math.max(0, h)}px`, `z-index:${10 + o.z}`];
  const tf = [];
  if (s !== 1) { css.push('transform-origin:0 0'); tf.push(`scale(${s})`); }
  if (o.rot) tf.push(`rotate(${o.rot}deg)`);
  if (tf.length) css.push(`transform:${tf.join(' ')}`);
  if (o.clip || o.c === 'CanvasGroup') css.push('overflow:hidden');
  if (o.group) css.push(`opacity:${1 - o.group}`);
  if (o.bga < 1) css.push('background:' + (g && o.text === undefined ? gradient(g, o.bg, o.bga) : `rgba(${o.bg},${1 - o.bga})`));
  if (corner) css.push(`border-radius:${Math.min(corner.r[0] * Math.min(w, h) + corner.r[1], Math.min(w, h) / 2)}px`);
  const sh = [];
  for (const k of kids) {
    if (k.c === 'UIStroke' && k.mode === 'Border') sh.push(`0 0 0 ${k.t}px rgba(${k.color},${1 - k.a})`);
    if (k.c === 'UIShadow') sh.push(`0 ${k.oy}px ${k.blur}px rgba(0,0,0,${1 - k.a})`);
  }
  if (sh.length) css.push(`box-shadow:${sh.join(',')}`);
  let inner = '';
  if (o.text) {
    const f = FONTS[o.font], em = o.px / f.ratio, st = kids.find(k => k.c === 'UIStroke' && k.mode === 'Contextual');
    const j = { Left: 'flex-start', Center: 'center', Right: 'flex-end' }[o.xa], a = { Top: 'flex-start', Center: 'center', Bottom: 'flex-end' }[o.ya];
    const cut = o.trunc && !o.wrap ? 'max-width:100%;overflow:hidden;text-overflow:ellipsis;' : '';
    inner = `<div class=t data-n="${o.n}" style="justify-content:${j};align-items:${a}"><span style="${cut}font:${o.italic ? 'italic' : 'normal'} ${WEIGHT[o.weight] || 400} ${em}px/${o.px * o.lh}px '${f.css}';color:rgba(${o.tc},${1 - o.ta});text-align:${o.xa.toLowerCase()};white-space:${o.wrap ? 'pre-wrap' : 'pre'};${st ? `-webkit-text-stroke:${st.t * 2}px rgba(${st.color},${(1 - st.a) * (1 - o.ta)});paint-order:stroke fill` : ''}">${o.rich ? o.text : esc(o.text)}</span></div>`;
  }
  return `<div class=g data-n="${esc(o.n)}" style="${css.join(';')}">${inner}${kids.map(k => k.size ? node(k, w, h) : '').join('')}</div>`;
}
(async () => {
  const browser = await chromium.launch();
  const css = faces();
  for (const f of fs.readdirSync(dir).filter(f => /_\d+x\d+\.json$/.test(f) && scenes.includes(f.split('_')[0]))) {
    // An empty Lua table arrives as {}.
    const d = JSON.parse(fs.readFileSync(path.join(dir, f)), (k, v) => (['k', 'color', 'alpha'].includes(k) && !Array.isArray(v) ? [] : v));
    const page = await browser.newPage({ viewport: { width: d.w, height: d.h }, deviceScaleFactor: d.w < 1000 ? 2 : 1 });
    // A stand-in for the shore, only so the interface has something behind it.
    const sea = `<div class=g style="inset:0;background:radial-gradient(60% 30% at 62% 47%,rgba(196,190,176,.55),transparent),linear-gradient(#5b656b 0%,#8a908e 40%,#a8a69b 47%,#4c585d 48.5%,#2c363b 70%,#c3c9c9 71%,#8f999c 78%,#59646a 100%)"></div>
      <div class=g style="left:52%;top:40%;width:30%;height:9%;background:#2a3136;clip-path:polygon(0 90%,18% 40%,30% 55%,52% 5%,70% 50%,84% 35%,100% 90%)"></div>
      <div class=g style="left:47%;top:44%;width:3%;height:36%;background:#171a1c;clip-path:polygon(35% 0,65% 0,75% 20%,95% 35%,80% 100%,20% 100%,5% 35%,25% 20%)"></div>`;
    const layers = d.guis.sort((a, b) => (a.order ?? -1) - (b.order ?? -1)).map((g, i) => {
      if (g.c === 'BillboardGui') {
        if (!g.at) return '';
        const w = g.size[1], h = g.size[3];
        return `<div class=g style="left:${g.at[0] * d.w - w / 2}px;top:${g.at[1] * d.h - h / 2}px;width:${w}px;height:${h}px;z-index:1">${g.k.map(k => k.size ? node(k, w, h) : '').join('')}</div>`;
      }
      return `<div class=g style="inset:0;z-index:${i + 2}">${g.k.map(k => k.size ? node(k, d.w, d.h) : '').join('')}</div>`;
    }).join('');
    await page.setContent(`<style>${css}*{box-sizing:border-box}body{margin:0;overflow:hidden;background:#000}.g{position:absolute}.t{position:absolute;inset:0;display:flex;z-index:11}</style>${sea}${layers}`);
    await page.evaluate(() => document.fonts.ready);
    // Report text that is larger than its box or that leaves the window.
    const bad = await page.evaluate(() => [...document.querySelectorAll('.t')].flatMap(t => {
      if (t.closest('[data-n=Strip]')) return [];
      const s = t.firstChild.getBoundingClientRect(), b = t.getBoundingClientRect(), out = [], what = `${t.dataset.n}: "${t.textContent.slice(0, 40)}"`;
      if (s.width < 1) return out;
      if (s.width > b.width + 2) out.push(`${what} ${Math.round(s.width)} > ${Math.round(b.width)} wide`);
      if (s.height > b.height * 1.35 + 2) out.push(`${what} ${Math.round(s.height)} > ${Math.round(b.height)} high`);
      if (s.left < 0 || s.top < 0 || s.right > innerWidth || s.bottom > innerHeight) out.push(`${what} leaves the window`);
      return out;
    }));
    const n = await page.evaluate(() => document.querySelectorAll('.g').length);
    await page.screenshot({ path: path.join(dir, f.replace('.json', '.png')) });
    console.log(f, n + ' boxes', bad.length ? '\n   ' + bad.join('\n   ') : '');
    await page.close();
  }
  await browser.close();
})();
