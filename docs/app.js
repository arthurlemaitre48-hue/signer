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
  gift: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="8" width="18" height="13" rx="2"/><path d="M12 8v13M3 12h18M12 8c-1.5-3-5-4-5-1.5S10 8 12 8zm0 0c1.5-3 5-4 5-1.5S14 8 12 8z"/></svg>',
  check: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="m5 12 5 5 9-10"/></svg>',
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
  if (!ts) return "Not played yet";
  const s = (Date.now() - ts) / 1000;
  if (s < 60) return "Played just now";
  if (s < 3600) return `Played ${Math.floor(s / 60)} min ago`;
  if (s < 86400) return `Played ${Math.floor(s / 3600)} h ago`;
  if (s < 86400 * 2) return "Played yesterday";
  if (s < 86400 * 30) return `Played ${Math.floor(s / 86400)} days ago`;
  return "Played " + new Date(ts).toLocaleDateString(undefined, { month: "short", day: "numeric" });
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
  { id: "builtin-melonx", kind: "app", builtin: true, system: "switch", name: "MeloNX", url: "melonx://", guide: "switch", site: "https://melonx.org", blurb: "Opens the MeloNX app · Switch games" },
  { id: "builtin-icube", kind: "app", builtin: true, system: "gc", name: "iCube", url: "shortcuts://run-shortcut?name=iCube", guide: "gamecube", site: "https://icube-emu.com", blurb: "Opens iCube · GameCube & Wii (your own games)", viaShortcut: "iCube" },
  { id: "builtin-madeira", kind: "app", builtin: true, system: "pc", name: "Madeira", url: "madeira://", guide: "madeira", site: "https://github.com/willfaust/Madeira", blurb: "Opens the Madeira app · Windows games" },
  { id: "builtin-xcloud", kind: "link", builtin: true, system: "pc", name: "Xbox Cloud Gaming", url: "https://www.xbox.com/play", blurb: "Stream PC & Xbox games · xbox.com/play" },
  { id: "builtin-gfn", kind: "link", builtin: true, system: "pc", name: "GeForce NOW", url: "https://play.geforcenow.com", blurb: "Stream your Steam & Epic games" },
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
  const inTab = it => !tab.systems || tab.systems.includes(it.system);
  const mine = state.games.filter(inTab).sort((a, b) => (b.lastPlayed || 0) - (a.lastPlayed || 0) || (b.addedAt || 0) - (a.addedAt || 0));
  const builtins = BUILTINS.filter(b => inTab(b) && !state.hidden.includes(b.id));
  const appTab = !!tab.systems && tab.systems.every(s => SYSTEMS[s].app);
  const add = { id: "add", kind: "add", system: tab.systems ? tab.systems[0] : null, appTab, name: appTab ? "Add a shortcut" : "Add games" };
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
      <div class="sub">${item.appTab ? "Make a tile for each game. It opens MeloNX, iCube, Madeira or any app" : (item.system === "dos" ? "Import a PC (DOS) game as a .zip from the Files app" : item.system === "psx" ? "Pick a .chd or .pbp file, or a .zip with .bin and .cue" : "Pick your game files from the Files app")}</div></div></div>`;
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
    $("#grid").innerHTML = `<p class="empty-note">${state.games.length ? "No matches." : "Your library is empty.<br>Tap <b>+</b> to add your games."}</p>`;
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
  if (recent.length) html += `<section class="shelf"><h4>Recently played</h4><div class="row-scroll">${recent.map(item).join("")}</div></section>`;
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
  setAccent(it.kind === "add" ? (TABS.find(t => t.id === state.tab)?.accent || "#8f9bff") : colorsFor(it).c);

  let meta, label, icon = I.play;
  if (it.kind === "rom") { meta = ago(it.lastPlayed); label = "Play"; }
  else if (it.kind === "link") { meta = it.blurb || hostOf(it.url); label = "Open"; icon = I.share; }
  else if (it.kind === "app") { meta = it.blurb; label = "Open app"; icon = I.play; }
  else { meta = it.appTab ? "Launch other apps from your hub" : "Your games stay on this phone"; label = it.appTab ? "Add shortcut" : "Add games"; icon = I.plus; }
  const pill = it.kind === "add" ? "NEW" : (sys?.short || "");
  const img = it.kind === "add" ? {} : imagesFor(it);
  setBackdrop(img.snap || img.title || img.box || null);

  const details = $("#details");
  details.classList.remove("fade-swap"); void details.offsetWidth; details.classList.add("fade-swap");
  $("#meta").innerHTML = `<span class="pill">${esc(pill)}</span><span>${esc(meta)}</span>`;
  $("#title").textContent = it.kind === "add" ? (it.appTab ? "Add a shortcut" : "Add your games") : it.name;
  $("#btnPlay").innerHTML = `${icon}<span>${label}</span>`;
  $("#btnMore").style.visibility = it.kind === "add" ? "hidden" : "visible";
}

function hostOf(url) {
  try { const u = new URL(url); return u.protocol.startsWith("http") ? u.host.replace(/^www\./, "") : (u.protocol === "shortcuts:" ? "Runs an iOS Shortcut" : "Opens an app"); } catch { return "Shortcut"; }
}

function gapPx() { return parseFloat(getComputedStyle(carousel).columnGap) || 18; }

let layoutRaf = 0;
function layoutTiles() {
  const tiles = carousel.children;
  if (!tiles.length) return;
  const center = carousel.scrollLeft + carousel.clientWidth / 2;
  const step = tiles[0].offsetWidth + gapPx();
  let best = 0, bestD = Infinity;
  for (let i = 0; i < tiles.length; i++) {
    const t = tiles[i];
    const d = (t.offsetLeft + t.offsetWidth / 2 - center) / step;
    const ad = Math.abs(d);
    t.style.setProperty("--s", (1 - Math.min(ad, 1) * 0.14).toFixed(3));
    t.style.setProperty("--o", (1 - Math.min(ad, 1.3) * 0.42).toFixed(3));
    if (ad < bestD) { bestD = ad; best = i; }
  }
  if (best !== state.focus) setFocus(best);
}
carousel.addEventListener("scroll", () => {
  if (layoutRaf) return;
  layoutRaf = requestAnimationFrame(() => { layoutRaf = 0; layoutTiles(); });
}, { passive: true });
// Size the cover tiles to the space actually available (Safari bars, banners, landscape).
const stage = $(".stage");
let lastTile = 0;
function fitTiles() {
  const h = stage.clientHeight;
  if (!h) return;
  const tile = Math.round(Math.max(120, Math.min(innerWidth * 0.64, 300, h - 50)));
  if (tile === lastTile) return;
  lastTile = tile;
  $("#home").style.setProperty("--tile", tile + "px");
  requestAnimationFrame(() => { scrollToIndex(state.focus, false); layoutTiles(); });
}
new ResizeObserver(fitTiles).observe(stage);
window.addEventListener("resize", () => { fitTiles(); scrollToIndex(state.focus, false); layoutTiles(); });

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
  $("#time").textContent = d.toLocaleTimeString(undefined, { hour: "numeric", minute: "2-digit" }).replace(/\s?[AP]M$/i, "");
  $("#date").textContent = d.toLocaleDateString(undefined, { weekday: "long", month: "short", day: "numeric" });
  const h = d.getHours();
  const part = h < 5 ? "Late night session" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening";
  $("#greeting").innerHTML = state.name ? `${part}, <b>${esc(state.name)}</b>` : part;
}

/* ------------------------------------------------------------------ actions */
/** The main action: play a game, open a link or app, or add games. */
function activate(it) {
  if (!it) return;
  if (it.kind === "rom") return play(it);
  if (it.kind === "link") return openLink(it);
  if (it.kind === "app") return openApp(it);
  if (it.kind === "add") return it.appTab ? openShortcutForm(it.system) : openAdd();
}

/* ------------------------------------------------------------------ home backdrop */
// The focused game's screenshot, blurred behind the home screen.
const backdrops = [...document.querySelectorAll(".backdrop img")];
let backdropUrl = null, backdropFront = 0;
function setBackdrop(url) {
  if (url === backdropUrl) return;
  backdropUrl = url;
  const next = backdrops[1 - backdropFront], cur = backdrops[backdropFront];
  if (!url) { cur.classList.remove("on"); next.classList.remove("on"); return; }
  next.onload = () => { if (backdropUrl !== url) return; next.classList.add("on"); cur.classList.remove("on"); backdropFront = 1 - backdropFront; };
  next.onerror = () => {};
  next.src = url;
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
  if (it.kind === "rom") {
    facts.push(["System", sys.label], ["Played", it.plays ? `${it.plays} time${it.plays === 1 ? "" : "s"} · ${ago(it.lastPlayed).replace(/^Played /, "")}` : "Not yet"]);
    if (it.hb) facts.push(["Made by", it.hb.dev || "Unknown"], ["License", it.hb.license]);
    if (it.system === "dos") facts.push(["Starts", it.isBundle ? "From the game bundle" : (it.dosExe || "Not set")]);
    if (it.fileName) facts.push(["File", it.fileName]);
    if (it.size) facts.push(["Size", fmtSize(it.size)]);
  } else {
    facts.push(["Opens", it.kind === "app" ? `the ${it.name} app` : hostOf(it.url)], ["Section", sys.label]);
  }
  const label = it.kind === "rom" ? "Play" : it.kind === "app" ? "Open app" : "Open";
  gpage.style.setProperty("--accent", sys.accent || "#8f9bff");
  gpage.innerHTML = `
    <div class="gp-hero ${hero ? "shot" : ""}">${hero ? `<img src="${esc(hero)}" alt="">` : scene}<div class="gp-fade"></div></div>
    <button class="gp-back" aria-label="Back">${I.back}</button>
    <div class="gp-body">
      <div class="gp-head">
        <div class="gp-box">${coverHTML(it)}</div>
        <div class="gp-info"><span class="pill">${esc(sys.short || "")}</span><h2>${esc(it.name)}</h2><p>${esc(sys.label || "")}</p></div>
      </div>
      <div class="gp-actions">
        <button class="btn-play big" data-gp="play">${it.kind === "rom" ? I.play : I.share}<span>${label}</span></button>
        <button class="btn-round" data-gp="more" aria-label="Options">${I.dots}</button>
      </div>
      ${shots.length ? `<h4>Screenshots</h4><div class="gp-shots">${shots.map(u => `<img src="${esc(u)}" alt="" loading="lazy">`).join("")}</div>` : ""}
      ${it.kind === "app" ? `<button class="btn-wide ghost" data-gp="guide">How to install ${esc(it.name)}</button>` : ""}
      <h4>Details</h4>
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
  if (act === "guide") openGuide(it.guide);
});
// Pictures that fail to load just disappear.
gpage.addEventListener("error", e => { if (e.target.tagName === "IMG" && !e.target.closest(".cover")) e.target.remove(); }, true);

