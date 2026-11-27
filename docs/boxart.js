// Finds box art, title screens and gameplay screenshots for a game by matching
// its file name against the libretro-thumbnails catalogue (names only, in /thumbs).
// Images are loaded from the libretro-thumbnails repositories on GitHub.

const REPOS = {
  gb: "Nintendo_-_Game_Boy",
  gbc: "Nintendo_-_Game_Boy_Color",
  gba: "Nintendo_-_Game_Boy_Advance",
  nds: "Nintendo_-_Nintendo_DS",
  nes: "Nintendo_-_Nintendo_Entertainment_System",
  snes: "Nintendo_-_Super_Nintendo_Entertainment_System",
  n64: "Nintendo_-_Nintendo_64",
  psx: "Sony_-_PlayStation",
  gc: "Nintendo_-_GameCube",
};
const BOX = 1, SNAP = 2, TITLE = 4;
const STOP = new Set(["the", "a", "an", "of", "and", "version", "edition"]);
const ROMAN = { ii: "2", iii: "3", iv: "4", v: "5", vi: "6", vii: "7", viii: "8", ix: "9", x: "10" };
const BAD = /\((beta|proto|demo|sample|kiosk|debug|pirate|hack|aftermarket)/i;
const REGION = [/\(usa, europe\)/i, /\(usa\)/i, /\(world\)/i, /\(usa,/i, /\(europe\)/i, /\(europe,/i, /\(japan, usa\)/i, /\(japan\)/i];

export const hasCatalogue = system => !!REPOS[system];

function tokens(s) {
  return s.normalize("NFD").replace(/[̀-ͯ]/g, "")
    .toLowerCase()
    .replace(/\s*[\[(][^\])]*[\])]/g, " ")
    .replace(/&/g, " and ")
    .replace(/[^a-z0-9]+/g, " ")
    .trim().split(" ")
    .map(t => ROMAN[t] || t)
    .filter(t => t && !STOP.has(t));
}

const indexes = new Map();
function loadIndex(system) {
  if (!indexes.has(system)) {
    indexes.set(system, fetch(`thumbs/${system}.txt`).then(r => {
      if (!r.ok) throw new Error("index " + r.status);
      return r.text();
    }).then(text => text.split("\n").filter(Boolean).map(line => {
      const bar = line.indexOf("|");
      const name = line.slice(bar + 1);
      const tk = tokens(name);
      return { name, flags: +line.slice(0, bar), tk, key: tk.join(" "), compact: tk.join(""), set: new Set(tk) };
    })).catch(err => { indexes.delete(system); throw err; }));
  }
  return indexes.get(system);
}

function regionRank(name) {
  const i = REGION.findIndex(r => r.test(name));
  return i < 0 ? REGION.length : i;
}

function score(want, wantKey, wantCompact, e) {
  if (!e.tk.length) return 0;
  if (e.key === wantKey || e.compact === wantCompact) return 1;   // "Fire Red" == "FireRed"
  let common = 0;
  for (const t of want) if (e.set.has(t)) common++;
  if (!common) return 0;
  const dice = (2 * common) / (want.length + e.tk.length);
  // Every word the player typed appears in the catalogue name ("pokemon emerald" -> "Pokemon - Emerald Version").
  const contained = common === want.length && want.length >= 2 ? 0.72 + 0.26 * (want.length / e.tk.length) : 0;
  const squeezed = wantCompact.length >= 8 && e.compact.includes(wantCompact) ? 0.72 + 0.26 * (wantCompact.length / e.compact.length) : 0;
  return Math.max(dice, contained, squeezed);
}

/** Returns { repo, name, flags } for the best match, or null. */
export async function findArt(game) {
  const systems = game.system === "gbc" ? ["gbc", "gb"] : game.system === "gb" ? ["gb", "gbc"] : [game.system];
  const base = (game.romName || game.fileName || game.name).replace(/\.[^.]+$/, "");
  const want = tokens(base.replace(/^\d{3,5}\s*-\s*/, ""));   // scene release numbers like "1234 - "
  if (!want.length) return null;
  const wantKey = want.join(" "), wantCompact = want.join("");
  let best = null;
  for (const sys of systems) {
    if (!REPOS[sys]) continue;
    const list = await loadIndex(sys);
    // Exact catalogue name (No-Intro file names) wins straight away.
    const exact = list.find(e => e.name === base);
    if (exact) return { repo: REPOS[sys], name: exact.name, flags: exact.flags };
    for (const e of list) {
      let s = score(want, wantKey, wantCompact, e);
      if (s < 0.7) continue;
      if (BAD.test(e.name)) s -= 0.08;
      if (!(e.flags & BOX)) s -= 0.05;
      s -= regionRank(e.name) * 0.004;
      if (sys !== systems[0]) s -= 0.02;
      if (!best || s > best.s) best = { s, repo: REPOS[sys], name: e.name, flags: e.flags };
    }
  }
  return best && best.s >= 0.7 ? { repo: best.repo, name: best.name, flags: best.flags } : null;
}

const url = (repo, folder, name) =>
  `https://raw.githubusercontent.com/libretro-thumbnails/${repo}/master/${folder}/${encodeURIComponent(name)}.png`;

/** Turns a match into image URLs (any of them can be null). */
export function artUrls(art) {
  if (!art) return { box: null, snap: null, title: null };
  return {
    box: art.flags & BOX ? url(art.repo, "Named_Boxarts", art.name) : null,
    snap: art.flags & SNAP ? url(art.repo, "Named_Snaps", art.name) : null,
    title: art.flags & TITLE ? url(art.repo, "Named_Titles", art.name) : null,
  };
}
