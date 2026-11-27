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

function stars(r, n, maxY, opacity = 0.9) {
  let s = "";
  for (let i = 0; i < n; i++) {
    s += `<circle cx="${f(r() * 200)}" cy="${f(r() * maxY)}" r="${f(0.3 + r() * 0.9)}" fill="#fff" opacity="${f((0.3 + r() * 0.7) * opacity)}"/>`;
  }
  return s;
}

// Soft, abstract compositions: layered light, no clip-art.
const SCENES = {
  aurora(r, h, id) {
    let blobs = "", grads = "";
    for (let i = 0; i < 4; i++) {
      const hh = h + i * 38 - 40;
      grads += `<radialGradient id="${id}b${i}"><stop offset="0" stop-color="${hsl(hh, 90, 62)}" stop-opacity=".85"/><stop offset="1" stop-color="${hsl(hh, 90, 50)}" stop-opacity="0"/></radialGradient>`;
      blobs += `<ellipse cx="${f(r() * 200)}" cy="${f(40 + r() * 110)}" rx="${f(70 + r() * 60)}" ry="${f(30 + r() * 40)}" fill="url(#${id}b${i})" transform="rotate(${f(r() * 60 - 30)} 100 100)"/>`;
    }
    return `<defs>${grads}</defs><rect width="200" height="200" fill="${hsl(h + 220, 45, 7)}"/>${blobs}${stars(r, 30, 200, 0.6)}`;
  },

  mesh(r, h, id) {
    // A mesh-gradient look: big overlapping pools of colour on a deep base.
    const cols = [hsl(h, 85, 60), hsl(h + 35, 90, 66), hsl(h - 40, 80, 52), hsl(h + 180, 60, 45), hsl(h + 15, 95, 72)];
    let g = "", e = "";
    cols.forEach((c, i) => {
      g += `<radialGradient id="${id}m${i}"><stop offset="0" stop-color="${c}" stop-opacity=".95"/><stop offset=".55" stop-color="${c}" stop-opacity=".35"/><stop offset="1" stop-color="${c}" stop-opacity="0"/></radialGradient>`;
      e += `<circle cx="${f(r() * 200)}" cy="${f(r() * 200)}" r="${f(70 + r() * 70)}" fill="url(#${id}m${i})"/>`;
    });
    return `<defs>${g}<linearGradient id="${id}l" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".18"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/></linearGradient></defs>
      <rect width="200" height="200" fill="${hsl(h + 200, 40, 10)}"/>${e}<rect width="200" height="200" fill="url(#${id}l)"/>`;
  },

  glow(r, h, id) {
    // One warm light source with fine rings, like a lens glow.
    const cx = 40 + r() * 120, cy = 30 + r() * 90;
    let rings = "";
    for (let i = 1; i <= 7; i++) rings += `<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(i * 22)}" fill="none" stroke="${hsl(h + i * 6, 90, 75)}" stroke-opacity="${f(0.16 - i * 0.015)}" stroke-width=".8"/>`;
    return `<defs><radialGradient id="${id}g" cx="${f(cx / 200)}" cy="${f(cy / 200)}" r=".9"><stop offset="0" stop-color="${hsl(h + 30, 100, 78)}"/><stop offset=".25" stop-color="${hsl(h, 85, 55)}"/><stop offset=".7" stop-color="${hsl(h - 30, 70, 18)}"/><stop offset="1" stop-color="${hsl(h - 40, 60, 7)}"/></radialGradient></defs>
      <rect width="200" height="200" fill="url(#${id}g)"/>${rings}`;
  },

  silk(r, h, id) {
    // Smooth folded ribbons of colour.
    let bands = "";
    for (let i = 0; i < 6; i++) {
      const y = 20 + i * 32 + r() * 10, a = 18 + r() * 22, ph = r() * 200;
      let d = `M-10 ${f(y)}`;
      for (let x = -10; x <= 210; x += 10) d += ` L${x} ${f(y + Math.sin((x + ph) / 46) * a)}`;
      d += ` L210 220 L-10 220 Z`;
      bands += `<path d="${d}" fill="${hsl(h + i * 12, 70, 62 - i * 8)}" fill-opacity=".55"/>`;
    }
    return `<defs><linearGradient id="${id}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${hsl(h + 20, 70, 22)}"/><stop offset="1" stop-color="${hsl(h - 20, 60, 8)}"/></linearGradient></defs>
      <rect width="200" height="200" fill="url(#${id}s)"/>${bands}`;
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