function fmtSize(n) {
  return n < 1048576 ? Math.max(1, Math.round(n / 1024)) + " KB" : (n / 1048576).toFixed(1) + " MB";
}

const player = $("#player"), frame = $("#frame");
let exitArmed = 0;

async function play(game) {
  sound("select");
  game.lastPlayed = Date.now();
  game.plays = (game.plays || 0) + 1;
  await db.put("games", game);
  player.classList.add("open");
  $("#homePill").innerHTML = `${I.back}<span>Home</span>`;
  frame.src = (game.system === "dos" ? "dos.html" : "play.html") + "?id=" + encodeURIComponent(game.id);
  stopPad();
}

async function closePlayer() {
  $("#homePill").innerHTML = `<span>Saving…</span>`;
  let saving = null;
  try { saving = frame.contentWindow.gamehubFlushSaves && frame.contentWindow.gamehubFlushSaves(); } catch {}
  // Wait for the save to finish (PC games save asynchronously), but never more than 4 seconds.
  await Promise.race([Promise.all([saving, new Promise(r => setTimeout(r, 700))]), new Promise(r => setTimeout(r, 4000))]);
  frame.src = "about:blank";
  player.classList.remove("open");
  sound("back");
  refresh();
  startPad();
}

$("#homePill").addEventListener("click", () => {
  if (Date.now() - exitArmed < 2200) { exitArmed = 0; closePlayer(); return; }
  exitArmed = Date.now();
  $("#homePill").innerHTML = `${I.back}<span>Tap again to exit</span>`;
  setTimeout(() => { if (exitArmed && Date.now() - exitArmed >= 2200) $("#homePill").innerHTML = `${I.back}<span>Home</span>`; }, 2300);
});

