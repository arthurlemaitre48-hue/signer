# Game Hub

A console-style game launcher that runs as a web app on your phone. You don't install anything from the App Store.

- Plays **Game Boy, Game Boy Color, GBA, DS, NES and SNES** games right in Safari (EmulatorJS, bundled here).
- Has a carousel home screen with system tabs, a Steam-style library, automatic box art (or generated artwork for each game), menu sounds and controller navigation.
- Opens **MeloNX** (Switch) and **Madeira** (Windows PC games) straight from their tiles, using their `melonx://` and `madeira://` app links. Both apps have to be sideloaded separately and need JIT.
- Adds **shortcut tiles** for anything else: Delta, cloud gaming, any app link or iOS Shortcut.
- Works offline once installed. Games, saves and covers stay on the device.

## Put it online (GitHub Pages)

1. On GitHub, open the repository, then **Settings → Pages**.
2. Under **Build and deployment**, set **Source** to **Deploy from a branch**.
3. Pick the branch that holds this folder, choose the **/docs** folder, then tap **Save**.
4. After about a minute the site is live at `https://<your-username>.github.io/<repo>/`.

## Install it on an iPhone

1. Open the Pages link in **Safari**.
2. Tap **Share**, then **Add to Home Screen**.
3. Launch Game Hub from the new icon. It runs full screen, and its storage won't be cleared like normal Safari data.

## Adding games

Tap **+**, then **Import game files**, and pick `.gb .gbc .gba .nds .nes .sfc .smc` or `.zip` files from the Files app.
Only use games you dumped from cartridges you own, or free homebrew.
If a file is named the No-Intro way (for example `Pokemon - Emerald Version (USA, Europe).gba`), box art is fetched automatically from libretro-thumbnails.

## Controls

- Touch: an on-screen gamepad appears in every game.
- Bluetooth controllers (Xbox, PlayStation, MFi): D-pad or stick moves the menu, **A** plays, **B** goes back, **L/R** switch tabs, **X** opens options. In a game, hold **Select + Start** to return to the hub.

## Files

| Path | What it is |
| --- | --- |
| `index.html`, `app.css`, `app.js` | The launcher UI |
| `db.js` | IndexedDB storage and the list of systems |
| `art.js` | Generates the original cover artwork |
| `play.html` | Hosts the emulator for one game |
| `sw.js`, `manifest.webmanifest`, `icons/` | Offline support and the home screen app |
| `emulatorjs/` | EmulatorJS 4.2.3 with the gambatte, mGBA, melonDS, FCEUmm and Snes9x cores (GPL-3.0, see `emulatorjs/LICENSE`) |
