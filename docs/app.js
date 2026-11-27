import { db, SYSTEMS, TABS, EXT_TO_SYSTEM, getSetting, setSetting, uid } from "./db.js";
import { sceneSVG } from "./art.js";
import { findArt as matchArt, artUrls, hasCatalogue } from "./boxart.js";

/* ------------------------------------------------------------------ icons */
const I = {
  play: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M7 4.8v14.4c0 .8.9 1.3 1.6.9l11.3-7.2c.6-.4.6-1.4 0-1.8L8.6 3.9C7.9 3.5 7 4 7 4.8z"/></svg>',
  plus: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>',
  gear: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z"/></svg>',
  search: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/></svg>',
  home: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 10.5 12 3l9 7.5V20a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z"/></svg>',
  grid: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round"><rect x="3.5" y="3.5" width="7" height="7" rx="2"/><rect x="13.5" y="3.5" width="7" height="7" rx="2"/><rect x="3.5" y="13.5" width="7" height="7" rx="2"/><rect x="13.5" y="13.5" width="7" height="7" rx="2"/></svg>',
  book: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 19.5V5a2 2 0 0 1 2-2h13v15H6a2 2 0 0 0-2 2zm0 0A2 2 0 0 0 6 22h13"/><path d="M9 7h6"/></svg>',
  dots: '<svg viewBox="0 0 24 24" fill="currentColor"><circle cx="5" cy="12" r="2"/><circle cx="12" cy="12" r="2"/><circle cx="19" cy="12" r="2"/></svg>',
  image: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="18" height="18" rx="3"/><circle cx="9" cy="9" r="2"/><path d="m21 15-5-5L5 21"/></svg>',
  wand: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m15 4 1 3 3 1-3 1-1 3-1-3-3-1 3-1zM5 20 15 10"/></svg>',
  trash: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/></svg>',
  pencil: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 20h4L19 9l-4-4L4 16z"/></svg>',
  link: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1"/><path d="M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"/></svg>',
  folder: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round"><path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/></svg>',
  swap: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M7 7h12l-3-3M17 17H5l3 3"/></svg>',
  eye: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/></svg>',
  shield: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round"><path d="M12 3 4 6v6c0 5 3.5 8 8 9 4.5-1 8-4 8-9V6z"/></svg>',
  sound: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M11 5 6 9H3v6h3l5 4z"/><path d="M15.5 8.5a5 5 0 0 1 0 7"/></svg>',
  user: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/></svg>',
  share: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3v12M8 7l4-4 4 4"/><path d="M5 12v7a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-7"/></svg>',
  back: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M15 5l-7 7 7 7"/></svg>',
  chev: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="m9 5 7 7-7 7"/></svg>',
};

/* ------------------------------------------------------------------ helpers */
const $ = (s, el = document) => el.querySelector(s);
const esc = s => String(s ?? "").replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const hash = s => { let h = 2166136261; for (const ch of String(s)) { h ^= ch.codePointAt(0); h = Math.imul(h, 16777619); } return h >>> 0; };
const isIOS = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
const standalone = window.navigator.standalone === true || matchMedia("(display-mode: standalone)").matches;

function hexToHue(hex) {
  const n = parseInt(hex.slice(1), 16), r = (n >> 16) / 255, g = ((n >> 8) & 255) / 255, b = (n & 255) / 255;
  const max = Math.max(r, g, b), min = Math.min(r, g, b), d = max - min;
  if (!d) return 0;
  let h = max === r ? ((g - b) / d) % 6 : max === g ? (b - r) / d + 2 : (r - g) / d + 4;
  return Math.round(h * 60 + 360) % 360;
}

function ago(ts) {
  if (!ts) return "Pas encore joué";
  const s = (Date.now() - ts) / 1000;
  if (s < 60) return "Joué à l'instant";
  if (s < 3600) return `Joué il y a ${Math.floor(s / 60)} min`;
  if (s < 86400) return `Joué il y a ${Math.floor(s / 3600)} h`;
  if (s < 86400 * 2) return "Joué hier";
  if (s < 86400 * 30) return `Joué il y a ${Math.floor(s / 86400)} jours`;
  return "Joué le " + new Date(ts).toLocaleDateString("fr-FR", { month: "short", day: "numeric" });
}

/** "Legend of Zelda, The - The Minish Cap (USA) [!].gba" -> "The Legend of Zelda: The Minish Cap" */
function prettyName(fileName) {
  let n = fileName.replace(/\.[a-z0-9]{1,4}$/i, "").replace(/[_]+/g, " ");   // only strip a real file extension
  n = n.replace(/\s*[\[(][^\])]*[\])]/g, "").replace(/\s+/g, " ").trim();
  n = n.replace(/^(.*?), (The|A|An)( - |$)/i, "$2 $1$3");
  n = n.replace(/ - /g, ": ");
  return n || fileName;
}

let toastTimer;
function toast(text) {
  const t = $("#toast");
  t.textContent = text;
  t.classList.add("show");
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => t.classList.remove("show"), 2600);
}

/* ------------------------------------------------------------------ sound */
let ac;
function sound(kind) {
  if (!state.sounds) return;
  try {
    ac = ac || new (window.AudioContext || window.webkitAudioContext)();
    if (ac.state === "suspended") ac.resume();
    const t = ac.currentTime, o = ac.createOscillator(), g = ac.createGain();
    const cfg = { tick: [1500, 1500, 0.018, 0.045], select: [740, 1180, 0.05, 0.16], back: [520, 300, 0.04, 0.14], tab: [980, 1100, 0.03, 0.08] }[kind] || [1000, 1000, 0.02, 0.05];
    o.type = "sine";
    o.frequency.setValueAtTime(cfg[0], t);
    o.frequency.exponentialRampToValueAtTime(cfg[1], t + cfg[3] * 0.6);
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(cfg[2], t + 0.006);
    g.gain.exponentialRampToValueAtTime(0.0001, t + cfg[3]);
    o.connect(g).connect(ac.destination);
    o.start(t);
    o.stop(t + cfg[3] + 0.02);
  } catch {}
}

/* ------------------------------------------------------------------ state */
const BUILTINS = [
  { id: "builtin-icube", kind: "app", builtin: true, system: "gc", name: "iCube", url: "dolphinios://", guide: "gamecube", site: "https://icube-emu.com", download: "apps/iCube.ipa", blurb: "Ouvre iCube · GameCube et Wii (tes propres jeux)" },
  { id: "builtin-xcloud", kind: "link", builtin: true, system: "pc", name: "Xbox Cloud Gaming", url: "https://www.xbox.com/play", blurb: "Jeux PC et Xbox en streaming · xbox.com/play" },
  { id: "builtin-gfn", kind: "link", builtin: true, system: "pc", name: "GeForce NOW", url: "https://play.geforcenow.com", blurb: "Tes jeux Steam et Epic en streaming" },
];

const state = {
  games: [],
  covers: new Map(),      // id -> object URL for custom covers
  tab: "all",
  items: [],
  focus: 0,
  name: "",
  sounds: true,
  hidden: [],
  view: "home",
};

async function loadAll() {
  state.games = await db.all("games");
  const covers = await db.all("covers");
  for (const url of state.covers.values()) URL.revokeObjectURL(url);
  state.covers.clear();
  for (const c of covers) state.covers.set(c.id, URL.createObjectURL(c.blob));
}

function itemsFor(tabId) {
  const tab = TABS.find(t => t.id === tabId) || TABS[0];
  const inTab = it => SYSTEMS[it.system] && (!tab.systems || tab.systems.includes(it.system));
  const mine = state.games.filter(inTab).sort((a, b) => (b.lastPlayed || 0) - (a.lastPlayed || 0) || (b.addedAt || 0) - (a.addedAt || 0));
  const builtins = tab.systems ? BUILTINS.filter(b => inTab(b) && !state.hidden.includes(b.id)) : [];
  const appTab = !!tab.systems && tab.systems.every(s => SYSTEMS[s].app);
  const add = { id: "add", kind: "add", system: tab.systems ? tab.systems[0] : null, appTab,
    name: tab.id === "gc" ? "Ajouter des jeux GameCube" : appTab ? "Ajouter un raccourci" : "Ajouter des jeux" };
  // In game tabs with nothing imported yet, "Add games" comes first.
  return mine.length || appTab ? [...mine, ...builtins, add] : [add, ...builtins];
}

/* ------------------------------------------------------------------ covers */
/** Box art, title screen and gameplay screenshot URLs for an item (custom cover wins for the box). */
function imagesFor(item) {
  const custom = state.covers.has(item.id);
  if (item.hb) {
    const shots = item.hb.shots || [];
    return { box: state.covers.get(item.id) || shots[0] || null, custom, screen: !custom && !!shots[0], snap: shots[0] || null, title: null, shots };
  }
  const urls = artUrls(item.art);
  return { box: state.covers.get(item.id) || urls.box, custom, snap: urls.snap, title: urls.title, shots: [urls.title, urls.snap].filter(Boolean) };
}

function colorsFor(item) {
  return { c: SYSTEMS[item.system]?.accent || "#8f9bff" };
}

function coverHTML(item) {
  const sys = SYSTEMS[item.system] || {};
  if (item.kind === "add") {
    return `<div class="cover"><div><div class="plus">${I.plus}</div><div class="lbl">${esc(item.name)}</div>
      <div class="sub">${item.system === "gc" ? "Choisis tes fichiers GameCube : ils s'affichent ici et s'ouvrent dans iCube" : item.appTab ? "Une tuile par jeu, qui ouvre iCube ou une autre app" : (item.system === "dos" ? "Importe un jeu PC (DOS) en .zip depuis l'app Fichiers" : item.system === "psx" ? "Un fichier .chd ou .pbp, ou un .zip avec .bin et .cue" : "Choisis tes fichiers de jeux dans l'app Fichiers")}</div></div></div>`;
  }
  const img = imagesFor(item);
  let imgs = "", cls = "";
  if (img.custom) { imgs = `<img class="fg" src="${img.box}" alt="">`; cls = "art photo"; }
  else if (img.screen) { imgs = `<img class="fg" src="${esc(img.box)}" alt="" loading="lazy">`; cls = "art screen"; }
  else if (img.box) { imgs = `<img class="bg" src="${esc(img.box)}" alt="" loading="lazy"><img class="fg" src="${esc(img.box)}" alt="" loading="lazy">`; cls = "art"; }
  const scene = sceneSVG(item.id + "|" + item.name, sys.accent ? hexToHue(sys.accent) : 230, hash(item.name + "|" + item.system));
  return `<div class="cover ${cls}">${scene}<div class="shine"></div><div class="scrim"></div>${imgs}
    <span class="sys">${esc(sys.short || "")}</span><div class="ttl">${esc(item.name)}</div></div>`;
}