window.addEventListener("message", e => {
  if (e.origin !== location.origin || !e.data) return;
  if (e.data.type === "gamehub:home") closePlayer();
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
    openSheet(`<h3>Open ${esc(it.name)}?</h3>
      <p class="lead">${it.viaShortcut
        ? `This tile runs an iOS Shortcut called <b>${esc(it.viaShortcut)}</b>. Make it once: open the <b>Shortcuts</b> app, tap <b>+</b>, add <b>Open App</b>, pick ${esc(it.name)}, and name the shortcut <b>${esc(it.viaShortcut)}</b>. ${esc(it.name)} itself isn't on the App Store, so it has to be installed with a computer first.`
        : `If nothing happened, ${esc(it.name)} isn't installed on this iPhone yet. It isn't on the App Store, so it has to be sideloaded and needs JIT.`}</p>
      <div class="list">
        ${row("guide", I.book, "How to install " + esc(it.name), "Step by step")}
        ${row("site", I.link, "Official download page", esc(it.site.replace(/^https:\/\//, "")))}
        ${row("again", I.play, "Try again", "Opens " + esc(it.url))}
      </div>`);
    sheet.querySelector('[data-act="guide"]').onclick = () => openGuide(it.guide);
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
    <h3>Add to your hub</h3>
    <p class="lead">Games you import stay on this phone. Only use games you own or free homebrew.</p>
    <div class="list">
      ${row("import", I.folder, "Import game files", "Game Boy, GBA, DS, N64, PS1, NES, SNES, or a PC (DOS) game in a .zip")}
      ${row("free", I.gift, "Get free games", "Legal fan-made Game Boy games, one tap")}
      ${row("shortcut", I.link, "Add an app or website shortcut", "Delta, MeloNX, cloud gaming, any link or iOS Shortcut")}
    </div>`);
  sheet.querySelector('[data-act="import"]').onclick = () => { closeSheet(); $("#filePicker").click(); };
  sheet.querySelector('[data-act="free"]').onclick = () => { closeSheet(); setView("free"); };
  sheet.querySelector('[data-act="shortcut"]').onclick = () => openShortcutForm(TABS.find(t => t.id === state.tab)?.systems?.[0] || "switch");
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
    web: ["Website address", "https://www.xbox.com/play"],
    app: ["App link", "melonx://  ·  madeira://  ·  or a Delta game link"],
    shortcut: ["Shortcut name", "e.g. MeloNX (made in the Shortcuts app)"],
  };
  openSheet(`
    <h3>${existing ? "Edit shortcut" : "New shortcut"}</h3>
    <p class="lead">Tiles can open a website, jump into another app with an app link, or run an iOS Shortcut. A Shortcut with <b>Open App</b> can launch any app, MeloNX included.</p>
    <div class="field"><label>Name</label><input id="fName" placeholder="Zelda: Tears (MeloNX)" value="${esc(existing?.name || "")}"></div>
    <div class="field"><label>Opens</label></div>
    ${segHTML("type", [["web", "Website"], ["app", "App link"], ["shortcut", "iOS Shortcut"]], type)}
    <div class="field"><label>Quick pick</label></div>
    <div class="seg" id="quick">
      <button type="button" data-q="MeloNX|melonx://|switch">MeloNX</button>
      <button type="button" data-q="Madeira|madeira://|pc">Madeira</button>
      <button type="button" data-q="iCube|iCube|gc|shortcut">iCube</button>
      <button type="button" data-q="Xbox Cloud|https://www.xbox.com/play|pc">Xbox Cloud</button>
    </div>
    <div class="field"><label id="fValLbl">${hints[type][0]}</label><input id="fVal" autocapitalize="off" autocorrect="off" spellcheck="false" placeholder="${esc(hints[type][1])}" value="${esc(value)}"></div>
    <div class="field"><label>Show it under</label></div>
    ${segHTML("system", sysOptions, existing?.system || defaultSystem || "switch")}
    <button class="btn-wide" id="fSave">${existing ? "Save" : "Add to hub"}</button>`);
  wireSegs(sheet);
  $("#quick").addEventListener("click", e => {
    const b = e.target.closest("button"); if (!b) return;
    const [, url, sysId, kind] = b.dataset.q.split("|");
    const typeBtn = sheet.querySelector(`.seg[data-seg="type"] button[data-v="${kind || (url.startsWith("http") ? "web" : "app")}"]`);
    typeBtn.click();
    $("#fVal").value = url;
    sheet.querySelector(`.seg[data-seg="system"] button[data-v="${sysId}"]`).click();
    if (!$("#fName").value.trim()) { $("#fName").placeholder = "Game name, e.g. Zelda"; $("#fName").focus(); }
  });
  sheet.querySelector('.seg[data-seg="type"]').addEventListener("change", e => {
    $("#fValLbl").textContent = hints[e.detail][0];
    $("#fVal").placeholder = hints[e.detail][1];
  });
  $("#fSave").onclick = async () => {
    const name = $("#fName").value.trim();
    let v = $("#fVal").value.trim();
    const t = segVal(sheet, "type"), system = segVal(sheet, "system");
    if (!name || !v) { toast("Add a name and where it opens"); return; }
    let url = v;
    if (t === "shortcut") url = "shortcuts://run-shortcut?name=" + encodeURIComponent(v);
    else if (t === "web" && !/^https?:\/\//i.test(v)) url = "https://" + v;
    const rec = Object.assign(existing || { id: uid(), kind: "link", addedAt: Date.now() }, { name, url, system });
    await db.put("games", rec);
    closeSheet();
    toast(existing ? "Saved" : "Shortcut added");
    const tab = TABS.find(x => x.systems && x.systems.includes(system));
    if (!existing && tab && state.tab !== "all") state.tab = tab.id;
    await refresh(rec.id);
  };
}

function formSheet(title, label, value, onSave) {
  openSheet(`<h3>${esc(title)}</h3>
    <div class="field"><label>${esc(label)}</label><input id="fOne" value="${esc(value)}"></div>
    <button class="btn-wide" id="fOneSave">Save</button>`);
  setTimeout(() => $("#fOne")?.focus(), 350);
  $("#fOneSave").onclick = async () => { const v = $("#fOne").value.trim(); if (!v) return; closeSheet(); await onSave(v); };
}

let coverTarget = null;
function openOptions(it) {
  if (!it || it.kind === "add") return;
  sound("tab");
  if (it.builtin) {
    openSheet(`<h3>${esc(it.name)}</h3><p class="lead">This tile comes with Game Hub.</p>
      <div class="list">${row("hide", I.eye, "Hide this tile", "Bring it back from Settings")}</div>`);
    sheet.querySelector('[data-act="hide"]').onclick = async () => {
      state.hidden.push(it.id); await setSetting("hidden", state.hidden); closeSheet(); refresh();
    };
    return;
  }
  const sys = SYSTEMS[it.system];
  const rows = [row("rename", I.pencil, "Rename")];
  if (it.kind === "link") rows.push(row("edit", I.link, "Edit shortcut", esc(it.url)));
  rows.push(row("web", I.search, "Find a cover online", "Opens an image search. Long-press one, then Save to Photos"));
  rows.push(row("cover", I.image, "Choose cover from Photos", "Box art you saved, screenshots, anything"));
  if (it.kind === "rom" && hasCatalogue(it.system)) rows.push(row("art", I.wand, "Find box art again", "Matches the game by its name"));
  if (state.covers.has(it.id) || it.art) rows.push(row("plain", I.swap, "Use the generated artwork"));
  if (it.system === "dos" && !it.isBundle) rows.push(row("exe", I.play, "Change startup program", esc(it.dosExe || "")));
  if (it.kind === "rom" && it.system !== "dos") rows.push(row("system", I.swap, "Change system", sys?.label));
  rows.push(row("delete", I.trash, "Remove from Game Hub", it.kind === "rom" ? "Deletes the game file from this hub" : "", "danger"));
  openSheet(`<h3>${esc(it.name)}</h3><p class="lead">${esc(sys?.label || "")}${it.fileName ? " · " + esc(it.fileName) : ""}${it.size ? " · " + fmtSize(it.size) : ""}</p>
    <div class="list">${rows.join("")}</div>`);
  const on = (act, fn) => { const b = sheet.querySelector(`[data-act="${act}"]`); if (b) b.onclick = fn; };
  on("rename", () => formSheet("Rename", "Name", it.name, async v => { it.name = v; it.renamed = true; await db.put("games", it); afterEdit(it); }));
  on("edit", () => openShortcutForm(it.system, it));
  on("exe", async () => {
    const rom = await db.get("roms", it.id);
    const names = rom ? await zipNames(rom.blob).catch(() => []) : [];
    const exe = await pickProgram(names, it.fileName || it.name);
    if (exe) { it.dosExe = exe; await db.put("games", it); toast("Startup program saved"); afterEdit(it); }
  });
  on("cover", () => { coverTarget = it; closeSheet(); $("#coverPicker").click(); });
  on("web", () => {
    const what = it.system === "pc" ? "game cover art" : `${sys?.label || ""} box art`;
    window.open("https://www.google.com/search?tbm=isch&q=" + encodeURIComponent(`${it.name} ${what}`), "_blank", "noopener");
    closeSheet();
    toast("Save an image, then pick “Choose cover from Photos”");
  });
  on("art", async () => { closeSheet(); await db.del("covers", it.id); await lookUpArt(it, true); });
  on("plain", async () => { await db.del("covers", it.id); it.art = null; it.artV = ART_VERSION; it.noArt = true; await db.put("games", it); closeSheet(); afterEdit(it); });
  on("system", () => {
    const opts = Object.entries(SYSTEMS).filter(([, s]) => !s.app && !s.dos);
    openSheet(`<h3>Change system</h3><p class="lead">Pick the console this game is for.</p>${segHTML("sys", opts.map(([id, s]) => [id, s.label]), it.system)}<button class="btn-wide" id="sysSave">Save</button>`);
    wireSegs(sheet);
    $("#sysSave").onclick = async () => { it.system = segVal(sheet, "sys"); it.art = null; it.artV = 0; it.noArt = false; await db.put("games", it); closeSheet(); await lookUpArt(it); };
  });
  on("delete", async () => {
    if (!confirm(`Remove “${it.name}”?`)) return;
    await db.del("games", it.id); await db.del("roms", it.id); await db.del("covers", it.id); await db.del("saves", it.id);
    closeSheet(); closeGame(); toast("Removed"); refresh();
  });
}

$("#coverPicker").addEventListener("change", async e => {
  const f = e.target.files[0]; e.target.value = "";
  if (!f || !coverTarget) return;
  const blob = await downscale(f, 900);
  await db.put("covers", { id: coverTarget.id, blob });
  toast("Cover updated");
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
  if (!files.length) return;
  let added = 0, last = null;
  for (const f of files) {
    const rec = await importFile(f);
    if (rec) { added++; last = rec; }
  }
  if (!added) return;
  toast(added === 1 ? `Added ${last.name}` : `Added ${added} games`);
  const tab = TABS.find(t => t.systems && t.systems.includes(last.system));
  if (state.tab !== "all" && tab) state.tab = tab.id;
  await refresh(last.id);
  artQueue();
});

async function importFile(f) {
  const ext = (f.name.split(".").pop() || "").toLowerCase();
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
  const id = uid();
  await db.put("roms", { id, blob: f.slice(0, f.size, "application/octet-stream") });
  const rec = { id, kind: "rom", name: prettyName(romName), system, fileName: f.name, romName, size: f.size, addedAt: Date.now(), plays: 0 };
  if (system === "dos") Object.assign(rec, { dosExe, isBundle, noArt: true, artV: ART_VERSION });
  await db.put("games", rec);
  return rec;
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
    openSheet(`<h3>Which program starts the game?</h3>
      <p class="lead">This is a PC game. Pick the file that launches it. The first one is our best guess.</p>
      <div class="list">${progs.slice(0, 12).map((n, i) => row("p" + i, i === 0 ? I.play : I.folder, esc(n.split("/").pop()), (n.includes("/") ? esc(n) + " · " : "") + (i === 0 ? "Best guess" : ""))).join("")}</div>`, () => finish(null));
    progs.slice(0, 12).forEach((n, i) => { sheet.querySelector(`[data-act="p${i}"]`).onclick = () => { finish(n); closeSheet(); }; });
  });
}

function askSystem(fileName) {
  return new Promise(resolve => {
    let done = false;
    const finish = v => { if (!done) { done = true; resolve(v); } };
    const opts = Object.entries(SYSTEMS).filter(([, s]) => !s.app && !s.dos);
    openSheet(`<h3>Which console?</h3><p class="lead">We couldn't tell what <b>${esc(fileName)}</b> is for.</p>
      <div class="list">${opts.map(([id, s]) => row("s-" + id, `<span style="width:10px;height:10px;border-radius:50%;background:${s.accent}"></span>`, s.label)).join("")}
      ${row("skip", I.trash, "Skip this file")}</div>`, () => finish(null));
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
    if (announce) toast(game.art ? "Box art found" : "No box art found. Try “Find a cover online”");
    afterEdit(game);
  } catch {
    if (announce) toast("Couldn't look up box art. Check your connection");
  }
}

let artRunning = false;
async function artQueue() {
  if (artRunning || !navigator.onLine) return;
  artRunning = true;
  let changed = false;
  try {
    for (const g of await db.all("games")) {
      if (g.kind !== "rom" || g.noArt || g.artV === ART_VERSION || !hasCatalogue(g.system)) continue;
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
  openSheet(`<div class="guide">
    <h3>Guide</h3><p class="lead">What works on an iPhone, and how to set it up.</p>
    <details ${section === "install" ? "open" : ""} data-g="install"><summary>Put Game Hub on your Home Screen<span class="tag ok">EASY</span></summary><div class="body">
      <ol><li>Open this page in <b>Safari</b>.</li><li>Tap <b>Share</b>, then <b>Add to Home Screen</b>, then <b>Add</b>.</li><li>Open Game Hub from the new icon. It runs full screen, with no browser bars.</li></ol>
      Your games and saves are kept in the Home Screen app. Keep a copy of your game files in the Files app as a backup.</div></details>
    <details ${section === "retro" ? "open" : ""} data-g="retro"><summary>Add and play games<span class="tag ok">WORKS HERE</span></summary><div class="body">
      <ul><li>Tap <b>+</b>, then <b>Import game files</b>, and pick <code>.gb .gbc .gba .nds .nes .sfc .smc</code> or <code>.zip</code> files from the Files app.</li>
      <li><b>Pictures:</b> box art, title screens and screenshots appear automatically for most games, matched by name. If one is missing or wrong, open the game, tap <b>⋯</b>, then <b>Find a cover online</b> or <b>Choose cover from Photos</b>.</li>
      <li><b>Saves</b> happen automatically. The emulator's menu (top right while playing) also has <b>save states</b>.</li>
      <li><b>Controllers:</b> pair an Xbox, PlayStation or MFi controller in iPhone Settings, under Bluetooth. Hold <b>Select + Start</b> in a game to come back to the hub.</li>
      <li><b>DS, N64 and PlayStation</b> games are heavier. Newer iPhones play most of them well.</li>
      <li><b>PlayStation:</b> use a single <code>.chd</code> or <code>.pbp</code> file, or put the <code>.bin</code> and <code>.cue</code> files together in one <code>.zip</code>. No BIOS needed for most games.</li>
      <li><b>Controller:</b> in the menus, the D-pad moves, A selects, B goes back, X opens options, Y opens the library, L/R switch tabs.</li></ul></div></details>
    <details ${section === "gamecube" ? "open" : ""} data-g="gamecube"><summary>GameCube (iCube)<span class="tag hard">ADVANCED</span></summary><div class="body">
      A web app can't run GameCube games, so the <b>iCube</b> tile in the GameCube tab opens the iCube app. iCube has a mode that works <b>without JIT</b>, so no VPN app is needed. It's slower in that mode: some games run well, others don't.
      <ol><li>On your Mac, install <b>Sideloadly</b> (it works on Intel Macs too).</li>
      <li>Download iCube only from its official pages: <a href="https://icube-emu.com" target="_blank" rel="noopener">icube-emu.com</a> or <a href="https://provenance.itch.io/icube" target="_blank" rel="noopener">provenance.itch.io/icube</a>. Copies on other sites can be modified.</li>
      <li>Plug in your iPhone, open the iCube file in Sideloadly, sign in with your Apple ID, and install.</li>
      <li>On the iPhone: <b>Settings → General → VPN &amp; Device Management</b>, trust your Apple ID. Then <b>Settings → Privacy &amp; Security → Developer Mode</b>, turn it on, and restart.</li>
      <li>In the <b>Shortcuts</b> app, tap <b>+</b>, add <b>Open App</b>, pick iCube, and name the shortcut <b>iCube</b>. The Game Hub tile uses it.</li>
      <li>Put your own GameCube game files (dumped from discs you own) in iCube through the Files app.</li></ol>
      With a free Apple ID, iCube stops opening after <b>7 days</b>. Plug the iPhone into the Mac and install it again with Sideloadly.</div></details>
    <details ${section === "big" ? "open" : ""} data-g="big"><summary>PS2, PS3<span class="tag hard">LIMITED</span></summary><div class="body">
      These consoles are far too heavy to run in a web app, so Game Hub can't play them.
      <ul>
      <li><b>PS2:</b> the iPhone options are slow, and most need JIT too.</li>
      <li><b>PS3:</b> there is no PS3 emulator for iPhone.</li></ul></div></details>
    <details ${section === "legal" ? "open" : ""} data-g="legal"><summary>Mario 64, Sunshine, GTA: the legal way<span class="tag mid">READ</span></summary><div class="body">
      <ul><li><b>Super Mario 64:</b> copy your own cartridge with an N64 cartridge reader to get the file, then import it here. Downloading it from a website is piracy.</li>
      <li><b>Super Mario Sunshine</b> (GameCube): you'd need your own disc copied with a modded Wii, and a GameCube emulator, which needs JIT on iPhone.</li>
      <li>Nintendo's own way to play these today is on a Switch, with Nintendo Switch Online.</li>
      <li><b>GTA San Andreas:</b> Rockstar sells it on the <b>App Store</b>. It runs natively on iPhone, with controller support. The Netflix version was removed in December 2025.</li></ul></div></details>
    <details ${section === "free" ? "open" : ""} data-g="free"><summary>Free games to try<span class="tag ok">LEGAL</span></summary><div class="body">
      Only play games you own, or games that are free. These are free and legal:
      <ul><li>Tap the <b>gift icon</b> at the bottom: the <b>Free games</b> shop has 60+ fan-made Game Boy games. Tap <b>Get</b> and they're in your library.</li>
      <li><a href="https://hh.gbdev.io" target="_blank" rel="noopener"><b>Homebrew Hub</b></a> has many more (GB, GBC, GBA, NES). Download one, then import it here.</li>
      <li><a href="https://itch.io/games/free/tag-gameboy" target="_blank" rel="noopener"><b>itch.io</b></a> has free Game Boy games made with GB Studio, and free Windows games for Madeira.</li>
      <li>Your own cartridges can be copied with a USB cartridge reader (for example the GB Operator).</li></ul></div></details>
    <details ${section === "switch" ? "open" : ""} data-g="switch"><summary>Nintendo Switch (MeloNX)<span class="tag hard">ADVANCED</span></summary><div class="body">
      No browser can run Switch games, so the <b>MeloNX</b> tile in the Switch tab opens the MeloNX app. MeloNX is free, but it isn't on the App Store: you sideload it, and it needs <b>JIT</b> to run.
      <ol><li><b>Get MeloNX</b> from its official site, <a href="https://melonx.org" target="_blank" rel="noopener">melonx.org</a>.</li>
      <li><b>Sideload it</b> with your own free Apple ID using SideStore, AltStore or Sideloadly. A computer is needed once.</li>
      <li><b>Turn on the Increased Memory Limit</b> entitlement. MeloNX requires it on every device.</li>
      <li><b>Turn on JIT</b> with StikDebug (plus LocalDevVPN). On iOS 26 with an A15 chip or newer, assign the <code>universal.js</code> script to MeloNX in StikDebug.</li>
      <li><b>Add your files</b> in MeloNX: keys and firmware dumped from your own Switch, and your own game dumps (.nsp/.xci).</li></ol>
      <ul><li>Best on newer iPhones with 8 GB RAM or more (iPhone 15 Pro and newer).</li>
      <li>Apps signed with ESign/KSign enterprise certificates <b>can't get JIT</b>, so MeloNX won't run that way.</li>
      <li>iOS updates have broken JIT before. Check MeloNX and StikDebug news before updating iOS.</li>
      <li><b>A tile per game:</b> tap <b>+</b>, then <b>Add an app or website shortcut</b>, tap the <b>MeloNX</b> quick pick, type the game's name, and set a cover. The tile opens MeloNX, and you pick the game there.</li></ul></div></details>
    <details ${section === "madeira" ? "open" : ""} data-g="madeira"><summary>PC games on iPhone (Madeira)<span class="tag hard">ADVANCED</span></summary><div class="body">
      <b>Madeira</b> runs real Windows PC games on the iPhone itself, with no jailbreak. The <b>Madeira</b> tile in the PC tab opens it. It's an early research project, so some games run well and others don't run at all.
      <ol><li><b>Check your phone:</b> it needs <b>iOS 26 or later</b>, and it's developed on recent Pro iPhones.</li>
      <li><b>Get Madeira</b> only from its official page, <a href="https://github.com/willfaust/Madeira/releases" target="_blank" rel="noopener">github.com/willfaust/Madeira</a>. It isn't on the App Store.</li>
      <li><b>Sideload it</b> with your free Apple ID (SideStore, AltStore, Sideloadly or Plume). With a free account the app has to be refreshed every 7 days.</li>
      <li><b>Turn on JIT</b> with StikDebug or Madeira's built-in helper. In the app, JIT and Memory+ should both show green.</li>
      <li><b>Add games:</b> sign in to Steam (or GOG, EA, itch.io, Epic) inside Madeira. For a game you already have, copy its whole folder into <b>Madeira › wine › drive_c</b> with the Files app, then tap <b>+</b> in Madeira and pick its <code>.exe</code>.</li></ol>
      Same rule as MeloNX: enterprise-certificate signers (ESign/KSign) can't give it JIT.</div></details>
    <details ${section === "dos" ? "open" : ""} data-g="dos"><summary>Old PC games (DOS)<span class="tag ok">WORKS HERE</span></summary><div class="body">
      Game Hub runs 1990s PC games (DOS) right in the app, with on-screen controls.
      <ol><li>Get the game as a <b>.zip</b> file and save it in the Files app.</li>
      <li>Tap <b>+</b>, then <b>Import game files</b>, and pick the zip.</li>
      <li>If it asks, choose the program that starts the game (usually the game's name, not SETUP or INSTALL).</li></ol>
      <ul><li><b>Controls:</b> arrows, Enter, Esc, Ctrl, Alt, Shift and Space are on screen. Tap the picture to click. The ⌨︎ button opens the keyboard for typing.</li>
      <li><b>Controller:</b> D-pad moves, A = Enter, B = Esc, X = Ctrl, Y = Space. Hold Select + Start to come back.</li>
      <li><b>Saves</b> are kept automatically when you leave the game.</li>
      <li><b>Free and legal to look for:</b> games whose makers released them for free, like <b>Tyrian 2000</b>, <b>One Must Fall 2097</b> and <b>Bio Menace</b>, and the original <b>shareware episodes</b> of games like Doom, Wolfenstein 3D and Commander Keen, which were made to be shared. Download them only from the makers' official pages.</li>
      <li>Very big games from the late 90s (Windows 95 era) won't run here.</li></ul></div></details>
    <details ${section === "pc" ? "open" : ""} data-g="pc"><summary>PC games: all options<span class="tag mid">CHOOSE</span></summary><div class="body">
      <ul><li><b>Madeira</b> runs Windows games on the phone itself. It's the most powerful option, and the hardest to set up (see above).</li>
      <li><b>Xbox Cloud Gaming</b> (with Game Pass Ultimate) and <b>GeForce NOW</b> (free tier available) stream big games over the internet and run in Safari. Tiles for both are in the PC tab. For full screen, open each once in Safari and use <b>Add to Home Screen</b>.</li>
      <li><b>Steam Link</b> (App Store) streams games from your own PC over Wi-Fi.</li>
      <li>GameHub's PC mode only exists on Android. On iPhone, GameHub is just a controller app.</li></ul></div></details>
    <details ${section === "safety" ? "open" : ""} data-g="safety"><summary>Stay safe<span class="tag mid">READ</span></summary><div class="body">
      <ul><li>Skip TikTok "free emulator" sites that ask you to install a profile, "verify", or download an IPA from a random domain.</li>
      <li>Some sites offer an IPA called "Delta" that is actually a Roblox script executor, not the Delta emulator. Get the real Delta from the App Store.</li>
      <li>Leaked enterprise certificates get revoked all the time and let strangers sign code for your phone. You don't need them for any of this.</li>
      <li>Download MeloNX and Madeira only from their official pages. Mirror and "IPA library" sites can bundle modified apps.</li></ul></div></details>
  </div>`);
  const target = section && sheet.querySelector(`[data-g="${section}"]`);
  if (target) setTimeout(() => target.scrollIntoView({ behavior: "smooth", block: "start" }), 400);
}

async function openSettings() {
  sound("select");
  let usage = "";
  try {
    const est = await navigator.storage.estimate();
    usage = `${(est.usage / 1048576).toFixed(0)} MB used`;
  } catch {}
  const persisted = navigator.storage?.persisted ? await navigator.storage.persisted() : false;
  openSheet(`<h3>Settings</h3><p class="lead">${state.games.length} item${state.games.length === 1 ? "" : "s"} in your hub${usage ? " · " + usage : ""}</p>
    <div class="list">
      ${row("name", I.user, "Your name", state.name || "Shown in the greeting")}
      <button class="row" data-act="sounds"><span class="ic">${I.sound}</span><span class="tx">Menu sounds</span><span class="toggle ${state.sounds ? "on" : ""}"></span></button>
      ${row("persist", I.shield, persisted ? "Storage is protected" : "Protect my games", persisted ? "The browser won't clear your library" : "Asks the browser not to clear your library")}
      ${state.hidden.length ? row("unhide", I.eye, "Show hidden tiles", `${state.hidden.length} hidden`) : ""}
      ${row("guide", I.book, "Open the guide")}
    </div>
    <div class="list">${row("wipe", I.trash, "Delete everything", "Removes all games, covers and shortcuts", "danger")}</div>
    <p class="lead" style="text-align:center;margin-top:6px">Game Hub · emulation by EmulatorJS (GPL-3.0) · box art by libretro-thumbnails</p>`);
  const on = (act, fn) => { const b = sheet.querySelector(`[data-act="${act}"]`); if (b) b.onclick = fn; };
  on("name", () => formSheet("Your name", "Name", state.name, async v => { state.name = v; await setSetting("name", v); tick(); }));
  on("sounds", async () => { state.sounds = !state.sounds; await setSetting("sounds", state.sounds); sheet.querySelector('[data-act="sounds"] .toggle').classList.toggle("on", state.sounds); sound("tab"); });
  on("persist", async () => { const ok = navigator.storage?.persist ? await navigator.storage.persist() : false; toast(ok ? "Storage protected" : "Add Game Hub to your Home Screen first"); closeSheet(); });
  on("unhide", async () => { state.hidden = []; await setSetting("hidden", []); closeSheet(); refresh(); });
  on("guide", () => openGuide());
  on("wipe", async () => {
    if (!confirm("Delete all games, covers and shortcuts from Game Hub?")) return;
    await Promise.all(["games", "roms", "covers", "saves"].map(s => db.clear(s)));
    closeSheet(); toast("Everything deleted"); refresh();
  });
}

/* ------------------------------------------------------------------ views + dock */
function setView(v) {
  state.view = v;
  $("#library").classList.toggle("open", v === "library");
  $("#freeView").classList.toggle("open", v === "free");
  document.querySelectorAll(".dock button").forEach(b => b.classList.toggle("on", b.dataset.dock === v));
  if (v === "library") renderLibrary();
  if (v === "free") renderFree();
}

/* ------------------------------------------------------------------ free games */
// Openly licensed homebrew from the gbdev database (Homebrew Hub). Only names and file names
// are bundled in freegames.json; the games and screenshots download from the database itself.
const FEATURED = ["tobutobugirldeluxe", "ucity", "libbet", "porklike-gb", "shock-lobster", "aevilia", "big2small", "deved_potion-panic", "rebound", "geometrix"];
let freeCat = null, freeFilter = "all";
const busy = new Set();

async function loadFree() {
  if (!freeCat) {
    const r = await fetch("freegames.json");
    if (!r.ok) throw new Error("catalogue " + r.status);
    const d = await r.json();
    freeCat = d.games.map(g => ({ ...g, shotUrls: g.shots.map(f => d.base + g.slug + "/" + encodeURIComponent(f)), romUrl: d.base + g.slug + "/" + encodeURIComponent(g.rom) }));
  }
  return freeCat;
}

const owned = slug => state.games.some(g => g.hb && g.hb.slug === slug);

function getBtn(g) {
  if (owned(g.slug)) return `<button class="get done" data-slug="${esc(g.slug)}">${I.check}<span>In library</span></button>`;
  if (busy.has(g.slug)) return `<button class="get" data-slug="${esc(g.slug)}" disabled><span>Getting…</span></button>`;
  return `<button class="get" data-slug="${esc(g.slug)}"><span>Get</span></button>`;
}

async function renderFree() {
  const list = $("#freeList");
  let cat;
  try { cat = await loadFree(); }
  catch { list.innerHTML = `<p class="empty-note">Couldn't load the free games. Check your connection.</p>`; return; }
  const shown = cat.filter(g => freeFilter === "all" || g.sys === freeFilter);
  const feat = FEATURED.map(sl => shown.find(g => g.slug === sl)).filter(Boolean);
  const rest = shown.filter(g => !feat.includes(g)).sort((a, b) => a.title.localeCompare(b.title));
  const card = g => `
    <div class="fcard">
      <button class="fshot" data-open="${esc(g.slug)}"><img src="${esc(g.shotUrls[0])}" alt="" loading="lazy"></button>
      <div class="finfo"><div class="fname">${esc(g.title)}</div><div class="fdev">${esc(g.dev || "Unknown")} · ${esc(SYSTEMS[g.sys].short)}</div></div>
      ${getBtn(g)}
    </div>`;
  list.innerHTML = (feat.length ? `<h4>Staff picks</h4><div class="fpicks">${feat.map(g => `
    <div class="fpick">
      <button class="fpick-art" data-open="${esc(g.slug)}"><img class="blur" src="${esc(g.shotUrls[0])}" alt=""><img src="${esc(g.shotUrls[0])}" alt="" loading="lazy"></button>
      <div class="fpick-row"><div><div class="fname">${esc(g.title)}</div><div class="fdev">${esc(g.dev || "Unknown")}</div></div>${getBtn(g)}</div>
    </div>`).join("")}</div>` : "") +
    `<h4>All free games <span class="n">${shown.length}</span></h4><div class="fgrid">${rest.map(card).join("")}</div>`;
}

async function getFree(slug) {
  const g = (await loadFree()).find(x => x.slug === slug);
  if (!g || busy.has(slug) || owned(slug)) return;
  busy.add(slug);
  renderFree();
  try {
    const r = await fetch(g.romUrl);
    if (!r.ok) throw new Error("download " + r.status);
    const blob = await r.blob();
    const id = uid();
    await db.put("roms", { id, blob: blob.slice(0, blob.size, "application/octet-stream") });
    await db.put("games", {
      id, kind: "rom", name: g.title, system: g.sys, fileName: g.rom, romName: g.rom, size: blob.size,
      addedAt: Date.now(), plays: 0, renamed: true, noArt: true, artV: ART_VERSION,
      hb: { slug: g.slug, dev: g.dev, license: g.license, shots: g.shotUrls, repo: g.repo },
    });
    sound("select");
    toast(`${g.title} added to your library`);
    await refresh(id);
  } catch {
    toast("Download failed. Check your connection");
  } finally {
    busy.delete(slug);
    if (state.view === "free") renderFree();
  }
}

/** A quick preview of a free game before getting it. */
async function previewFree(slug) {
  const g = (await loadFree()).find(x => x.slug === slug);
  if (!g) return;
  const mine = state.games.find(x => x.hb && x.hb.slug === slug);
  if (mine) { setView("home"); openGame(mine); return; }
  openSheet(`<div class="fprev">${g.shotUrls.map(u => `<img src="${esc(u)}" alt="" loading="lazy">`).join("")}</div>
    <h3>${esc(g.title)}</h3>
    <p class="lead">${esc(g.dev || "Unknown")} · ${esc(SYSTEMS[g.sys].label)} · ${fmtSize(g.size)}${g.tags.length ? " · " + esc(g.tags.join(", ")) : ""}<br>License: ${esc(g.license)}</p>
    <button class="btn-wide" id="prevGet">Get this game</button>`);
  $("#prevGet").onclick = () => { closeSheet(); getFree(slug); };
}

$("#freeFilter").addEventListener("click", e => {
  const b = e.target.closest("button"); if (!b) return;
  freeFilter = b.dataset.f;
  $("#freeFilter").querySelectorAll("button").forEach(x => x.classList.toggle("on", x === b));
  renderFree();
});
$("#freeList").addEventListener("click", e => {
  const get = e.target.closest(".get");
  if (get && !get.disabled) {
    if (get.classList.contains("done")) { const mine = state.games.find(x => x.hb && x.hb.slug === get.dataset.slug); if (mine) { setView("home"); openGame(mine); } }
    else getFree(get.dataset.slug);
    return;
  }
  const open = e.target.closest("[data-open]");
  if (open) previewFree(open.dataset.open);
});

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
//   Start = settings · Select = free games · in a game, hold Select + Start to come back.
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
  if (state.view === "free") return $("#freeView");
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
  if (layer.id === "freeView") return pick(".get");     // null until the list has loaded; retried next frame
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
    if (pressed(8)) { lastInput = "pad"; closeSheet(); closeGame(); setView(state.view === "free" ? "home" : "free"); }
    if (pressed(9)) { lastInput = "pad"; if (!sheet.classList.contains("open")) openSettings(); }
    pad.prev = p.buttons.map(b => b.pressed);
    syncNav();
  }
  padRaf = requestAnimationFrame(padLoop);
}
function startPad() { if (!padRaf) padRaf = requestAnimationFrame(padLoop); }
function stopPad() { cancelAnimationFrame(padRaf); padRaf = 0; }
window.addEventListener("gamepadconnected", () => { toast("Controller connected · D-pad to move, A to select, B to go back"); lastInput = "pad"; startPad(); });

/* ------------------------------------------------------------------ boot */
async function boot() {
  $("#btnLibrary").innerHTML = I.search;
  $("#btnAddTop").innerHTML = I.plus;
  $("#btnGuideTop").innerHTML = I.book;
  $("#btnSettings").innerHTML = I.gear;
  $("#btnMore").innerHTML = I.dots;
  $("#searchIcon").innerHTML = I.search;
  $("#installIcon").innerHTML = I.share;
  const dockIcons = { home: I.home, library: I.grid, add: I.plus, free: I.gift, guide: I.book };
  document.querySelectorAll(".dock button").forEach(b => b.innerHTML = dockIcons[b.dataset.dock]);

  state.name = await getSetting("name", "");
  state.sounds = await getSetting("sounds", true);
  state.hidden = await getSetting("hidden", []);
  state.tab = await getSetting("tab", "all");
  if (!TABS.some(t => t.id === state.tab)) state.tab = "all";

  tick();
  setInterval(tick, 15000);
  await refresh();
  startPad();
  artQueue();

  if (isIOS && !standalone && !(await getSetting("installDismissed", false))) {
    $("#install").classList.remove("hidden");
    $("#installClose").onclick = () => { $("#install").classList.add("hidden"); setSetting("installDismissed", true); };
  }
  if (standalone && navigator.storage?.persist) navigator.storage.persist().catch(() => {});
  if ("serviceWorker" in navigator) navigator.serviceWorker.register("sw.js").catch(() => {});
}

boot().catch(err => { console.error(err); toast("Something went wrong loading your library"); });
