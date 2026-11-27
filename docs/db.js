// Tiny IndexedDB wrapper + shared system definitions for Game Hub.

export const SYSTEMS = {
  gb:     { label: "Game Boy",         short: "GB",   core: "gb",   exts: ["gb"],         accent: "#9fd356" },
  gbc:    { label: "Game Boy Color",   short: "GBC",  core: "gb",   exts: ["gbc"],        accent: "#c08cff" },
  gba:    { label: "Game Boy Advance", short: "GBA",  core: "gba",  exts: ["gba"],        accent: "#7c8bff" },
  nds:    { label: "Nintendo DS",      short: "DS",   core: "nds",  exts: ["nds"],        accent: "#5ec8ff" },
  n64:    { label: "Nintendo 64",      short: "N64",  core: "n64",  exts: ["n64", "z64", "v64"], accent: "#3ddc97" },
  psx:    { label: "PlayStation",      short: "PS1",  core: "psx",  exts: ["pbp", "chd", "cue", "bin", "iso", "m3u"], accent: "#8aa4ff" },
  nes:    { label: "NES",              short: "NES",  core: "nes",  exts: ["nes"],        accent: "#ff6b6b" },
  snes:   { label: "SNES",             short: "SNES", core: "snes", exts: ["sfc", "smc"], accent: "#b59cff" },
  dos:    { label: "PC (DOS)",         short: "DOS",  dos: true,   exts: ["jsdos"],      accent: "#f5a524" },
  gc:     { label: "GameCube",         short: "GC",   app: true,                         accent: "#a58bff" },
  switch: { label: "Switch",           short: "NSW",  app: true,                         accent: "#ff5a5f" },
  pc:     { label: "PC & Cloud",       short: "PC",   app: true,                         accent: "#2fd4f0" },
};

// The tabs shown at the top of the home screen.
export const TABS = [
  { id: "all",    label: "All",      systems: null,           accent: "#8f9bff" },
  { id: "gameboy",label: "Game Boy", systems: ["gb", "gbc"],  accent: SYSTEMS.gb.accent },
  { id: "gba",    label: "GBA",      systems: ["gba"],        accent: SYSTEMS.gba.accent },
  { id: "ds",     label: "DS",       systems: ["nds"],        accent: SYSTEMS.nds.accent },
  { id: "n64",    label: "N64",      systems: ["n64"],        accent: SYSTEMS.n64.accent },
  { id: "psx",    label: "PS1",      systems: ["psx"],        accent: SYSTEMS.psx.accent },
  { id: "gc",     label: "GameCube", systems: ["gc"],         accent: SYSTEMS.gc.accent },
  { id: "nes",    label: "NES",      systems: ["nes"],        accent: SYSTEMS.nes.accent },
  { id: "snes",   label: "SNES",     systems: ["snes"],       accent: SYSTEMS.snes.accent },
  { id: "switch", label: "Switch",   systems: ["switch"],     accent: SYSTEMS.switch.accent },
  { id: "pc",     label: "PC",       systems: ["dos", "pc"],  accent: SYSTEMS.pc.accent },
];

export const EXT_TO_SYSTEM = {};
for (const [id, s] of Object.entries(SYSTEMS)) for (const e of s.exts || []) EXT_TO_SYSTEM[e] = id;

const DB_NAME = "gamehub";
const DB_VERSION = 2;
let dbPromise;

function open() {
  if (!dbPromise) {
    dbPromise = new Promise((resolve, reject) => {
      const req = indexedDB.open(DB_NAME, DB_VERSION);
      req.onupgradeneeded = () => {
        const db = req.result;
        if (!db.objectStoreNames.contains("games")) db.createObjectStore("games", { keyPath: "id" });
        if (!db.objectStoreNames.contains("roms")) db.createObjectStore("roms", { keyPath: "id" });
        if (!db.objectStoreNames.contains("covers")) db.createObjectStore("covers", { keyPath: "id" });
        if (!db.objectStoreNames.contains("kv")) db.createObjectStore("kv", { keyPath: "k" });
        if (!db.objectStoreNames.contains("saves")) db.createObjectStore("saves", { keyPath: "id" });   // PC (DOS) game saves
      };
      req.onsuccess = () => resolve(req.result);
      req.onerror = () => reject(req.error);
    });
  }
  return dbPromise;
}

function tx(store, mode, fn) {
  return open().then(db => new Promise((resolve, reject) => {
    const t = db.transaction(store, mode);
    const s = t.objectStore(store);
    let result;
    const r = fn(s);
    if (r && "onsuccess" in r) r.onsuccess = () => { result = r.result; };
    t.oncomplete = () => resolve(result);
    t.onerror = () => reject(t.error);
    t.onabort = () => reject(t.error);
  }));
}

export const db = {
  get: (store, key) => tx(store, "readonly", s => s.get(key)),
  all: (store) => tx(store, "readonly", s => s.getAll()),
  put: (store, value) => tx(store, "readwrite", s => s.put(value)),
  del: (store, key) => tx(store, "readwrite", s => s.delete(key)),
  clear: (store) => tx(store, "readwrite", s => s.clear()),
};

export async function getSetting(k, fallback) {
  try { const row = await db.get("kv", k); return row ? row.v : fallback; } catch { return fallback; }
}
export function setSetting(k, v) { return db.put("kv", { k, v }); }

export function uid() {
  if (crypto.randomUUID) return crypto.randomUUID();
  return "g" + Date.now().toString(36) + Math.random().toString(36).slice(2, 10);
}
