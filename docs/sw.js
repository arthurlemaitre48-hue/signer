// Game Hub service worker: makes the hub and the emulator work offline.
const VERSION = "gamehub-v17";
const SHELL = [
  "./", "index.html", "app.css", "app.js", "db.js", "play.html", "manifest.webmanifest",
  "icons/icon-180.png", "icons/icon-192.png", "icons/icon-512.png",
  "emulatorjs/loader.js", "emulatorjs/emulator.min.js", "emulatorjs/emulator.min.css",
  "emulatorjs/compression/extract7z.js", "emulatorjs/compression/extractzip.js",
  // Default (WebGL1) cores, so every system works offline right after install.
  ...["gambatte", "mgba", "fceumm", "snes9x"].flatMap(c => [`emulatorjs/cores/reports/${c}.json`, `emulatorjs/cores/${c}-legacy-wasm.data`]),
  "emulatorjs/cores/reports/melonds.json", "emulatorjs/cores/melonds-wasm.data",   // DS defaults to WebGL2
  "art.js", "boxart.js", "dos.html", "img/fond.webp",
  "dos/emulators.js", "dos/wdosbox.js", "dos/wdosbox.wasm", "dos/wlibzip.js", "dos/wlibzip.wasm",
];

self.addEventListener("install", e => {
  e.waitUntil(caches.open(VERSION).then(c => c.addAll(SHELL)).then(() => self.skipWaiting()));
});

self.addEventListener("activate", e => {
  e.waitUntil(caches.keys()
    .then(keys => Promise.all(keys.filter(k => k !== VERSION && k !== "gamehub-art").map(k => caches.delete(k))))
    .then(() => self.clients.claim()));
});

self.addEventListener("fetch", e => {
  const req = e.request;
  if (req.method !== "GET") return;
  const url = new URL(req.url);

  // Box art and screenshots: cache forever once seen.
  const pictures = url.hostname === "raw.githubusercontent.com" &&
    (url.pathname.startsWith("/libretro-thumbnails/") || (url.pathname.startsWith("/gbdev/database/") && /\.(png|jpe?g|gif|webp)$/i.test(url.pathname)));
  if (pictures) {
    e.respondWith(caches.open("gamehub-art").then(async c => {
      const hit = await c.match(req);
      if (hit) return hit;
      const res = await fetch(req);
      if (res.ok) c.put(req, res.clone());
      return res;
    }));
    return;
  }
  if (url.origin !== self.location.origin) return;
  if (url.pathname.includes("/apps/")) return;   // app downloads (big .ipa files) are never cached

  // Emulator engine + cores: cache first (they never change for a given version).
  if (url.pathname.includes("/emulatorjs/") || url.pathname.includes("/dos/")) {
    e.respondWith(caches.open(VERSION).then(async c => {
      const hit = await c.match(req);
      if (hit) return hit;
      const res = await fetch(req);
      if (res.ok) c.put(req, res.clone());
      return res;
    }));
    return;
  }

  // App shell: network first so updates show up, cache when offline.
  const key = url.origin + url.pathname;   // play.html?id=… is cached once, not per game
  e.respondWith(fetch(req).then(res => {
    if (res.ok) { const copy = res.clone(); caches.open(VERSION).then(c => c.put(key, copy)); }
    return res;
  }).catch(() => caches.match(key).then(hit => hit || caches.match(req, { ignoreSearch: true }))));
});