// If remote box art fails to load, fall back to the generated cover.
document.addEventListener("error", e => {
  const img = e.target;
  if (img.tagName === "IMG" && img.closest(".cover")) {
    const cover = img.closest(".cover");
    cover.classList.remove("art");
    cover.querySelectorAll("img").forEach(i => i.remove());
  }
}, true);

/* ------------------------------------------------------------------ rendering */
const carousel = $("#carousel");

function renderTabs() {
  $("#tabs").innerHTML = TABS.map(t => {
    const n = t.systems ? state.games.filter(g => t.systems.includes(g.system)).length : state.games.length;
    return `<button class="tab ${t.id === state.tab ? "on" : ""}" data-tab="${t.id}" style="--c:${t.accent}">
      <span class="dot"></span>${esc(t.label)}${n ? `<span class="count">${n}</span>` : ""}</button>`;
  }).join("");
}

function renderCarousel(keepId) {
  state.items = itemsFor(state.tab);
  carousel.innerHTML = state.items.map((it, i) => {
    const { c } = it.kind === "add" ? { c: "#ffffff" } : colorsFor(it);
    return `<button class="tile ${it.kind === "add" ? "add" : ""}" role="option" data-i="${i}" style="--c:${c}" aria-label="${esc(it.name)}">${coverHTML(it)}</button>`;
  }).join("");
  let idx = keepId ? state.items.findIndex(x => x.id === keepId) : 0;
  if (idx < 0) idx = 0;
  state.focus = -1;
  tileMetrics = null;
  requestAnimationFrame(() => {
    scrollToIndex(idx, false);
    layoutTiles();
    setFocus(idx, true);
  });
}

function renderLibrary() {
  const q = $("#searchInput").value.trim().toLowerCase();
  const list = [...state.games]
    .filter(g => !q || g.name.toLowerCase().includes(q) || (SYSTEMS[g.system]?.label || "").toLowerCase().includes(q))
    .sort((a, b) => a.name.localeCompare(b.name));
  if (!list.length) {
    $("#grid").innerHTML = `<p class="empty-note">${state.games.length ? "Aucun résultat." : "Ta bibliothèque est vide.<br>Appuie sur <b>+</b> pour ajouter tes jeux."}</p>`;
    return;
  }
  const recent = q ? [] : [...state.games].filter(g => g.lastPlayed).sort((a, b) => b.lastPlayed - a.lastPlayed).slice(0, 8);
  const item = g => `
    <button class="gitem" data-id="${esc(g.id)}">
      <div class="art">${coverHTML(g)}</div>
      <div class="nm">${esc(g.name)}</div>
      <div class="sb">${esc(g.kind === "link" ? hostOf(g.url) : ago(g.lastPlayed))}</div>
    </button>`;
  let html = "";
  if (recent.length) html += `<section class="shelf"><h4>Joués récemment</h4><div class="row-scroll">${recent.map(item).join("")}</div></section>`;
  for (const [id, sys] of Object.entries(SYSTEMS)) {
    const games = list.filter(g => g.system === id);
    if (!games.length) continue;
    html += `<section class="shelf"><h4><span class="dot" style="background:${sys.accent}"></span>${esc(sys.label)}<span class="n">${games.length}</span></h4><div class="capsules">${games.map(item).join("")}</div></section>`;
  }
  $("#grid").innerHTML = html;
}

function setAccent(color) { document.documentElement.style.setProperty("--accent", color); }

function setFocus(i, force) {
  if (i === state.focus && !force) return;
  const prev = state.focus;
  state.focus = i;
  carousel.querySelectorAll(".tile").forEach((t, j) => t.classList.toggle("focus", j === i));
  const it = state.items[i];
  if (!it) return;
  if (prev !== -1 && prev !== i) sound("tick");
  const sys = SYSTEMS[it.system];
  setAccent(it.kind === "add" ? (state.tab === "all" ? "#ff7a68" : TABS.find(t => t.id === state.tab)?.accent || "#ff7a68") : colorsFor(it).c);

  let meta, label, icon = I.play;
  if (it.kind === "rom") { meta = ago(it.lastPlayed); label = "Jouer"; }
  else if (it.kind === "link") { meta = it.blurb || hostOf(it.url); label = "Ouvrir"; icon = I.share; }
  else if (it.kind === "app") { meta = it.blurb; label = "Ouvrir l'app"; icon = I.play; }
  else if (it.kind === "ext") { meta = `${ago(it.lastPlayed)} · dans ${EXT_LAUNCH[it.system]?.name || "une app"}`; label = "Jouer"; }
  else { meta = it.appTab ? "Lance tes autres apps depuis ton hub" : "Tes jeux restent sur ce téléphone"; label = it.appTab ? "Ajouter" : "Ajouter des jeux"; icon = I.plus; }
  const pill = it.kind === "add" ? "NOUVEAU" : (sys?.short || "");
  setHero(it.kind === "add" ? null : it);

  const details = $("#details");
  details.classList.remove("fade-swap"); void details.offsetWidth; details.classList.add("fade-swap");
  $("#meta").innerHTML = `<span class="pill">${esc(pill)}</span><span>${esc(meta)}</span>`;
  $("#title").textContent = it.kind === "add" ? (it.appTab ? "Ajoute un raccourci" : (state.games.length ? "Ajoute des jeux" : "Bienvenue")) : it.name;
  $("#title").classList.toggle("long", $("#title").textContent.length > 22);
  $("#btnPlay").innerHTML = `${icon}<span>${label}</span>`;
  $("#btnMore").style.visibility = it.kind === "add" ? "hidden" : "visible";
}

function hostOf(url) {
  try { const u = new URL(url); return u.protocol.startsWith("http") ? u.host.replace(/^www\./, "") : (u.protocol === "shortcuts:" ? "Lance un raccourci iOS" : "Ouvre une app"); } catch { return "Raccourci"; }
}

function gapPx() { return parseFloat(getComputedStyle(carousel).columnGap) || 18; }

let layoutRaf = 0, tileMetrics = null;
function measureTiles() {
  const tiles = carousel.children;
  if (!tiles.length) { tileMetrics = null; return; }
  tileMetrics = { centers: [...tiles].map(t => t.offsetLeft + t.offsetWidth / 2), step: tiles[0].offsetWidth + gapPx(), half: carousel.clientWidth / 2 };
}
function layoutTiles() {
  const tiles = carousel.children;
  if (!tiles.length) return;
  if (!tileMetrics || tileMetrics.centers.length !== tiles.length) measureTiles();
  const center = carousel.scrollLeft + tileMetrics.half;
  const step = tileMetrics.step;
  let best = 0, bestD = Infinity;
  for (let i = 0; i < tiles.length; i++) {
    const t = tiles[i];
    const d = (tileMetrics.centers[i] - center) / step;
    const ad = Math.abs(d);
    t.style.setProperty("--s", (1 - Math.min(ad, 1) * 0.12).toFixed(3));
    t.style.setProperty("--o", (1 - Math.min(ad, 1.6) * 0.38).toFixed(3));
    if (ad < bestD) { bestD = ad; best = i; }
  }
  if (best !== state.focus) setFocus(best);
}
carousel.addEventListener("scroll", () => {
  if (layoutRaf) return;
  layoutRaf = requestAnimationFrame(() => { layoutRaf = 0; layoutTiles(); });
}, { passive: true });
// Size the cover row from the screen: portrait covers, smaller in landscape and on short screens.
let lastTile = 0;
function fitTiles() {
  const landscape = innerWidth > innerHeight && innerHeight < 560;
  const tile = Math.round(landscape
    ? Math.max(84, Math.min(innerHeight * 0.3, 150))
    : Math.max(104, Math.min(innerWidth * 0.36, innerHeight * 0.21, 176)));
  if (tile === lastTile) return;
  lastTile = tile;
  $("#home").style.setProperty("--tile", tile + "px");
  tileMetrics = null;
  requestAnimationFrame(() => { scrollToIndex(state.focus, false); layoutTiles(); });
}
window.addEventListener("resize", () => { tileMetrics = null; fitTiles(); scrollToIndex(state.focus, false); layoutTiles(); });

function scrollToIndex(i, smooth = true) {
  const t = carousel.children[i];
  if (!t) return;
  carousel.scrollTo({ left: t.offsetLeft + t.offsetWidth / 2 - carousel.clientWidth / 2, behavior: smooth ? "smooth" : "auto" });
}

function move(delta) {
  const i = Math.max(0, Math.min(state.items.length - 1, state.focus + delta));
  if (i !== state.focus) scrollToIndex(i);
}

function switchTab(id) {
  if (id === state.tab) return;
  state.tab = id;
  sound("tab");
  renderTabs();
  renderCarousel();
  setSetting("tab", id);
  const el = $(`.tab[data-tab="${id}"]`);
  el && el.scrollIntoView({ behavior: "smooth", inline: "center", block: "nearest" });
}

function cycleTab(delta) {
  const i = TABS.findIndex(t => t.id === state.tab);
  switchTab(TABS[(i + delta + TABS.length) % TABS.length].id);
}

async function refresh(keepId) {
  await loadAll();
  renderTabs();
  renderCarousel(keepId ?? state.items[state.focus]?.id);
  if (state.view === "library") renderLibrary();
}

/* ------------------------------------------------------------------ clock */
function tick() {
  const d = new Date();
  $("#time").textContent = d.toLocaleTimeString("fr-FR", { hour: "2-digit", minute: "2-digit" });
  $("#date").textContent = d.toLocaleDateString("fr-FR", { weekday: "long", day: "numeric", month: "long" });

}

/* ------------------------------------------------------------------ actions */
// Games that run in another app: Game Hub shows them (with box art) and opens the app.
// iCube's own app link (Info.plist: dolphinios). No iOS Shortcut needed.
const ICUBE_IPA = new URL("apps/iCube.ipa", location.href).href;   // copy of the official iOS-Beta9 build
const EXT_LAUNCH = {
  gc: { name: "iCube", url: "dolphinios://", site: "https://icube-emu.com", guide: "gamecube", download: ICUBE_IPA },
};
const GC_EXTS = ["rvz", "gcm", "ciso", "gcz", "nkit"];

/** The native app behind a tile: the app itself, or the one an external game runs in. */
const appOf = it => it.kind === "app" ? it : it.kind === "ext" ? EXT_LAUNCH[it.system] : null;

/** iCube for this game: with the disc's ID, dolphinios://play?id=… starts the game itself. */
function launcherFor(it) {
  const app = EXT_LAUNCH[it.system];
  return it.discId ? { ...app, url: "dolphinios://play?id=" + encodeURIComponent(it.discId) } : app;
}

/** The main action: play a game, open a link or app, or add games. */
function activate(it) {
  if (!it) return;
  if (it.kind === "rom") return play(it);
  if (it.kind === "link") return openLink(it);
  if (it.kind === "app") return openApp(it);
  if (it.kind === "ext") { it.lastPlayed = Date.now(); it.plays = (it.plays || 0) + 1; db.put("games", it); return openApp(launcherFor(it)); }
  if (it.kind === "add") return it.system === "gc" ? pickGameCube() : it.appTab ? openShortcutForm(it.system) : openAdd();
}

