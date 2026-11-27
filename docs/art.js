// Original, procedurally generated cover art. Every game gets its own scene,
// picked and colored from a hash of its name so it never changes between visits.

function rng(seed) {
  return () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const hsl = (h, s, l, a = 1) => `hsla(${((h % 360) + 360) % 360} ${s}% ${l}% / ${a})`;
const f = n => Math.round(n * 10) / 10;

function ridge(r, base, amp, rough) {
  let y = base, d = `M0 200 L0 ${f(y)}`;
  for (let x = 0; x <= 200; x += 8) {
    y += (r() - 0.5) * rough;
    y = Math.max(base - amp, Math.min(base + amp * 0.4, y));
    d += ` L${x} ${f(y)}`;
  }
  return d + " L200 200 Z";
}

function stars(r, n, maxY, opacity = 0.9) {
  let s = "";
  for (let i = 0; i < n; i++) {
    s += `<circle cx="${f(r() * 200)}" cy="${f(r() * maxY)}" r="${f(0.3 + r() * 0.9)}" fill="#fff" opacity="${f((0.3 + r() * 0.7) * opacity)}"/>`;
  }
  return s;
}

const SCENES = {
  peaks(r, h, id) {
    const sunX = 50 + r() * 100, sunY = 50 + r() * 30, sunR = 20 + r() * 14;
    let layers = "";
    for (let i = 0; i < 4; i++) {
      layers += `<path d="${ridge(r, 105 + i * 22, 26 - i * 3, 22)}" fill="${hsl(h + 10 + i * 6, 45 - i * 4, 52 - i * 12)}"/>`;
    }
    return `<defs><linearGradient id="${id}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${hsl(h - 20, 55, 16)}"/><stop offset="1" stop-color="${hsl(h + 25, 70, 62)}"/></linearGradient>
      <radialGradient id="${id}g"><stop offset="0" stop-color="${hsl(h + 50, 100, 85)}" stop-opacity=".9"/><stop offset="1" stop-color="${hsl(h + 50, 100, 70)}" stop-opacity="0"/></radialGradient></defs>
      <rect width="200" height="200" fill="url(#${id}s)"/>${stars(r, 24, 70, 0.7)}
      <circle cx="${f(sunX)}" cy="${f(sunY)}" r="${f(sunR * 2.4)}" fill="url(#${id}g)"/>
      <circle cx="${f(sunX)}" cy="${f(sunY)}" r="${f(sunR)}" fill="${hsl(h + 50, 95, 82)}"/>${layers}`;
  },

  sunset(r, h, id) {
    const sunR = 38 + r() * 12;
    let stripes = "", grid = "";
    for (let i = 0; i < 6; i++) stripes += `<rect x="0" y="${f(100 + i * 7 - i * i * 0.3)}" width="200" height="${f(1.2 + i * 0.9)}" fill="#000"/>`;
    for (let i = 1; i <= 9; i++) { const y = 130 + Math.pow(i / 9, 1.8) * 70; grid += `<line x1="0" y1="${f(y)}" x2="200" y2="${f(y)}"/>`; }
    for (let i = -8; i <= 8; i++) grid += `<line x1="100" y1="130" x2="${100 + i * 30}" y2="200"/>`;
    return `<defs><linearGradient id="${id}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${hsl(h + 250, 60, 10)}"/><stop offset=".65" stop-color="${hsl(h + 300, 70, 38)}"/><stop offset="1" stop-color="${hsl(h + 330, 85, 60)}"/></linearGradient>
      <linearGradient id="${id}u" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${hsl(h + 50, 100, 70)}"/><stop offset="1" stop-color="${hsl(h + 330, 95, 62)}"/></linearGradient>
      <mask id="${id}m"><rect width="200" height="200" fill="#fff"/>${stripes}</mask></defs>
      <rect width="200" height="200" fill="url(#${id}s)"/>${stars(r, 30, 80)}
      <circle cx="100" cy="${f(128 - sunR * 0.55)}" r="${f(sunR)}" fill="url(#${id}u)" mask="url(#${id}m)"/>
      <path d="${ridge(r, 124, 14, 18)}" fill="${hsl(h + 270, 50, 14)}"/>
      <rect y="130" width="200" height="70" fill="${hsl(h + 260, 55, 8)}"/>
      <g stroke="${hsl(h + 320, 95, 65)}" stroke-width=".8" opacity=".8">${grid}</g>`;
  },

  orbit(r, h, id) {
    const px = 70 + r() * 60, py = 85 + r() * 40, pr = 34 + r() * 16, tilt = -25 + r() * 50;
    return `<defs><radialGradient id="${id}s" cx=".5" cy=".4" r=".8"><stop offset="0" stop-color="${hsl(h + 220, 45, 16)}"/><stop offset="1" stop-color="${hsl(h + 240, 50, 4)}"/></radialGradient>
      <radialGradient id="${id}p" cx=".35" cy=".3" r=".9"><stop offset="0" stop-color="${hsl(h + 20, 85, 72)}"/><stop offset=".7" stop-color="${hsl(h, 70, 40)}"/><stop offset="1" stop-color="${hsl(h - 20, 60, 16)}"/></radialGradient>
      <clipPath id="${id}c"><rect x="0" y="0" width="200" height="${f(py)}"/></clipPath></defs>
      <rect width="200" height="200" fill="url(#${id}s)"/>${stars(r, 70, 200)}
      <g transform="rotate(${f(tilt)} ${f(px)} ${f(py)})"><ellipse cx="${f(px)}" cy="${f(py)}" rx="${f(pr * 1.9)}" ry="${f(pr * 0.42)}" fill="none" stroke="${hsl(h + 40, 70, 75)}" stroke-width="3.5" opacity=".55"/></g>
      <circle cx="${f(px)}" cy="${f(py)}" r="${f(pr)}" fill="url(#${id}p)"/>
      <g transform="rotate(${f(tilt)} ${f(px)} ${f(py)})"><ellipse cx="${f(px)}" cy="${f(py)}" rx="${f(pr * 1.9)}" ry="${f(pr * 0.42)}" fill="none" stroke="${hsl(h + 40, 80, 80)}" stroke-width="3.5" clip-path="url(#${id}c)" transform="rotate(180 ${f(px)} ${f(py)})"/></g>
      <circle cx="${f(30 + r() * 140)}" cy="${f(20 + r() * 40)}" r="${f(5 + r() * 6)}" fill="${hsl(h + 180, 30, 80)}" opacity=".85"/>`;
  },

  waves(r, h, id) {
    let w = "";
    for (let i = 0; i < 6; i++) {
      const y = 110 + i * 16, a = 4 + r() * 5, ph = r() * 40, len = 30 + r() * 20;
      let d = `M0 200 L0 ${f(y)}`;
      for (let x = 0; x <= 200; x += 5) d += ` L${x} ${f(y + Math.sin((x + ph) / len * Math.PI * 2) * a)}`;
      w += `<path d="${d} L200 200 Z" fill="${hsl(h + 190 + i * 4, 60, 50 - i * 7)}"/>`;
    }
    return `<defs><linearGradient id="${id}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${hsl(h + 200, 60, 55)}"/><stop offset="1" stop-color="${hsl(h + 30, 90, 75)}"/></linearGradient></defs>
      <rect width="200" height="200" fill="url(#${id}s)"/>
      <circle cx="${f(40 + r() * 120)}" cy="${f(85 + r() * 15)}" r="${f(24 + r() * 10)}" fill="${hsl(h + 40, 100, 88)}" opacity=".95"/>${w}`;
  },

  city(r, h, id) {
    let b = "", x = -4;
    while (x < 200) {
      const w = 14 + r() * 22, top = 80 + r() * 70;
      b += `<rect x="${f(x)}" y="${f(top)}" width="${f(w)}" height="${f(200 - top)}" fill="${hsl(h + 230, 35, 10 + r() * 8)}"/>`;
      for (let wy = top + 6; wy < 196; wy += 7) for (let wx = x + 3; wx < x + w - 3; wx += 5) {
        if (r() < 0.32) b += `<rect x="${f(wx)}" y="${f(wy)}" width="2.2" height="3" fill="${hsl(h + 45, 100, 72)}" opacity="${f(0.5 + r() * 0.5)}"/>`;
      }
      x += w + 1;
    }
    return `<defs><linearGradient id="${id}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${hsl(h + 230, 60, 8)}"/><stop offset="1" stop-color="${hsl(h + 280, 55, 34)}"/></linearGradient></defs>
      <rect width="200" height="200" fill="url(#${id}s)"/>${stars(r, 40, 90)}
      <circle cx="${f(30 + r() * 140)}" cy="${f(30 + r() * 25)}" r="${f(12 + r() * 8)}" fill="${hsl(h + 50, 70, 88)}"/>${b}`;
  },

  aurora(r, h, id) {
    let blobs = "", grads = "";
    for (let i = 0; i < 4; i++) {
      const hh = h + i * 38 - 40;
      grads += `<radialGradient id="${id}b${i}"><stop offset="0" stop-color="${hsl(hh, 90, 62)}" stop-opacity=".85"/><stop offset="1" stop-color="${hsl(hh, 90, 50)}" stop-opacity="0"/></radialGradient>`;
      blobs += `<ellipse cx="${f(r() * 200)}" cy="${f(40 + r() * 110)}" rx="${f(70 + r() * 60)}" ry="${f(30 + r() * 40)}" fill="url(#${id}b${i})" transform="rotate(${f(r() * 60 - 30)} 100 100)"/>`;
    }
    return `<defs>${grads}</defs><rect width="200" height="200" fill="${hsl(h + 220, 45, 7)}"/>${blobs}${stars(r, 36, 200, 0.8)}
      <path d="${ridge(r, 168, 10, 10)}" fill="${hsl(h + 220, 40, 5)}"/>`;
  },
};

const NAMES = Object.keys(SCENES);
const cache = new Map();

/** Returns an inline SVG string for this game. `hue` is the base hue of the game's system. */
export function sceneSVG(key, hue, seed) {
  const ck = key + "|" + hue;
  if (cache.has(ck)) return cache.get(ck);
  const r = rng(seed);
  const scene = NAMES[seed % NAMES.length];
  const id = "a" + (seed >>> 0).toString(36);
  const h = hue + (r() * 60 - 30);
  const svg = `<svg class="scene" viewBox="0 0 200 200" preserveAspectRatio="xMidYMid slice" aria-hidden="true">${SCENES[scene](r, h, id)}</svg>`;
  cache.set(ck, svg);
  return svg;
}
