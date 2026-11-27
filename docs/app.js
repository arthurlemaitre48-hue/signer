import { db, SYSTEMS, TABS, EXT_TO_SYSTEM, getSetting, setSetting, uid } from "./db.js";
import { sceneSVG } from "./art.js";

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

/* Simple, original silhouettes used on generated covers. */
const GLYPHS = {
  handheld: '<svg viewBox="0 0 100 140" fill="currentColor"><path fill-rule="evenodd" d="M14 2h72a12 12 0 0 1 12 12v100a24 24 0 0 1-24 24H14A12 12 0 0 1 2 126V14A12 12 0 0 1 14 2zm6 12a6 6 0 0 0-6 6v44a6 6 0 0 0 6 6h60a6 6 0 0 0 6-6V20a6 6 0 0 0-6-6zM20 95h8v-8h8v8h8v8h-8v8h-8v-8h-8zm52-6a6 6 0 1 1 0 12 6 6 0 0 1 0-12zm-14 10a6 6 0 1 1 0 12 6 6 0 0 1 0-12z"/></svg>',
  wide: '<svg viewBox="0 0 160 100" fill="currentColor"><path fill-rule="evenodd" d="M30 4h100c18 0 26 14 26 30v32c0 16-8 30-26 30H30C12 96 4 82 4 66V34C4 18 12 4 30 4zm22 16a6 6 0 0 0-6 6v48a6 6 0 0 0 6 6h56a6 6 0 0 0 6-6V26a6 6 0 0 0-6-6zM16 46h7v-7h7v7h7v7h-7v7h-7v-7h-7zm114-10a6 6 0 1 1 0 12 6 6 0 0 1 0-12zm10 14a6 6 0 1 1 0 12 6 6 0 0 1 0-12z"/></svg>',
  pad: '<svg viewBox="0 0 160 100" fill="currentColor"><path fill-rule="evenodd" d="M40 10h80c22 0 36 18 36 40s-14 40-36 40c-14 0-20-12-30-12H70c-10 0-16 12-30 12C18 90 4 72 4 50s14-40 36-40zM28 44h10V34h10v10h10v10H48v10H38V54H28zm92-12a7 7 0 1 1 0 14 7 7 0 0 1 0-14zm-14 16a7 7 0 1 1 0 14 7 7 0 0 1 0-14zm28 0a7 7 0 1 1 0 14 7 7 0 0 1 0-14zM70 46h8v6h-8zm14 0h8v6h-8z"/></svg>',
  hybrid: '<svg viewBox="0 0 180 100" fill="currentColor"><path fill-rule="evenodd" d="M22 6h18v88H22A18 18 0 0 1 4 76V24A18 18 0 0 1 22 6zm118 0h18a18 18 0 0 1 18 18v52a18 18 0 0 1-18 18h-18zM46 6h88v88H46zm8 10v68h72V16zM22 30a7 7 0 1 1 0 14 7 7 0 0 1 0-14zm136 26a7 7 0 1 1 0 14 7 7 0 0 1 0-14z"/></svg>',
  monitor: '<svg viewBox="0 0 160 130" fill="currentColor"><path fill-rule="evenodd" d="M14 4h132a10 10 0 0 1 10 10v80a10 10 0 0 1-10 10H96l6 16h14v8H44v-8h14l6-16H14A10 10 0 0 1 4 94V14A10 10 0 0 1 14 4zm4 12v74h124V16z"/></svg>',
  dual: '<svg viewBox="0 0 120 150" fill="currentColor"><path fill-rule="evenodd" d="M12 2h96a10 10 0 0 1 10 10v54H2V12A10 10 0 0 1 12 2zm10 10v46h76V12zM2 76h116v62a10 10 0 0 1-10 10H12A10 10 0 0 1 2 138zm28 10v48h60V86zM10 98h6v-6h6v6h6v6h-6v6h-6v-6h-6zm96-6a5 5 0 1 1 0 10 5 5 0 0 1 0-10zm-8 12a5 5 0 1 1 0 10 5 5 0 0 1 0-10z"/></svg>',
  book: '<svg viewBox="0 0 120 120" fill="currentColor"><path fill-rule="evenodd" d="M60 22C46 12 26 10 8 14v86c18-4 38-2 52 8 14-10 34-12 52-8V14c-18-4-38-2-52 8zm-6 10v62c-11-6-24-8-36-7V23c12-1 25 1 36 9zm12 0c11-8 24-10 36-9v64c-12-1-25 1-36 7z"/></svg>',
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
  let n = fileName.replace(/\.[^.]+$/, "").replace(/[_]+/g, " ");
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
  { id: "builtin-switch", kind: "guide", builtin: true, system: "switch", name: "Set up Switch", guide: "switch", blurb: "How to install MeloNX on iPhone" },
  { id: "builtin-madeira", kind: "app", builtin: true, system: "pc", name: "Madeira", url: "madeira://", guide: "madeira", site: "https://github.com/willfaust/Madeira", blurb: "Opens the Madeira app · Windows games" },
  { id: "builtin-xcloud", kind: "link", builtin: true, system: "pc", name: "Xbox Cloud Gaming", url: "https://www.xbox.com/play", blurb: "Stream PC & Xbox games · xbox.com/play" },
  { id: "builtin-gfn", kind: "link", builtin: true, system: "pc", name: "GeForce NOW", url: "https://play.geforcenow.com", blurb: "Stream your Steam & Epic games" },
  { id: "builtin-pcguide", kind: "guide", builtin: true, system: "pc", name: "PC games guide", guide: "pc", blurb: "Madeira, streaming, and what to expect" },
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
  const list = [...mine, ...builtins];
  const appTab = tab.systems && tab.systems.every(s => SYSTEMS[s].app);
  list.push({ id: "add", kind: "add", system: tab.systems ? tab.systems[0] : null, appTab, name: appTab ? "Add a shortcut" : "Add games" });
  return list;
}