/* ------------------------------------------------------------------ hero artwork */
// The focused game's artwork fills the top of the home screen and drifts slowly.
// Gameplay screenshots are shown crisp; box art alone becomes a soft colour field;
// games without pictures get their generated scene. Two layers crossfade.
const heroLayers = [...document.querySelectorAll(".hero-layer")];
let heroKey = null, heroFront = 0;

const BRAND = { key: "brand", html: '<div class="brand-bg"></div>', brand: true };

function heroFor(it) {
  const wall = state.covers.get("__wallpaper");
  const fallback = wall ? { key: "wall:" + wall, html: `<img src="${wall}" alt="">` } : BRAND;
  if (!it || it.kind === "add") return fallback;
  const img = imagesFor(it);
  if (img.custom) return { key: "c:" + img.box, html: `<img src="${img.box}" alt="">` };
  const shot = img.snap || img.title;
  if (shot) return { key: shot, html: `<img class="pixel" src="${esc(shot)}" alt="">` };
  if (img.box) return { key: img.box, html: `<img class="soft" src="${esc(img.box)}" alt="">` };
  return fallback;
}

function setHero(it) {
  const { key, html, brand } = heroFor(it);
  if (key === heroKey) return;
  heroKey = key;
  $("#hero").classList.toggle("brand-on", !!brand);
  const next = heroLayers[1 - heroFront], cur = heroLayers[heroFront];
  next.innerHTML = html;
  const show = () => {
    if (heroKey !== key) return;
    next.classList.add("on"); cur.classList.remove("on");
    heroFront = 1 - heroFront;
  };
  const im = next.querySelector("img");
  if (im && !im.complete) {
    im.onload = show;
    im.onerror = () => { if (heroKey === key) { next.innerHTML = BRAND.html; $("#hero").classList.add("brand-on"); show(); } };
  } else show();
}

/* ------------------------------------------------------------------ game page */
const gpage = $("#gamePage");
let pageItem = null;

function openGame(it) {
  if (!it || it.kind === "add") return activate(it);
  pageItem = it;
  sound("select");
  const sys = SYSTEMS[it.system] || {};
  const img = imagesFor(it);
  const hero = img.snap || img.title;
  const scene = sceneSVG(it.id + "|" + it.name, sys.accent ? hexToHue(sys.accent) : 230, hash(it.name + "|" + it.system));
  const shots = img.shots;
  const facts = [];
  if (it.kind === "ext") {
    facts.push(["Console", sys.label], ["Se lance dans", EXT_LAUNCH[it.system]?.name || "une autre app"],
      ["Jouer", it.discId ? `Lance le jeu directement (code ${it.discId})` : "Ouvre la bibliothèque d'iCube"]);
    if (it.fileName) facts.push(["Fichier", it.fileName]);
    if (it.size) facts.push(["Taille", fmtSize(it.size)]);
  } else if (it.kind === "rom") {
    facts.push(["Console", sys.label], ["Parties", it.plays ? `${it.plays} fois · ${ago(it.lastPlayed).replace(/^Joué /, "")}` : "Pas encore"]);
    if (it.hb) facts.push(["Créé par", it.hb.dev || "Inconnu"], ["Licence", it.hb.license]);
    if (it.system === "dos") facts.push(["Lance", it.isBundle ? "Depuis le paquet du jeu" : (it.dosExe || "Pas choisi")]);
    if (it.fileName) facts.push(["Fichier", it.fileName]);
    if (it.size) facts.push(["Taille", fmtSize(it.size)]);
  } else {
    facts.push(["Ouvre", it.kind === "app" ? `l'app ${it.name}` : hostOf(it.url)], ["Onglet", sys.label]);
  }
  const label = it.kind === "rom" || it.kind === "ext" ? "Jouer" : it.kind === "app" ? "Ouvrir l'app" : "Ouvrir";
  gpage.style.setProperty("--accent", sys.accent || "#8f9bff");
  gpage.innerHTML = `
    <div class="gp-hero ${hero ? "shot" : ""}">${hero ? `<img src="${esc(hero)}" alt="">` : scene}<div class="gp-fade"></div></div>
    <button class="gp-back" aria-label="Retour">${I.back}</button>
    <div class="gp-body">
      <div class="gp-head">
        <div class="gp-box">${coverHTML(it)}</div>
        <div class="gp-info"><span class="pill">${esc(sys.short || "")}</span><h2>${esc(it.name)}</h2><p>${esc(sys.label || "")}</p></div>
      </div>
      <div class="gp-actions">
        <button class="btn-play big" data-gp="play">${it.kind === "rom" || it.kind === "ext" ? I.play : I.share}<span>${label}</span></button>
        <button class="btn-round" data-gp="more" aria-label="Options">${I.dots}</button>
      </div>
      ${shots.length ? `<h4>Captures d'écran</h4><div class="gp-shots">${shots.map(u => `<img src="${esc(u)}" alt="" loading="lazy">`).join("")}</div>` : ""}
      ${appOf(it) ? `${appOf(it).download ? `<button class="btn-wide ghost" data-gp="download" style="margin-bottom:10px">Télécharger ${esc(appOf(it).name)}</button>` : ""}
        <button class="btn-wide ghost" data-gp="guide">Comment installer ${esc(appOf(it).name)}</button>` : ""}
      <h4>Infos</h4>
      <dl class="gp-facts">${facts.map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${esc(v)}</dd></div>`).join("")}</dl>
    </div>`;
  gpage.scrollTop = 0;
  gpage.classList.add("open");
}

function closeGame() {
  if (!gpage.classList.contains("open")) return false;
  gpage.classList.remove("open");
  pageItem = null;
  return true;
}

gpage.addEventListener("click", e => {
  const b = e.target.closest("[data-gp], .gp-back");
  if (!b || !pageItem) return;
  if (b.classList.contains("gp-back")) { sound("back"); closeGame(); return; }
  const act = b.dataset.gp, it = pageItem;
  if (act === "play") activate(it);
  if (act === "more") openOptions(it);
  if (act === "guide") openGuide(it.guide || EXT_LAUNCH[it.system]?.guide);
  if (act === "download") window.open(new URL(appOf(it).download, location.href).href, "_blank", "noopener");
});
// Pictures that fail to load just disappear.
gpage.addEventListener("error", e => { if (e.target.tagName === "IMG" && !e.target.closest(".cover")) e.target.remove(); }, true);

function fmtSize(n) {
  return n < 1048576 ? Math.max(1, Math.round(n / 1024)) + " Ko" : (n / 1048576).toFixed(1).replace(".", ",") + " Mo";
}

const player = $("#player"), frame = $("#frame");
let exitArmed = 0;

async function play(game) {
  sound("select");
  game.lastPlayed = Date.now();
  game.plays = (game.plays || 0) + 1;
  await db.put("games", game);
  player.classList.add("open");
  $("#homePill").innerHTML = `${I.back}<span>Accueil</span>`;
  player.classList.remove("pad");
  document.body.classList.add("playing");
  frame.src = (game.system === "dos" ? "dos.html" : "play.html") + "?id=" + encodeURIComponent(game.id);
  stopPad();
}

async function closePlayer() {
  $("#homePill").innerHTML = `<span>Sauvegarde…</span>`;
  let saving = null;
  try { saving = frame.contentWindow.gamehubFlushSaves && frame.contentWindow.gamehubFlushSaves(); } catch {}
  // Wait for the save to finish (PC games save asynchronously), but never more than 4 seconds.
  await Promise.race([Promise.all([saving, new Promise(r => setTimeout(r, 700))]), new Promise(r => setTimeout(r, 4000))]);
  frame.src = "about:blank";
  document.body.classList.remove("playing");
  player.classList.remove("open");
  sound("back");
  refresh();
  startPad();
}

$("#homePill").addEventListener("click", () => {
  if (Date.now() - exitArmed < 2200) { exitArmed = 0; closePlayer(); return; }
  exitArmed = Date.now();
  $("#homePill").innerHTML = `${I.back}<span>Appuie encore pour quitter</span>`;
  setTimeout(() => { if (exitArmed && Date.now() - exitArmed >= 2200) $("#homePill").innerHTML = `${I.back}<span>Accueil</span>`; }, 2300);
});

window.addEventListener("message", e => {
  if (e.origin !== location.origin || !e.data) return;
  if (e.data.type === "gamehub:home") closePlayer();
  if (e.data.type === "gamehub:padmode") player.classList.toggle("pad", !!e.data.on);
});

/** Opens a native app by its URL scheme. If iOS doesn't switch apps, offer the install guide. */
function openApp(it) {
  sound("select");
  let left = false;
  const onHide = () => { if (document.hidden) left = true; };
  document.addEventListener("visibilitychange", onHide);
  window.addEventListener("pagehide", onHide);
  location.href = it.url;
  setTimeout(() => {
    document.removeEventListener("visibilitychange", onHide);
    window.removeEventListener("pagehide", onHide);
    if (left) return;
    openSheet(`<h3>Ouvrir ${esc(it.name)} ?</h3>
      <p class="lead">Si rien ne s'est passé, ${esc(it.name)} n'est pas encore installé sur cet iPhone (ou sa version est trop ancienne). Il n'est pas sur l'App Store : il faut l'installer avec un ordinateur.</p>
      <div class="list">
        ${it.download ? row("download", I.folder, "Télécharger " + esc(it.name), "Le fichier .ipa à installer") : ""}
        ${row("guide", I.book, "Comment installer " + esc(it.name), "Pas à pas")}
        ${row("site", I.link, "Page de téléchargement officielle", esc(it.site.replace(/^https:\/\//, "")))}
        ${row("again", I.play, "Réessayer", "Ouvre " + esc(it.name))}
      </div>`);
    sheet.querySelector('[data-act="guide"]').onclick = () => openGuide(it.guide);
    if (it.download) sheet.querySelector('[data-act="download"]').onclick = () => { window.open(new URL(it.download, location.href).href, "_blank", "noopener"); closeSheet(); };
    sheet.querySelector('[data-act="site"]').onclick = () => { window.open(it.site, "_blank", "noopener"); closeSheet(); };
    sheet.querySelector('[data-act="again"]').onclick = () => { closeSheet(); location.href = it.url; };
  }, 1600);
}

function openLink(it) {
  sound("select");
  it.lastPlayed = Date.now();
  if (!it.builtin) db.put("games", it);
  if (/^https?:/i.test(it.url)) window.open(it.url, "_blank", "noopener");
  else location.href = it.url;
}

/* ------------------------------------------------------------------ sheets */
const sheet = $("#sheet"), scrim = $("#scrim");
let sheetClose = null;

function openSheet(html, onClose) {
  sheet.innerHTML = `<div class="grab"></div>${html}`;
  sheet.scrollTop = 0;
  sheet.classList.add("open");
  scrim.classList.add("open");
  sheetClose = onClose || null;
}
function closeSheet() {
  if (!sheet.classList.contains("open")) return false;
  sheet.classList.remove("open");
  scrim.classList.remove("open");
  const cb = sheetClose; sheetClose = null;
  cb && cb();
  return true;
}
scrim.addEventListener("click", closeSheet);

// swipe down to dismiss
let dragY = null;
sheet.addEventListener("touchstart", e => { dragY = sheet.scrollTop <= 0 ? e.touches[0].clientY : null; }, { passive: true });
sheet.addEventListener("touchmove", e => {
  if (dragY === null) return;
  const dy = e.touches[0].clientY - dragY;
  if (dy > 0) { sheet.style.transition = "none"; sheet.style.transform = `translateY(${dy}px)`; }
}, { passive: true });
sheet.addEventListener("touchend", e => {
  if (dragY === null) return;
  const dy = e.changedTouches[0].clientY - dragY;
  sheet.style.transition = ""; sheet.style.transform = "";
  dragY = null;
  if (dy > 110) closeSheet();
});

const row = (act, icon, title, sub, extra = "") =>
  `<button class="row ${extra}" data-act="${act}"><span class="ic">${icon}</span><span class="tx">${title}${sub ? `<small>${sub}</small>` : ""}</span><span class="chev">${I.chev}</span></button>`;

function openAdd() {
  sound("select");
  openSheet(`
    <h3>Ajouter à ton hub</h3>
    <p class="lead">Les jeux que tu importes restent sur ce téléphone. Utilise seulement des jeux que tu possèdes, ou des jeux gratuits.</p>
    <div class="list">
      ${row("import", I.folder, "Importer des fichiers de jeux", "Game Boy, GBA, DS, N64, PS1, NES, SNES, ou un jeu PC (DOS) en .zip")}
      ${row("gc", I.folder, "Ajouter des jeux GameCube", "Tes fichiers .iso, .rvz… Ils s'ouvriront dans iCube")}
      ${row("shortcut", I.link, "Ajouter un raccourci (app ou site)", "iCube, cloud gaming, un lien ou un raccourci iOS")}
    </div>`);
  sheet.querySelector('[data-act="import"]').onclick = () => { closeSheet(); state.forceGC = 0; $("#filePicker").click(); };
  sheet.querySelector('[data-act="gc"]').onclick = () => { closeSheet(); pickGameCube(); };
  sheet.querySelector('[data-act="shortcut"]').onclick = () => openShortcutForm(TABS.find(t => t.id === state.tab)?.systems?.[0] || "gc");
}

function segHTML(name, options, value) {
  return `<div class="seg" data-seg="${name}">${options.map(([v, l]) => `<button type="button" data-v="${v}" class="${v === value ? "on" : ""}">${esc(l)}</button>`).join("")}</div>`;
}
function wireSegs(root) {
  root.querySelectorAll(".seg").forEach(seg => seg.addEventListener("click", e => {
    const b = e.target.closest("button"); if (!b) return;
    seg.querySelectorAll("button").forEach(x => x.classList.toggle("on", x === b));
    seg.dispatchEvent(new CustomEvent("change", { detail: b.dataset.v }));
  }));
}
const segVal = (root, name) => root.querySelector(`.seg[data-seg="${name}"] .on`)?.dataset.v;

function openShortcutForm(defaultSystem, existing) {
  const sysOptions = Object.entries(SYSTEMS).map(([id, s]) => [id, s.label]);
  let type = "web", value = "";
  if (existing) {
    if (existing.url.startsWith("shortcuts://run-shortcut")) { type = "shortcut"; value = new URL(existing.url).searchParams.get("name") || ""; }
    else if (/^https?:/i.test(existing.url)) { type = "web"; value = existing.url; }
    else { type = "app"; value = existing.url; }
  }
  const hints = {
    web: ["Adresse du site", "https://www.xbox.com/play"],
    app: ["Lien d'app", "ex. dolphinios:// pour iCube"],
    shortcut: ["Nom du raccourci", "ex. Mon raccourci (créé dans l'app Raccourcis)"],
  };
  openSheet(`
    <h3>${existing ? "Modifier le raccourci" : "Nouveau raccourci"}</h3>
    <p class="lead">Une tuile peut ouvrir un site, une autre app avec un lien d'app, ou lancer un raccourci iOS. Un raccourci avec <b>Ouvrir l'app</b> peut lancer n'importe quelle app.</p>
    <div class="field"><label>Nom</label><input id="fName" placeholder="ex. Mario Sunshine" value="${esc(existing?.name || "")}"></div>
    <div class="field"><label>Ouvre</label></div>
    ${segHTML("type", [["web", "Site web"], ["app", "Lien d'app"], ["shortcut", "Raccourci iOS"]], type)}
    <div class="field"><label>Choix rapide</label></div>
    <div class="seg" id="quick">
      <button type="button" data-q="iCube|dolphinios://|gc|app">iCube</button>
      <button type="button" data-q="GeForce NOW|https://play.geforcenow.com|pc">GeForce NOW</button>
      <button type="button" data-q="Xbox Cloud|https://www.xbox.com/play|pc">Xbox Cloud</button>
    </div>
    <p class="lead" id="fHint" style="display:none;margin:-4px 2px 12px">Astuce : dans <b>Safari</b>, ouvre GeForce NOW, va sur la page du jeu, appuie sur la barre d'adresse et copie le lien. Colle-le ici : la tuile ouvrira directement ce jeu. Ensuite, dans <b>⋯</b>, choisis <b>Trouver une jaquette en ligne</b> pour lui mettre une image.</p>
    <div class="field"><label id="fValLbl">${hints[type][0]}</label><input id="fVal" autocapitalize="off" autocorrect="off" spellcheck="false" placeholder="${esc(hints[type][1])}" value="${esc(value)}"></div>
    <div class="field"><label>Afficher dans l'onglet</label></div>
    ${segHTML("system", sysOptions, existing?.system || defaultSystem || "gc")}
    <button class="btn-wide" id="fSave">${existing ? "Enregistrer" : "Ajouter au hub"}</button>`);
  wireSegs(sheet);
  $("#quick").addEventListener("click", e => {
    const b = e.target.closest("button"); if (!b) return;
    const [, url, sysId, kind] = b.dataset.q.split("|");
    const typeBtn = sheet.querySelector(`.seg[data-seg="type"] button[data-v="${kind || (url.startsWith("http") ? "web" : "app")}"]`);
    typeBtn.click();
    $("#fVal").value = url;
    sheet.querySelector(`.seg[data-seg="system"] button[data-v="${sysId}"]`).click();
    $("#fHint").style.display = url.includes("geforcenow") ? "block" : "none";
    if (!$("#fName").value.trim()) { $("#fName").placeholder = "Nom du jeu, ex. Zelda"; $("#fName").focus(); }
  });
  sheet.querySelector('.seg[data-seg="type"]').addEventListener("change", e => {
    $("#fValLbl").textContent = hints[e.detail][0];
    $("#fVal").placeholder = hints[e.detail][1];
  });
  $("#fSave").onclick = async () => {
    const name = $("#fName").value.trim();
    let v = $("#fVal").value.trim();
    const t = segVal(sheet, "type"), system = segVal(sheet, "system");
    if (!name || !v) { toast("Ajoute un nom et ce que la tuile ouvre"); return; }
    let url = v;
    if (t === "shortcut") url = "shortcuts://run-shortcut?name=" + encodeURIComponent(v);
    else if (t === "web" && !/^https?:\/\//i.test(v)) url = "https://" + v;
    const rec = Object.assign(existing || { id: uid(), kind: "link", addedAt: Date.now() }, { name, url, system });
    await db.put("games", rec);
    closeSheet();
    toast(existing ? "Enregistré" : "Raccourci ajouté");
    const tab = TABS.find(x => x.systems && x.systems.includes(system));
    if (!existing && tab && state.tab !== "all") state.tab = tab.id;
    await refresh(rec.id);
  };
}

function formSheet(title, label, value, onSave) {
  openSheet(`<h3>${esc(title)}</h3>
    <div class="field"><label>${esc(label)}</label><input id="fOne" value="${esc(value)}"></div>
    <button class="btn-wide" id="fOneSave">Enregistrer</button>`);
  setTimeout(() => $("#fOne")?.focus(), 350);
  $("#fOneSave").onclick = async () => { const v = $("#fOne").value.trim(); if (!v) return; closeSheet(); await onSave(v); };
}

let coverTarget = null;
function openOptions(it) {
  if (!it || it.kind === "add") return;
  sound("tab");
  if (it.builtin) {
    openSheet(`<h3>${esc(it.name)}</h3><p class="lead">Cette tuile est fournie avec Game Hub.</p>
      <div class="list">${row("hide", I.eye, "Masquer cette tuile", "Tu peux la remettre dans les Réglages")}</div>`);
    sheet.querySelector('[data-act="hide"]').onclick = async () => {
      state.hidden.push(it.id); await setSetting("hidden", state.hidden); closeSheet(); refresh();
    };
    return;
  }
  const sys = SYSTEMS[it.system];
  const rows = [row("rename", I.pencil, "Renommer")];
  if (it.kind === "link") rows.push(row("edit", I.link, "Modifier le raccourci", esc(it.url)));
  rows.push(row("web", I.search, "Trouver une jaquette en ligne", "Ouvre une recherche d'images. Appuie longtemps sur une image, puis Enregistrer dans Photos"));
  rows.push(row("cover", I.image, "Choisir une jaquette dans Photos", "Une jaquette enregistrée, une capture, ce que tu veux"));
  if ((it.kind === "rom" || it.kind === "ext") && hasCatalogue(it.system)) rows.push(row("art", I.wand, "Rechercher la jaquette", "Trouve le jeu d'après son nom"));
  if (state.covers.has(it.id) || it.art) rows.push(row("plain", I.swap, "Utiliser l'illustration générée"));
  if (it.system === "dos" && !it.isBundle) rows.push(row("exe", I.play, "Changer le programme de lancement", esc(it.dosExe || "")));
  if (it.kind === "rom" && it.system !== "dos") rows.push(row("system", I.swap, "Changer de console", sys?.label));
  rows.push(row("delete", I.trash, "Retirer de Game Hub", it.kind === "rom" ? "Supprime le fichier du jeu de ce hub" : it.kind === "ext" ? "Le jeu reste dans iCube" : "", "danger"));
  openSheet(`<h3>${esc(it.name)}</h3><p class="lead">${esc(sys?.label || "")}${it.fileName ? " · " + esc(it.fileName) : ""}${it.size ? " · " + fmtSize(it.size) : ""}</p>
    <div class="list">${rows.join("")}</div>`);
  const on = (act, fn) => { const b = sheet.querySelector(`[data-act="${act}"]`); if (b) b.onclick = fn; };
  on("rename", () => formSheet("Renommer", "Nom", it.name, async v => { it.name = v; it.renamed = true; await db.put("games", it); afterEdit(it); }));
  on("edit", () => openShortcutForm(it.system, it));
  on("exe", async () => {
    const rom = await db.get("roms", it.id);
    const names = rom ? await zipNames(rom.blob).catch(() => []) : [];
    const exe = await pickProgram(names, it.fileName || it.name);
    if (exe) { it.dosExe = exe; await db.put("games", it); toast("Programme de lancement enregistré"); afterEdit(it); }
  });
  on("cover", () => { coverTarget = it; closeSheet(); $("#coverPicker").click(); });
  on("web", () => {
    const what = it.system === "pc" ? "jaquette jeu" : `${sys?.label || ""} jaquette`;
    window.open("https://www.google.com/search?tbm=isch&q=" + encodeURIComponent(`${it.name} ${what}`), "_blank", "noopener");
    closeSheet();
    toast("Enregistre une image, puis choisis « Choisir une jaquette dans Photos »");
  });
  on("art", async () => { closeSheet(); await db.del("covers", it.id); await lookUpArt(it, true); });
  on("plain", async () => { await db.del("covers", it.id); it.art = null; it.artV = ART_VERSION; it.noArt = true; await db.put("games", it); closeSheet(); afterEdit(it); });
  on("system", () => {
    const opts = Object.entries(SYSTEMS).filter(([id, s]) => (!s.app && !s.dos) || id === "gc");
    openSheet(`<h3>Changer de console</h3><p class="lead">Choisis la console de ce jeu.</p>${segHTML("sys", opts.map(([id, s]) => [id, s.label]), it.system)}<button class="btn-wide" id="sysSave">Enregistrer</button>`);
    wireSegs(sheet);
    $("#sysSave").onclick = async () => {
      it.system = segVal(sheet, "sys"); it.art = null; it.artV = 0; it.noArt = false;
      if (it.system === "gc") { it.kind = "ext"; await db.del("roms", it.id); }   // GameCube games run in iCube
      await db.put("games", it); closeSheet(); await lookUpArt(it);
    };
  });
  on("delete", async () => {
    if (!confirm(`Retirer « ${it.name} » ?`)) return;
    await db.del("games", it.id); await db.del("roms", it.id); await db.del("covers", it.id); await db.del("saves", it.id);
    closeSheet(); closeGame(); toast("Jeu retiré"); refresh();
  });
}

$("#wallpaperPicker").addEventListener("change", async e => {
  const f = e.target.files[0]; e.target.value = "";
  if (!f) return;
  await db.put("covers", { id: "__wallpaper", blob: await downscale(f, 1800) });
  heroKey = null;
  toast("Fond d'écran mis à jour");
  refresh();
});

$("#coverPicker").addEventListener("change", async e => {
  const f = e.target.files[0]; e.target.value = "";
  if (!f || !coverTarget) return;
  const blob = await downscale(f, 900);
  await db.put("covers", { id: coverTarget.id, blob });
  toast("Jaquette mise à jour");
  const it = coverTarget; coverTarget = null;
  afterEdit(it);
});

async function downscale(file, max) {
  try {
    const bmp = await createImageBitmap(file);
    const s = Math.min(1, max / Math.max(bmp.width, bmp.height));
    const c = document.createElement("canvas");
    c.width = Math.round(bmp.width * s); c.height = Math.round(bmp.height * s);
    c.getContext("2d").drawImage(bmp, 0, 0, c.width, c.height);
    return await new Promise(r => c.toBlob(b => r(b || file), "image/jpeg", 0.88));
  } catch { return file; }
}

/* ------------------------------------------------------------------ import */
$("#filePicker").addEventListener("change", async e => {
  const files = [...e.target.files]; e.target.value = "";
  if (!files.length) { state.forceGC = 0; return; }
  let added = 0, last = null;
  for (const f of files) {
    const rec = await importFile(f);
    if (rec) { added++; last = rec; }
  }
  if (!added) return;
  state.forceGC = 0;
  toast(state.addedExternal ? "Ajouté ! Mets aussi tes jeux GameCube dans iCube pour y jouer" : added === 1 ? `${last.name} ajouté` : `${added} jeux ajoutés`);
  state.addedExternal = false;
  const tab = TABS.find(t => t.systems && t.systems.includes(last.system));
  if (state.tab !== "all" && tab) state.tab = tab.id;
  await refresh(last.id);
  artQueue();
});

async function importFile(f) {
  const ext = (f.name.split(".").pop() || "").toLowerCase();
  // GameCube discs (~1.4 GB) are only remembered by name: iCube runs them, Game Hub shows them.
  const forced = state.forceGC && Date.now() - state.forceGC < 5 * 60 * 1000;
  if (forced || GC_EXTS.includes(ext) || (ext === "iso" && f.size > 800 * 1048576)) return addGameCube(f);
  // A smaller .iso could be PlayStation or a trimmed GameCube disc: ask.
  if (ext === "iso") {
    const pick = await askSystem(f.name);
    if (!pick) return null;
    if (pick === "gc") return addGameCube(f);
    const id = uid();
    await db.put("roms", { id, blob: f.slice(0, f.size, "application/octet-stream") });
    const rec = { id, kind: "rom", name: prettyName(f.name), system: pick, fileName: f.name, romName: f.name, size: f.size, addedAt: Date.now(), plays: 0 };
    await db.put("games", rec);
    return rec;
  }
  let system = EXT_TO_SYSTEM[ext];
  let romName = f.name;
  let dosExe = null, isBundle = ext === "jsdos";
  if (ext === "zip") {
    const inner = await zipNames(f).catch(() => []);
    for (const n of inner) {
      const s = EXT_TO_SYSTEM[(n.split(".").pop() || "").toLowerCase()];
      if (s && s !== "dos") { system = s; romName = n.split("/").pop(); break; }
    }
    if (!system && inner.some(n => n.startsWith(".jsdos/"))) { system = "dos"; isBundle = true; }
    if (!system && inner.some(n => DOS_PROGRAM.test(n))) {
      dosExe = await pickProgram(inner, f.name);
      if (!dosExe) return null;
      system = "dos";
    }
  }
  if (!system) system = await askSystem(f.name);
  if (!system) return null;
  if (system === "gc") return addGameCube(f);
  const id = uid();
  await db.put("roms", { id, blob: f.slice(0, f.size, "application/octet-stream") });
  const rec = { id, kind: "rom", name: prettyName(romName), system, fileName: f.name, romName, size: f.size, addedAt: Date.now(), plays: 0 };
  if (system === "dos") Object.assign(rec, { dosExe, isBundle, noArt: true, artV: ART_VERSION });
  await db.put("games", rec);
  return rec;
}

/** The next files picked are GameCube games, whatever their name or size. */
function pickGameCube() {
  state.forceGC = Date.now();
  $("#filePicker").click();
}

/** A GameCube entry: Game Hub only keeps the file's name and its disc ID (iCube runs the game). */
async function addGameCube(f) {
  const disc = await readDiscInfo(f);
  state.addedExternal = true;
  // Adding the same file again fills in what's missing (e.g. the disc ID) instead of making a twin.
  const twin = (await db.all("games")).find(g => g.kind === "ext" && g.system === "gc" && g.fileName === f.name && g.size === f.size);
  if (twin) {
    if (disc && !twin.discId) { twin.discId = disc.id; await db.put("games", twin); }
    return twin;
  }
  let name = prettyName(f.name.replace(/\.nkit(?=\.[a-z0-9]+$)/i, ""));
  if (disc?.title && (/^[A-Z0-9]{6}$/.test(name) || name.length < 3)) name = disc.title;   // file named by its code
  const rec = { id: uid(), kind: "ext", system: "gc", name, fileName: f.name, romName: f.name, size: f.size, addedAt: Date.now(), plays: 0 };
  if (disc) rec.discId = disc.id;
  await db.put("games", rec);
  return rec;
}

/**
 * Reads a GameCube or Wii disc's ID (e.g. GMSE01) and title from the start of the file, in every
 * format iCube opens. Only a few kilobytes are read, never the whole disc. Layouts from Dolphin's
 * DiscIO: plain .iso/.gcm (header at 0), WIA/RVZ (raw disc header at 0x58), CISO (data at 0x8000),
 * WBFS (at one HD sector), GCZ (first block, usually zlib).
 */
async function readDiscInfo(f) {
  const bytes = async (from, len) => new Uint8Array(await f.slice(from, from + len).arrayBuffer());
  try {
    const head = await bytes(0, 0x100);
    const tag = String.fromCharCode(...head.subarray(0, 4));
    let disc;
    if (tag === "RVZ\x01" || tag === "WIA\x01") disc = head.subarray(0x58, 0xD8);
    else if (tag === "CISO") disc = await bytes(0x8000, 0x80);
    else if (tag === "WBFS") disc = await bytes(2 ** head[8], 0x80);
    else if (head[0] === 0x01 && head[1] === 0xC0 && head[2] === 0x0B && head[3] === 0xB1) disc = await gczStart(f, head);
    else disc = head;
    if (!disc || disc.length < 0x40) return null;
    const v = new DataView(disc.buffer, disc.byteOffset, disc.byteLength);
    if (v.getUint32(0x1C) !== 0xC2339F3D && v.getUint32(0x18) !== 0x5D1C9EA3) return null;   // GameCube / Wii magic
    const id = String.fromCharCode(...disc.subarray(0, 6));
    if (!/^[A-Z0-9]{6}$/.test(id)) return null;
    const raw = disc.subarray(0x20, Math.min(disc.length, 0x80));
    const end = raw.indexOf(0);
    let title = "";
    try { title = new TextDecoder("shift_jis").decode(raw.subarray(0, end < 0 ? raw.length : end)).trim(); } catch {}
    return { id, title };
  } catch { return null; }
}

/** The first bytes of a .gcz disc: its first block, stored as is or zlib-compressed. */
async function gczStart(f, head) {
  const v = new DataView(head.buffer);
  const blocks = v.getUint32(28, true);
  if (!blocks) return null;
  const FLAG = 1n << 63n;
  const ptr = new DataView(await f.slice(32, 48).arrayBuffer());
  const p0 = ptr.getBigUint64(0, true);
  const p1 = blocks > 1 ? ptr.getBigUint64(8, true) : v.getBigUint64(8, true);
  const base = 32 + 12 * blocks;   // after the header, the block pointers and their hashes
  const start = base + Number(p0 & (FLAG - 1n)), end = base + Number(p1 & (FLAG - 1n));
  const block = f.slice(start, Math.min(end, start + 0x10000));
  if (p0 & FLAG) return new Uint8Array(await block.slice(0, 0x80).arrayBuffer());
  const reader = block.stream().pipeThrough(new DecompressionStream("deflate")).getReader();
  const out = new Uint8Array(0x80);
  let got = 0;
  try {
    while (got < out.length) {
      const { value, done } = await reader.read();
      if (done) break;
      const take = value.subarray(0, out.length - got);
      out.set(take, got); got += take.length;
    }
  } finally { reader.cancel().catch(() => {}); }
  return out.subarray(0, got);
}

/* ---------- PC (DOS) games ---------- */
const DOS_PROGRAM = /\.(exe|com|bat)$/i;
const NOT_THE_GAME = /(^|\/)(setup|install|instal|config|setsound|sound|uninst|readme|order|help|catalog|vendor|patch|dos4gw|cwsdpmi|pkunzip|unzip|lha)[^/]*\.(exe|com|bat)$/i;

/** Guess which program starts the game, then let the player confirm. Resolves to a path inside the zip, or null. */
function pickProgram(names, zipName) {
  const progs = names.filter(n => DOS_PROGRAM.test(n) && !n.startsWith(".jsdos/"));
  const base = zipName.replace(/\.[^.]+$/, "").toLowerCase().replace(/[^a-z0-9]/g, "");
  const score = n => {
    const file = n.split("/").pop().toLowerCase().replace(/\.[^.]+$/, "");
    let sc = 0;
    if (NOT_THE_GAME.test(n)) sc -= 10;
    if (base.includes(file) || file.includes(base.slice(0, 5))) sc += 5;
    if (/\.bat$/i.test(n)) sc += 1;
    sc -= n.split("/").length;          // prefer programs near the top of the zip
    return sc;
  };
  progs.sort((a, b) => score(b) - score(a));
  if (progs.length === 1) return Promise.resolve(progs[0]);
  return new Promise(resolve => {
    let done = false;
    const finish = v => { if (!done) { done = true; resolve(v); } };
    openSheet(`<h3>Quel programme lance le jeu ?</h3>
      <p class="lead">C'est un jeu PC. Choisis le fichier qui le lance. Le premier est notre meilleure idée.</p>
      <div class="list">${progs.slice(0, 12).map((n, i) => row("p" + i, i === 0 ? I.play : I.folder, esc(n.split("/").pop()), (n.includes("/") ? esc(n) + " · " : "") + (i === 0 ? "Le plus probable" : ""))).join("")}</div>`, () => finish(null));
    progs.slice(0, 12).forEach((n, i) => { sheet.querySelector(`[data-act="p${i}"]`).onclick = () => { finish(n); closeSheet(); }; });
  });
}

function askSystem(fileName) {
  return new Promise(resolve => {
    let done = false;
    const finish = v => { if (!done) { done = true; resolve(v); } };
    const opts = Object.entries(SYSTEMS).filter(([id, s]) => (!s.app && !s.dos) || id === "gc");
    openSheet(`<h3>Quelle console ?</h3><p class="lead">Impossible de savoir à quelle console correspond <b>${esc(fileName)}</b>.</p>
      <div class="list">${opts.map(([id, s]) => row("s-" + id, `<span style="width:10px;height:10px;border-radius:50%;background:${s.accent}"></span>`, s.label)).join("")}
      ${row("skip", I.trash, "Ignorer ce fichier")}</div>`, () => finish(null));
    for (const [id] of opts) sheet.querySelector(`[data-act="s-${id}"]`).onclick = () => { finish(id); closeSheet(); };
    sheet.querySelector('[data-act="skip"]').onclick = () => { finish(null); closeSheet(); };
  });
}

/** Read file names from a zip's central directory (no decompression needed). */
async function zipNames(file) {
  const tailLen = Math.min(file.size, 65557);
  const tail = new DataView(await file.slice(file.size - tailLen).arrayBuffer());
  let eocd = -1;
  for (let i = tail.byteLength - 22; i >= 0; i--) if (tail.getUint32(i, true) === 0x06054b50) { eocd = i; break; }
  if (eocd < 0) return [];
  const cdSize = tail.getUint32(eocd + 12, true), cdOff = tail.getUint32(eocd + 16, true);
  const cd = new DataView(await file.slice(cdOff, cdOff + cdSize).arrayBuffer());
  const names = [];
  for (let p = 0; p + 46 <= cd.byteLength && cd.getUint32(p, true) === 0x02014b50;) {
    const nl = cd.getUint16(p + 28, true), el = cd.getUint16(p + 30, true), cl = cd.getUint16(p + 32, true);
    names.push(new TextDecoder().decode(new Uint8Array(cd.buffer, cd.byteOffset + p + 46, nl)));
    p += 46 + nl + el + cl;
  }
  return names;
}

/* ------------------------------------------------------------------ box art */
const ART_VERSION = 2;   // bump to re-match every game after improving the matcher

/** Store a match, and use the catalogue's proper title unless the player renamed the game. */
function applyArt(game, art) {
  game.art = art;
  if (art && !game.renamed) game.name = prettyName(art.name);
}

async function lookUpArt(game, announce) {
  try {
    applyArt(game, await matchArt(game));
    game.artV = ART_VERSION;
    game.noArt = false;
    await db.put("games", game);
    if (announce) toast(game.art ? "Jaquette trouvée" : "Pas de jaquette trouvée. Essaie « Trouver une jaquette en ligne »");
    afterEdit(game);
  } catch {
    if (announce) toast("Recherche impossible. Vérifie ta connexion");
  }
}

let artRunning = false;
async function artQueue() {
  if (artRunning || !navigator.onLine) return;
  artRunning = true;
  let changed = false;
  try {
    for (const g of await db.all("games")) {
      if ((g.kind !== "rom" && g.kind !== "ext") || g.noArt || g.artV === ART_VERSION || !hasCatalogue(g.system)) continue;
      try { applyArt(g, await matchArt(g)); } catch { continue; }
      g.artV = ART_VERSION;
      delete g.coverUrl; delete g.coverTried;   // fields from the old matcher
      await db.put("games", g);
      changed = true;
    }
  } finally { artRunning = false; }
  if (changed) refresh();
}

/** Re-render after a game changed, keeping the game page in sync. */
async function afterEdit(it) {
  await refresh(it.id);
  if (pageItem && pageItem.id === it.id) openGame(state.games.find(g => g.id === it.id) || it);
}

/* ------------------------------------------------------------------ guide + settings */
function openGuide(section) {
  sound("select");
  const sec = (id, title, tag, cls, body) =>
    `<details ${section === id ? "open" : ""} data-g="${id}"><summary>${title}<span class="tag ${cls}">${tag}</span></summary><div class="body">${body}</div></details>`;
  openSheet(`<div class="guide">
    <h3>Guide</h3><p class="lead">Ce qui marche sur iPhone, et comment l'installer.</p>
    ${sec("install", "Mettre Game Hub sur l'écran d'accueil", "FACILE", "ok", `
      <ol><li>Ouvre cette page dans <b>Safari</b>.</li><li>Appuie sur <b>Partager</b>, puis <b>Sur l'écran d'accueil</b>, puis <b>Ajouter</b>.</li><li>Ouvre Game Hub depuis la nouvelle icône : plein écran, sans barre Safari.</li></ol>
      Tes jeux et sauvegardes sont gardés dans l'app. Attention : si tu supprimes l'icône, iOS efface aussi son contenu. Garde une copie de tes fichiers dans l'app Fichiers.`)}
    ${sec("retro", "Ajouter et jouer", "MARCHE ICI", "ok", `
      <ul><li>Appuie sur <b>+</b>, puis <b>Importer des fichiers de jeux</b>, et choisis tes fichiers dans l'app Fichiers.</li>
      <li><b>Consoles :</b> Game Boy, Game Boy Color, GBA, DS, N64, PlayStation 1, NES, SNES, et vieux jeux PC (DOS).</li>
      <li><b>Images :</b> la jaquette, l'écran titre et des captures s'affichent tout seuls pour la plupart des jeux, d'après leur nom. Sinon, ouvre le jeu, appuie sur <b>⋯</b>, puis <b>Trouver une jaquette en ligne</b> ou <b>Choisir une jaquette dans Photos</b>.</li>
      <li><b>Sauvegardes</b> automatiques. Le menu de l'émulateur (en haut à droite pendant le jeu) a aussi des <b>sauvegardes rapides</b>.</li>
      <li><b>PlayStation :</b> un fichier <code>.chd</code> ou <code>.pbp</code>, ou un <code>.zip</code> avec le <code>.bin</code> et le <code>.cue</code>. Pas besoin de BIOS pour la plupart des jeux.</li>
      <li><b>DS, N64 et PlayStation</b> sont plus lourds, mais les iPhone récents les font bien tourner.</li></ul>`)}
    ${sec("pad", "Jouer à la manette", "PRATIQUE", "ok", `
      Connecte une manette Xbox, PlayStation ou MFi dans <b>Réglages → Bluetooth</b> de l'iPhone. Ensuite tout se fait à la manette :
      <ul><li><b>Croix</b> : se déplacer partout · <b>A</b> : choisir · <b>B</b> : retour</li>
      <li><b>X</b> : options du jeu · <b>Y</b> : bibliothèque · <b>L / R</b> : changer d'onglet</li>
      <li><b>Start</b> : réglages · <b>Select</b> : guide</li>
      <li>En jeu, maintiens <b>Select + Start</b> pour revenir au menu.</li></ul>`)}
    ${sec("dos", "Vieux jeux PC (DOS)", "MARCHE ICI", "ok", `
      Game Hub fait tourner les jeux PC des années 90 (DOS) directement, avec des touches à l'écran.
      <ol><li>Mets le jeu en <b>.zip</b> dans l'app Fichiers.</li>
      <li>Appuie sur <b>+</b>, puis <b>Importer des fichiers de jeux</b>, et choisis le zip.</li>
      <li>Si on te le demande, choisis le programme qui lance le jeu (souvent le nom du jeu, pas SETUP ou INSTALL).</li></ol>
      <ul><li><b>Touches :</b> flèches, Entrée, Échap, Ctrl, Alt, Maj et Espace à l'écran. Touche l'image pour cliquer. Le bouton ⌨︎ ouvre le clavier.</li>
      <li><b>Manette :</b> croix = flèches, A = Entrée, B = Échap, X = Ctrl, Y = Espace.</li>
      <li><b>Gratuits et légaux à chercher :</b> des jeux rendus gratuits par leurs créateurs, comme <b>Tyrian 2000</b>, <b>One Must Fall 2097</b> ou <b>Bio Menace</b>, et les épisodes <b>shareware</b> d'origine (Doom, Wolfenstein 3D, Commander Keen), faits pour être partagés. Télécharge-les seulement sur les pages officielles.</li></ul>`)}
    ${sec("gamecube", "GameCube (iCube)", "AVANCÉ", "hard", `
      Une app web ne peut pas faire tourner la GameCube, donc la tuile <b>iCube</b> de l'onglet GameCube ouvre l'app iCube. Son mode <b>sans JIT</b> évite l'app VPN, mais il est plus lent : certains jeux tournent bien, d'autres non.
      <ol><li>Sur ton Mac, installe <b>Sideloadly</b> (ça marche aussi sur les Mac Intel).</li>
      <li>Télécharge iCube : <a href="${ICUBE_IPA}" target="_blank" rel="noopener">iCube.ipa</a> (bêta 9, 83 Mo, copie du fichier officiel), ou la toute dernière version sur <a href="https://icube-emu.com/downloads/" target="_blank" rel="noopener">icube-emu.com</a>. Ne le prends nulle part ailleurs.</li>
      <li>Branche ton iPhone, ouvre le fichier iCube dans Sideloadly, connecte-toi avec ton identifiant Apple et installe.</li>
      <li>Sur l'iPhone : <b>Réglages → Général → VPN et gestion de l'appareil</b>, fais confiance à ton identifiant. Puis <b>Réglages → Confidentialité et sécurité → Mode développeur</b>, active-le et redémarre.</li>
      <li>Mets tes propres jeux GameCube (copiés depuis tes disques) dans iCube avec l'app Fichiers.</li>
      <li><b>Pour les voir dans Game Hub :</b> appuie sur <b>+</b>, puis <b>Ajouter des jeux GameCube</b>, et choisis les mêmes fichiers (<code>.iso</code>, <code>.rvz</code>…). Game Hub ne copie pas les jeux : il lit juste le code du disque et crée la tuile avec sa jaquette.</li>
      <li>Appuie sur <b>Jouer</b> : iCube s'ouvre et lance ce jeu tout seul. <b>Aucun raccourci à créer.</b> La première fois, iOS peut demander « Ouvrir dans iCube ? » : réponds <b>Ouvrir</b>.</li></ol>
      Si iCube s'ouvre sur sa liste de jeux au lieu du jeu, c'est que ce jeu n'est pas encore dans iCube, ou que sa tuile date d'avant : ajoute à nouveau le même fichier dans Game Hub et la tuile sera mise à jour.<br><br>
      Avec un identifiant Apple gratuit, iCube s'arrête après <b>7 jours</b> : réinstalle-le depuis le Mac avec Sideloadly.`)}
    ${sec("pc", "Jeux PC : toutes les options", "AU CHOIX", "mid", `
      <ul><li><b>GeForce NOW</b> (gratuit) et <b>Xbox Cloud Gaming</b> (Game Pass Ultimate) : les jeux tournent sur des serveurs et arrivent en vidéo. Tuiles dans l'onglet PC. Ouvre-les une fois dans Safari et fais <b>Sur l'écran d'accueil</b> pour le plein écran.</li>
      <li><b>App Store :</b> de vrais jeux PC tournent directement sur les iPhone récents (Resident Evil 4, Death Stranding, Assassin's Creed Mirage, Stardew Valley…).</li>
      <li><b>Steam Link</b> (App Store) diffuse les jeux de ton propre PC en Wi-Fi.</li>
      <li>Le mode PC de GameHub n'existe que sur Android.</li></ul>`)}
    ${sec("legal", "Mario 64, Sunshine, GTA : la façon légale", "À LIRE", "mid", `
      <ul><li><b>Super Mario 64 :</b> copie ta propre cartouche avec un lecteur de cartouches N64, puis importe le fichier ici. Le télécharger sur un site, c'est du piratage.</li>
      <li><b>Super Mario Sunshine</b> (GameCube) : il faut ton propre disque copié avec une Wii modifiée, puis iCube.</li>
      <li>La façon officielle de Nintendo aujourd'hui : une Switch avec le Nintendo Switch Online.</li>
      <li><b>GTA San Andreas :</b> Rockstar le vend sur l'<b>App Store</b>. Il tourne directement sur iPhone, avec la manette. La version Netflix a été retirée en décembre 2025.</li></ul>`)}
    ${sec("safety", "Rester en sécurité", "À LIRE", "mid", `
      <ul><li>Évite les sites « émulateur gratuit » de TikTok qui demandent d'installer un profil, de « vérifier » ou de télécharger un IPA sur un site inconnu.</li>
      <li>Certains sites proposent un IPA « Delta » qui est en fait un exécuteur de scripts Roblox, pas l'émulateur Delta. Le vrai Delta est sur l'App Store.</li>
      <li>Les certificats d'entreprise qui fuitent sont révoqués tout le temps et laissent des inconnus signer du code pour ton téléphone. Tu n'en as besoin pour rien de tout ça.</li>
      <li>Télécharge iCube seulement sur ses pages officielles.</li></ul>`)}
  </div>`);
  const target = section && sheet.querySelector(`[data-g="${section}"]`);
  if (target) setTimeout(() => target.scrollIntoView({ behavior: "smooth", block: "start" }), 400);
}

async function openSettings() {
  sound("select");
  let usage = "";
  try {
    const est = await navigator.storage.estimate();
    usage = `${(est.usage / 1048576).toFixed(0)} Mo utilisés`;
  } catch {}
  const persisted = navigator.storage?.persisted ? await navigator.storage.persisted() : false;
  const hasWall = state.covers.has("__wallpaper");
  const n = state.games.length;
  openSheet(`<h3>Réglages</h3><p class="lead">${n} élément${n > 1 ? "s" : ""} dans ton hub${usage ? " · " + usage : ""}</p>
    <div class="list">
      ${row("wall", I.image, "Fond d'écran", hasWall ? "Ta photo" : "Image d'origine · touche pour changer")}
      <button class="row" data-act="sounds"><span class="ic">${I.sound}</span><span class="tx">Sons du menu</span><span class="toggle ${state.sounds ? "on" : ""}"></span></button>
      ${row("persist", I.shield, persisted ? "Stockage protégé" : "Protéger mes jeux", persisted ? "Le navigateur ne videra pas ta bibliothèque" : "Demande au navigateur de ne pas vider ta bibliothèque")}
      ${state.hidden.length ? row("unhide", I.eye, "Afficher les tuiles masquées", `${state.hidden.length} masquée${state.hidden.length > 1 ? "s" : ""}`) : ""}
      ${row("art", I.wand, "Rechercher toutes les jaquettes", "Relance la recherche d'images pour tous tes jeux")}
      ${row("guide", I.book, "Ouvrir le guide")}
    </div>
    <div class="list">${row("wipe", I.trash, "Tout supprimer", "Retire tous les jeux, jaquettes et raccourcis", "danger")}</div>
    <p class="lead" style="text-align:center;margin-top:6px">Game Hub · émulation par EmulatorJS (GPL-3.0) et js-dos (GPL-2.0) · jaquettes : libretro-thumbnails</p>`);
  const on = (act, fn) => { const b = sheet.querySelector(`[data-act="${act}"]`); if (b) b.onclick = fn; };
  on("wall", openWallpaper);
  on("sounds", async () => { state.sounds = !state.sounds; await setSetting("sounds", state.sounds); sheet.querySelector('[data-act="sounds"] .toggle').classList.toggle("on", state.sounds); sound("tab"); });
  on("persist", async () => { const ok = navigator.storage?.persist ? await navigator.storage.persist() : false; toast(ok ? "Stockage protégé" : "Ajoute d'abord Game Hub à ton écran d'accueil"); closeSheet(); });
  on("unhide", async () => { state.hidden = []; await setSetting("hidden", []); closeSheet(); refresh(); });
  on("guide", () => openGuide());
  on("art", async () => {
    closeSheet();
    const games = (await db.all("games")).filter(g => (g.kind === "rom" || g.kind === "ext") && hasCatalogue(g.system));
    if (!games.length) { toast("Ajoute d'abord des jeux"); return; }
    toast("Recherche des jaquettes…");
    let found = 0, failed = 0;
    for (const g of games) {
      try { applyArt(g, await matchArt(g)); g.artV = ART_VERSION; g.noArt = false; await db.put("games", g); if (g.art) found++; }
      catch { failed++; }
    }
    await refresh();
    toast(failed ? "Connexion impossible pour certains jeux. Réessaie avec du réseau" : `${found} jaquette${found > 1 ? "s" : ""} trouvée${found > 1 ? "s" : ""} sur ${games.length} jeu${games.length > 1 ? "x" : ""}`);
  });
  on("wipe", async () => {
    if (!confirm("Supprimer tous les jeux, jaquettes et raccourcis de Game Hub ?")) return;
    await Promise.all(["games", "roms", "covers", "saves"].map(s => db.clear(s)));
    closeSheet(); toast("Tout a été supprimé"); refresh();
  });
}

/** Background photo: pick one from Photos, or go back to the original image. */
function openWallpaper() {
  sound("select");
  const hasWall = state.covers.has("__wallpaper");
  openSheet(`<h3>Fond d'écran</h3><p class="lead">L'image affichée en grand sur l'accueil quand un jeu n'a pas de capture.</p>
    <div class="list">
      ${row("pick", I.image, "Choisir une photo", "Dans ta photothèque")}
      ${hasWall ? row("reset", I.swap, "Remettre l'image d'origine", "L'illustration Emulation") : ""}
    </div>`);
  sheet.querySelector('[data-act="pick"]').onclick = () => { closeSheet(); $("#wallpaperPicker").click(); };
  const r = sheet.querySelector('[data-act="reset"]');
  if (r) r.onclick = async () => { await db.del("covers", "__wallpaper"); heroKey = null; closeSheet(); toast("Image d'origine remise"); refresh(); };
}

/* ------------------------------------------------------------------ views + dock */
function setView(v) {
  state.view = v;
  $("#library").classList.toggle("open", v === "library");
  document.querySelectorAll(".dock button").forEach(b => b.classList.toggle("on", b.dataset.dock === v));
  if (v === "library") renderLibrary();
}

$("#dock").addEventListener("click", e => {
  const b = e.target.closest("button"); if (!b) return;
  const d = b.dataset.dock;
  if (d === "add") return openAdd();
  if (d === "guide") return openGuide();
  sound("tab");
  setView(d);
});
$("#btnLibrary").addEventListener("click", () => { setView("library"); setTimeout(() => $("#searchInput").focus(), 300); });
$("#btnSettings").addEventListener("click", openSettings);
$("#btnWallpaper").addEventListener("click", openWallpaper);
$("#btnAddTop").addEventListener("click", openAdd);
$("#btnGuideTop").addEventListener("click", () => openGuide());
$("#searchInput").addEventListener("input", renderLibrary);
$("#grid").addEventListener("click", e => {
  const b = e.target.closest(".gitem"); if (!b) return;
  openGame(state.games.find(x => x.id === b.dataset.id));
});
$("#tabs").addEventListener("click", e => { const b = e.target.closest(".tab"); if (b) switchTab(b.dataset.tab); });
carousel.addEventListener("click", e => {
  const t = e.target.closest(".tile"); if (!t) return;
  const i = +t.dataset.i;
  if (i === state.focus) openGame(state.items[i]);
  else scrollToIndex(i);
});
$("#btnPlay").addEventListener("click", () => activate(state.items[state.focus]));
$("#btnMore").addEventListener("click", () => openOptions(state.items[state.focus]));

// long-press a tile for options
let pressTimer = null;
carousel.addEventListener("pointerdown", e => {
  const t = e.target.closest(".tile"); if (!t) return;
  pressTimer = setTimeout(() => { pressTimer = null; const it = state.items[+t.dataset.i]; if (it && it.kind !== "add") openOptions(it); }, 550);
});
["pointerup", "pointercancel", "pointerleave"].forEach(ev => carousel.addEventListener(ev, () => { clearTimeout(pressTimer); pressTimer = null; }));
carousel.addEventListener("scroll", () => { clearTimeout(pressTimer); pressTimer = null; }, { passive: true });
carousel.addEventListener("contextmenu", e => e.preventDefault());

/* ------------------------------------------------------------------ keyboard + controller */
// Everything can be driven with a controller (or arrow keys): the D-pad moves a focus ring
// between buttons on whatever screen is open, A presses, B goes back.
//   A = select · B = back · X = game options · Y = library · L/R = previous/next tab
//   Start = settings · Select = guide · in a game, hold Select + Start to come back.
function back() {
  if (closeSheet()) { sound("back"); return; }
  if (closeGame()) { sound("back"); return; }
  if (state.view !== "home") { sound("back"); setView("home"); }
}

const FOCUSABLE = "button, a[href], input, summary";
let navEl = null;               // focused element; null on the home screen means the carousel
let navSig = null;              // how to find the same button again after a screen re-renders
let lastInput = "touch";

function activeLayer() {
  if (sheet.classList.contains("open")) return sheet;
  if (gpage.classList.contains("open")) return gpage;
  if (state.view === "library") return $("#library");
  return null;
}

function visibleFocusables(root) {
  return [...root.querySelectorAll(FOCUSABLE)].filter(el => {
    if (el.disabled || el.closest(".tile") || el.closest(".hidden")) return false;
    const r = el.getBoundingClientRect();
    return r.width > 0 && r.height > 0 && getComputedStyle(el).visibility !== "hidden";
  });
}

function homeTargets() {
  const els = [...visibleFocusables($("#home")), ...visibleFocusables($("#dock"))];
  const tile = carousel.querySelector(".tile.focus");
  if (tile) els.push(tile);     // the carousel itself is one target
  return els;
}

function setNav(el) {
  document.querySelectorAll(".pad-focus").forEach(x => x.classList.remove("pad-focus"));
  navEl = el && el.classList.contains("tile") ? null : el;
  navSig = null;
  if (navEl) {
    const key = ["slug", "id", "open", "gp", "act", "tab", "dock", "f"].find(k => navEl.dataset[k]);
    if (key) navSig = `.${navEl.classList[0]}[data-${key}="${CSS.escape(navEl.dataset[key])}"]`;
  }
  document.body.classList.toggle("nav-away", !!navEl && !activeLayer());
  if (navEl) {
    navEl.classList.add("pad-focus");
    navEl.scrollIntoView({ block: "nearest", inline: "nearest", behavior: "smooth" });
  }
}

function preferredIn(layer) {
  const pick = sel => visibleFocusables(layer).find(el => el.matches(sel));
  if (layer === gpage) return pick('[data-gp="play"]');
  if (layer === sheet) return pick(".row, .btn-wide, input, .seg button, summary") || visibleFocusables(layer)[0];
  if (layer.id === "library") return pick(".gitem") || visibleFocusables(layer)[0];
  return visibleFocusables(layer)[0];
}

/** Move the focus to the nearest button in a direction. */
function spatial(dir) {
  const layer = activeLayer();
  const items = layer ? visibleFocusables(layer) : homeTargets();
  const from = navEl || (layer ? null : carousel.querySelector(".tile.focus"));
  if (!from) { setNav(layer ? preferredIn(layer) : null); return; }
  // Up from the carousel goes to the selected tab.
  if (!layer && !navEl && dir === "up") { setNav($(".tab.on")); sound("tick"); return; }
  const fr = from.getBoundingClientRect();
  const fx = fr.left + fr.width / 2, fy = fr.top + fr.height / 2;
  let best = null, bestScore = Infinity;
  for (const el of items) {
    if (el === from) continue;
    const r = el.getBoundingClientRect();
    const dx = r.left + r.width / 2 - fx, dy = r.top + r.height / 2 - fy;
    const main = { left: -dx, right: dx, up: -dy, down: dy }[dir];
    const side = dir === "left" || dir === "right" ? Math.abs(dy) : Math.abs(dx);
    if (main <= 4) continue;
    const score = main + side * 2.2;
    if (score < bestScore) { bestScore = score; best = el; }
  }
  if (best) { sound("tick"); setNav(best); }
}

function navMove(dir) {
  lastInput = "pad";
  // On the home screen, left/right with the carousel focused flips through games.
  if (!activeLayer() && !navEl && (dir === "left" || dir === "right")) { move(dir === "left" ? -1 : 1); return; }
  // Inside the tab bar, left/right switches tabs straight away.
  if (navEl && navEl.classList.contains("tab") && (dir === "left" || dir === "right")) {
    cycleTab(dir === "left" ? -1 : 1);
    requestAnimationFrame(() => setNav($(".tab.on")));
    return;
  }
  spatial(dir);
}

function navSelect() {
  lastInput = "pad";
  if (navEl && document.contains(navEl)) {
    if (navEl.tagName === "INPUT") { navEl.focus(); return; }
    navEl.click();
    return;
  }
  if (!activeLayer()) openGame(state.items[state.focus]);
}

/** Keep the focus ring on the screen that's open (sheets, pages and views open and close). */
function syncNav() {
  if (lastInput !== "pad") return;
  const layer = activeLayer();
  if (layer) {
    if (navEl && layer.contains(navEl) && document.contains(navEl)) return;
    const again = navSig && layer.querySelector(navSig);       // same button after a re-render
    const target = again || preferredIn(layer);
    if (target) setNav(target);
  }
  else if (navEl && (!document.contains(navEl) || !($("#home").contains(navEl) || $("#dock").contains(navEl)))) setNav(null);
}

// Touching the screen hides the focus ring.
document.addEventListener("pointerdown", () => { if (lastInput === "pad") { lastInput = "touch"; setNav(null); document.body.classList.remove("nav-away"); } }, true);

document.addEventListener("keydown", e => {
  if (player.classList.contains("open")) return;
  if (e.target.tagName === "INPUT") { if (e.key === "Escape" || e.key === "Enter") e.target.blur(); return; }
  const dirs = { ArrowLeft: "left", ArrowRight: "right", ArrowUp: "up", ArrowDown: "down" };
  if (dirs[e.key]) { e.preventDefault(); navMove(dirs[e.key]); }
  else if (e.key === "Enter" || e.key === " ") { e.preventDefault(); navSelect(); }
  else if (e.key === "Escape" || e.key === "Backspace") { e.preventDefault(); lastInput = "pad"; back(); }
  else if (e.key === "]" || e.key === "e") cycleTab(1);
  else if (e.key === "[" || e.key === "q") cycleTab(-1);
  requestAnimationFrame(syncNav);
});

let padRaf = 0;
const pad = { prev: [], held: {}, next: {} };
function padLoop() {
  const p = navigator.getGamepads ? [...navigator.getGamepads()].find(Boolean) : null;
  if (p) {
    document.body.classList.add("has-pad");
    const now = performance.now();
    const btn = i => !!(p.buttons[i] && p.buttons[i].pressed);
    const dirs = {
      left: btn(14) || p.axes[0] < -0.55, right: btn(15) || p.axes[0] > 0.55,
      up: btn(12) || p.axes[1] < -0.55, down: btn(13) || p.axes[1] > 0.55,
    };
    for (const [dir, on] of Object.entries(dirs)) {
      if (on) {
        if (!pad.held[dir]) { pad.held[dir] = true; pad.next[dir] = now + 360; navMove(dir); }
        else if (now > pad.next[dir]) { pad.next[dir] = now + 130; navMove(dir); }
      } else pad.held[dir] = false;
    }
    const pressed = i => btn(i) && !pad.prev[i];
    if (pressed(0)) navSelect();
    if (pressed(1)) { lastInput = "pad"; back(); }
    if (pressed(2)) { lastInput = "pad"; const it = pageItem || (!activeLayer() && state.items[state.focus]); if (it && it.kind !== "add") openOptions(it); }
    if (pressed(3)) { lastInput = "pad"; closeSheet(); closeGame(); setView(state.view === "library" ? "home" : "library"); }
    if (pressed(4) && !activeLayer()) cycleTab(-1);
    if (pressed(5) && !activeLayer()) cycleTab(1);
    if (pressed(8)) { lastInput = "pad"; if (!sheet.classList.contains("open")) openGuide(); }
    if (pressed(9)) { lastInput = "pad"; if (!sheet.classList.contains("open")) openSettings(); }
    pad.prev = p.buttons.map(b => b.pressed);
    syncNav();
  }
  padRaf = requestAnimationFrame(padLoop);
}
function startPad() { if (!padRaf) padRaf = requestAnimationFrame(padLoop); }
function stopPad() { cancelAnimationFrame(padRaf); padRaf = 0; }
window.addEventListener("gamepadconnected", () => { toast("Manette connectée · croix pour bouger, A pour choisir, B pour revenir"); lastInput = "pad"; startPad(); });

/* ------------------------------------------------------------------ boot */
async function boot() {
  $("#btnLibrary").innerHTML = I.search;
  $("#btnWallpaper").innerHTML = I.image;
  $("#btnAddTop").innerHTML = I.plus;
  $("#btnGuideTop").innerHTML = I.book;
  $("#btnSettings").innerHTML = I.gear;
  $("#btnMore").innerHTML = I.dots;
  $("#searchIcon").innerHTML = I.search;
  $("#installIcon").innerHTML = I.share;
  const dockIcons = { home: I.home, library: I.grid, add: I.plus, guide: I.book };
  document.querySelectorAll(".dock button").forEach(b => b.innerHTML = dockIcons[b.dataset.dock]);

  state.name = await getSetting("name", "");
  state.sounds = await getSetting("sounds", true);
  state.hidden = await getSetting("hidden", []);
  state.tab = await getSetting("tab", "all");
  if (!TABS.some(t => t.id === state.tab)) state.tab = "all";

  tick();
  setInterval(tick, 15000);
  fitTiles();
  await refresh();
  const splash = $("#splash");
  setTimeout(() => { splash.classList.add("done"); setTimeout(() => splash.remove(), 700); }, Math.max(0, 950 - performance.now()));
  startPad();
  artQueue();

  if (isIOS && !standalone && !(await getSetting("installDismissed", false))) {
    $("#install").classList.remove("hidden");
    $("#installClose").onclick = () => { $("#install").classList.add("hidden"); setSetting("installDismissed", true); };
  }
  if (standalone && navigator.storage?.persist) navigator.storage.persist().catch(() => {});
  if ("serviceWorker" in navigator) navigator.serviceWorker.register("sw.js").catch(() => {});
}

boot().catch(err => { console.error(err); toast("Erreur au chargement de ta bibliothèque"); });