/* ------------------------------------------------------------------ covers */
function colorsFor(item) {
  const sys = SYSTEMS[item.system];
  const base = sys ? hexToHue(sys.accent) : 230;
  const h = (base + (hash(item.name) % 56) - 28 + 360) % 360;
  return { g1: `hsl(${h} 74% 60%)`, g2: `hsl(${(h + 38) % 360} 62% 22%)`, c: sys ? sys.accent : "#8f9bff" };
}

function coverHTML(item) {
  const sys = SYSTEMS[item.system] || {};
  if (item.kind === "add") {
    return `<div class="cover"><div><div class="plus">${I.plus}</div><div class="lbl">${esc(item.name)}</div>
      <div class="sub">${item.appTab ? "Make a tile for each game. It opens MeloNX, Madeira or any app" : "Pick .gb .gbc .gba .nds .nes .sfc or .zip files from the Files app"}</div></div></div>`;
  }
  const { g1, g2 } = colorsFor(item);
  const custom = state.covers.get(item.id);
  let imgs = "", cls = "";
  if (custom) { imgs = `<img class="fg" src="${custom}" alt="">`; cls = "art photo"; }
  else if (item.coverUrl) { imgs = `<img class="bg" src="${esc(item.coverUrl)}" alt="" loading="lazy"><img class="fg" src="${esc(item.coverUrl)}" alt="" loading="lazy" data-fallback="1">`; cls = "art"; }
  // Guides keep the simple style; games and shortcuts get a generated scene underneath any box art.
  const art = item.kind === "guide"
    ? `<div class="glyph">${GLYPHS.book}</div>`
    : sceneSVG(item.id + "|" + item.name, sys.accent ? hexToHue(sys.accent) : 230, hash(item.name + "|" + item.system));
  return `<div class="cover ${cls} ${item.kind === "guide" ? "" : "scenic"}" style="--g1:${g1};--g2:${g2}">
    ${art}<div class="shine"></div><div class="scrim"></div>${imgs}
    <span class="sys">${esc(item.kind === "guide" ? "GUIDE" : sys.short || "")}</span>
    <div class="ttl">${esc(item.name)}</div></div>`;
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
  else if (it.kind === "guide") { meta = it.blurb; label = "Read"; icon = I.book; }
  else { meta = it.appTab ? "Launch other apps from your hub" : "Your games stay on this phone"; label = it.appTab ? "Add shortcut" : "Add games"; icon = I.plus; }
  const pill = it.kind === "add" ? "NEW" : it.kind === "guide" ? "GUIDE" : (sys?.short || "");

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
function activate(it) {
  if (!it) return;
  if (it.kind === "rom") return play(it);
  if (it.kind === "link") return openLink(it);
  if (it.kind === "app") return openApp(it);
  if (it.kind === "guide") return openGuide(it.guide);
  if (it.kind === "add") return it.appTab ? openShortcutForm(it.system) : openAdd();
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
  frame.src = "play.html?id=" + encodeURIComponent(game.id);
  stopPad();
}

function closePlayer() {
  try { frame.contentWindow.gamehubFlushSaves && frame.contentWindow.gamehubFlushSaves(); } catch {}
  $("#homePill").innerHTML = `<span>Saving…</span>`;
  setTimeout(() => {
    frame.src = "about:blank";
    player.classList.remove("open");
    sound("back");
    refresh();
    startPad();
  }, 700);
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
      <p class="lead">If nothing happened, ${esc(it.name)} isn't installed on this iPhone yet. It isn't on the App Store, so it has to be sideloaded and needs JIT.</p>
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
      ${row("import", I.folder, "Import game files", "Game Boy, GBC, GBA, DS, NES, SNES · .zip works too")}
      ${row("shortcut", I.link, "Add an app or website shortcut", "Delta, MeloNX, cloud gaming, any link or iOS Shortcut")}
    </div>`);
  sheet.querySelector('[data-act="import"]').onclick = () => { closeSheet(); $("#filePicker").click(); };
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
      <button type="button" data-q="Xbox Cloud|https://www.xbox.com/play|pc">Xbox Cloud</button>
    </div>
    <div class="field"><label id="fValLbl">${hints[type][0]}</label><input id="fVal" autocapitalize="off" autocorrect="off" spellcheck="false" placeholder="${esc(hints[type][1])}" value="${esc(value)}"></div>
    <div class="field"><label>Show it under</label></div>
    ${segHTML("system", sysOptions, existing?.system || defaultSystem || "switch")}
    <button class="btn-wide" id="fSave">${existing ? "Save" : "Add to hub"}</button>`);
  wireSegs(sheet);
  $("#quick").addEventListener("click", e => {
    const b = e.target.closest("button"); if (!b) return;
    const [, url, sysId] = b.dataset.q.split("|");
    const typeBtn = sheet.querySelector(`.seg[data-seg="type"] button[data-v="${url.startsWith("http") ? "web" : "app"}"]`);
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
  if (it.kind === "rom" && sys?.thumbs) rows.push(row("art", I.wand, "Find box art again", "Matches by file name"));
  if (state.covers.has(it.id) || it.coverUrl) rows.push(row("plain", I.swap, "Use the generated cover"));
  if (it.kind === "rom") rows.push(row("system", I.swap, "Change system", sys?.label));
  rows.push(row("delete", I.trash, "Remove from Game Hub", it.kind === "rom" ? "Deletes the game file from this hub" : "", "danger"));
  openSheet(`<h3>${esc(it.name)}</h3><p class="lead">${esc(sys?.label || "")}${it.fileName ? " · " + esc(it.fileName) : ""}${it.size ? " · " + (it.size < 1048576 ? Math.max(1, Math.round(it.size / 1024)) + " KB" : (it.size / 1048576).toFixed(1) + " MB") : ""}</p>
    <div class="list">${rows.join("")}</div>`);
  const on = (act, fn) => { const b = sheet.querySelector(`[data-act="${act}"]`); if (b) b.onclick = fn; };
  on("rename", () => formSheet("Rename", "Name", it.name, async v => { it.name = v; await db.put("games", it); refresh(it.id); }));
  on("edit", () => openShortcutForm(it.system, it));
  on("cover", () => { coverTarget = it; closeSheet(); $("#coverPicker").click(); });
  on("web", () => {
    const what = it.system === "pc" ? "game cover art" : `${sys?.label || ""} box art`;
    window.open("https://www.google.com/search?tbm=isch&q=" + encodeURIComponent(`${it.name} ${what}`), "_blank", "noopener");
    closeSheet();
    toast("Save an image, then pick “Choose cover from Photos”");
  });
  on("art", async () => { closeSheet(); it.coverTried = false; it.coverUrl = null; await db.put("games", it); toast("Looking for box art…"); findArt(it, true); });
  on("plain", async () => { await db.del("covers", it.id); it.coverUrl = null; it.coverTried = true; await db.put("games", it); closeSheet(); refresh(it.id); });
  on("system", () => {
    const opts = Object.entries(SYSTEMS).filter(([, s]) => !s.app);
    openSheet(`<h3>Change system</h3><p class="lead">Pick the console this game is for.</p>${segHTML("sys", opts.map(([id, s]) => [id, s.label]), it.system)}<button class="btn-wide" id="sysSave">Save</button>`);
    wireSegs(sheet);
    $("#sysSave").onclick = async () => { it.system = segVal(sheet, "sys"); it.coverTried = false; it.coverUrl = null; await db.put("games", it); closeSheet(); refresh(it.id); findArt(it); };
  });
  on("delete", async () => {
    if (!confirm(`Remove “${it.name}”?`)) return;
    await db.del("games", it.id); await db.del("roms", it.id); await db.del("covers", it.id);
    closeSheet(); toast("Removed"); refresh();
  });
}

$("#coverPicker").addEventListener("change", async e => {
  const f = e.target.files[0]; e.target.value = "";
  if (!f || !coverTarget) return;
  const blob = await downscale(f, 900);
  await db.put("covers", { id: coverTarget.id, blob });
  toast("Cover updated");
  refresh(coverTarget.id);
  coverTarget = null;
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
  findArtQueue();
});

async function importFile(f) {
  const ext = (f.name.split(".").pop() || "").toLowerCase();
  let system = EXT_TO_SYSTEM[ext];
  let romName = f.name;
  if (ext === "zip") {
    const inner = await zipNames(f).catch(() => []);
    for (const n of inner) {
      const s = EXT_TO_SYSTEM[(n.split(".").pop() || "").toLowerCase()];
      if (s) { system = s; romName = n.split("/").pop(); break; }
    }
  }
  if (!system) system = await askSystem(f.name);
  if (!system) return null;
  const id = uid();
  const data = new Blob([await f.arrayBuffer()], { type: "application/octet-stream" });
  await db.put("roms", { id, blob: data });
  const rec = { id, kind: "rom", name: prettyName(romName), system, fileName: f.name, romName, size: f.size, addedAt: Date.now(), plays: 0 };
  await db.put("games", rec);
  return rec;
}

function askSystem(fileName) {
  return new Promise(resolve => {
    let done = false;
    const finish = v => { if (!done) { done = true; resolve(v); } };
    const opts = Object.entries(SYSTEMS).filter(([, s]) => !s.app);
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
// Covers come from the libretro thumbnail project, matched by No-Intro style file names.
const THUMBS = "https://thumbnails.libretro.com/";
const thumbSafe = s => s.replace(/[&*/:`<>?\\|"]/g, "_");

function artCandidates(game) {
  const sys = SYSTEMS[game.system];
  if (!sys?.thumbs) return [];
  const base = (game.romName || game.fileName || game.name).replace(/\.[^.]+$/, "").trim();
  const names = [base];
  if (!/\(/.test(base)) for (const r of ["(USA)", "(USA, Europe)", "(Europe)", "(World)", "(Japan)", "(USA, Australia)"]) names.push(`${base} ${r}`);
  const dirs = [sys.thumbs];
  if (game.system === "gbc") dirs.push(SYSTEMS.gb.thumbs);
  if (game.system === "gb") dirs.push(SYSTEMS.gbc.thumbs);
  const out = [];
  for (const d of dirs) for (const n of names) out.push(`${THUMBS}${encodeURIComponent(d)}/Named_Boxarts/${encodeURIComponent(thumbSafe(n))}.png`);
  return out;
}

const probe = url => new Promise(res => {
  const img = new Image();
  const t = setTimeout(() => { img.src = ""; res(false); }, 7000);
  img.onload = () => { clearTimeout(t); res(img.naturalWidth > 8); };
  img.onerror = () => { clearTimeout(t); res(false); };
  img.src = url;
});

async function findArt(game, announce) {
  if (!navigator.onLine) { if (announce) toast("You're offline"); return; }
  for (const url of artCandidates(game)) {
    if (await probe(url)) {
      game.coverUrl = url; game.coverTried = true;
      await db.put("games", game);
      if (announce) toast("Box art found");
      refresh();
      return true;
    }
  }
  game.coverTried = true;
  await db.put("games", game);
  if (announce) toast("No box art found. Try “Choose cover from Photos”");
  return false;
}

let artRunning = false;
async function findArtQueue() {
  if (artRunning) return;
  artRunning = true;
  try {
    for (const g of await db.all("games")) {
      if (g.kind === "rom" && !g.coverTried && !g.coverUrl && !state.covers.has(g.id)) await findArt(g);
    }
  } finally { artRunning = false; }
}

/* ------------------------------------------------------------------ guide + settings */
function openGuide(section) {
  sound("select");
  openSheet(`<div class="guide">
    <h3>Guide</h3><p class="lead">What works on an iPhone, and how to set it up.</p>
    <details ${section === "install" ? "open" : ""} data-g="install"><summary>Put Game Hub on your Home Screen<span class="tag ok">EASY</span></summary><div class="body">
      <ol><li>Open this page in <b>Safari</b>.</li><li>Tap <b>Share</b>, then <b>Add to Home Screen</b>, then <b>Add</b>.</li><li>Open Game Hub from the new icon. It runs full screen, with no browser bars.</li></ol>
      Your games and saves are kept in the Home Screen app. Keep a copy of your game files in the Files app as a backup.</div></details>
    <details ${section === "retro" ? "open" : ""} data-g="retro"><summary>Game Boy, GBA, DS, NES, SNES<span class="tag ok">WORKS HERE</span></summary><div class="body">
      <ul><li>Tap <b>+</b>, then <b>Import game files</b>, and pick <code>.gb .gbc .gba .nds .nes .sfc .smc</code> or <code>.zip</code> files from the Files app.</li>
      <li>Only use games you dumped from cartridges you own, or free homebrew games (itch.io has lots).</li>
      <li>In-game saves are stored automatically. The emulator's bottom menu also has <b>save states</b>.</li>
      <li><b>Controllers:</b> pair an Xbox, PlayStation or MFi controller in iPhone Settings, then Bluetooth. It works in the menu and in games. Hold <b>Select + Start</b> to return to the hub.</li>
      <li><b>DS</b> games are heavier: newer iPhones play most of them well. Touch the bottom screen to use the stylus.</li>
      <li><b>Covers:</b> name files the No-Intro way (e.g. <code>Pokemon - Emerald Version (USA, Europe).gba</code>) and the real box art appears automatically. Otherwise every game gets its own generated artwork. To use any image, open a game's <b>⋯</b> menu, tap <b>Find a cover online</b>, save an image, then tap <b>Choose cover from Photos</b>.</li></ul></div></details>
    <details ${section === "apps" ? "open" : ""} data-g="apps"><summary>Use emulator apps from the hub<span class="tag ok">OPTIONAL</span></summary><div class="body">
      Apps like <b>Delta</b> (free on the App Store, covers GB/GBC/GBA/NES/SNES/N64/DS) or <b>Manic EMU</b> (adds 3DS and PSP) can live in your hub too:
      <ol><li>In Delta, share a game and copy its link.</li><li>In Game Hub, tap <b>+</b>, then <b>Add an app or website shortcut</b>, then <b>App link</b>, and paste it.</li></ol>
      For any other app, make a Shortcut in the Shortcuts app with the <b>Open App</b> action, then add it here as an <b>iOS Shortcut</b> tile.</div></details>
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
    await Promise.all(["games", "roms", "covers"].map(s => db.clear(s)));
    closeSheet(); toast("Everything deleted"); refresh();
  });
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
$("#btnAddTop").addEventListener("click", openAdd);
$("#btnGuideTop").addEventListener("click", () => openGuide());
$("#searchInput").addEventListener("input", renderLibrary);
$("#grid").addEventListener("click", e => {
  const b = e.target.closest(".gitem"); if (!b) return;
  const g = state.games.find(x => x.id === b.dataset.id);
  activate(g);
});
$("#tabs").addEventListener("click", e => { const b = e.target.closest(".tab"); if (b) switchTab(b.dataset.tab); });
carousel.addEventListener("click", e => {
  const t = e.target.closest(".tile"); if (!t) return;
  const i = +t.dataset.i;
  if (i === state.focus) activate(state.items[i]);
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
function back() {
  if (closeSheet()) { sound("back"); return; }
  if (state.view !== "home") { sound("back"); setView("home"); }
}

document.addEventListener("keydown", e => {
  if (player.classList.contains("open")) return;
  if (e.target.tagName === "INPUT") { if (e.key === "Escape") e.target.blur(); return; }
  const k = e.key;
  if (k === "ArrowRight") { move(1); e.preventDefault(); }
  else if (k === "ArrowLeft") { move(-1); e.preventDefault(); }
  else if (k === "Enter" || k === " ") { if (!sheet.classList.contains("open")) activate(state.items[state.focus]); e.preventDefault(); }
  else if (k === "Escape" || k === "Backspace") back();
  else if (k === "]" || k === "e") cycleTab(1);
  else if (k === "[" || k === "q") cycleTab(-1);
});

let padRaf = 0;
const pad = { prev: [], held: {}, next: {} };
function padLoop() {
  const pads = navigator.getGamepads ? [...navigator.getGamepads()].filter(Boolean) : [];
  const p = pads[0];
  if (p) {
    document.body.classList.add("has-pad");
    const now = performance.now();
    const btn = i => !!(p.buttons[i] && p.buttons[i].pressed);
    const dirs = { left: btn(14) || p.axes[0] < -0.55, right: btn(15) || p.axes[0] > 0.55 };
    for (const [dir, on] of Object.entries(dirs)) {
      if (on) {
        if (!pad.held[dir]) { pad.held[dir] = true; pad.next[dir] = now + 380; if (!sheet.classList.contains("open")) move(dir === "left" ? -1 : 1); }
        else if (now > pad.next[dir]) { pad.next[dir] = now + 140; if (!sheet.classList.contains("open")) move(dir === "left" ? -1 : 1); }
      } else pad.held[dir] = false;
    }
    const pressed = i => btn(i) && !pad.prev[i];
    if (pressed(0)) { if (!sheet.classList.contains("open")) { if (state.view === "library") setView("home"); activate(state.items[state.focus]); } }
    if (pressed(1)) back();
    if (pressed(2) && !sheet.classList.contains("open")) openOptions(state.items[state.focus]);
    if (pressed(3)) setView(state.view === "library" ? "home" : "library");
    if (pressed(4)) cycleTab(-1);
    if (pressed(5)) cycleTab(1);
    if (pressed(9) && !sheet.classList.contains("open")) openSettings();
    pad.prev = p.buttons.map(b => b.pressed);
  }
  padRaf = requestAnimationFrame(padLoop);
}
function startPad() { if (!padRaf) padRaf = requestAnimationFrame(padLoop); }
function stopPad() { cancelAnimationFrame(padRaf); padRaf = 0; }
window.addEventListener("gamepadconnected", () => { toast("Controller connected"); startPad(); });

/* ------------------------------------------------------------------ boot */
async function boot() {
  $("#btnLibrary").innerHTML = I.search;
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
  await refresh();
  startPad();
  findArtQueue();

  if (isIOS && !standalone && !(await getSetting("installDismissed", false))) {
    $("#install").classList.remove("hidden");
    $("#installClose").onclick = () => { $("#install").classList.add("hidden"); setSetting("installDismissed", true); };
  }
  if (standalone && navigator.storage?.persist) navigator.storage.persist().catch(() => {});
  if ("serviceWorker" in navigator) navigator.serviceWorker.register("sw.js").catch(() => {});
}

boot().catch(err => { console.error(err); toast("Something went wrong loading your library"); });
