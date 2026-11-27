# Game Hub

A console-style game launcher that runs as a web app on your phone. You don't install anything from the App Store.

- Plays **Game Boy, Game Boy Color, GBA, DS, Nintendo 64, PlayStation, NES and SNES** games right in Safari (EmulatorJS, bundled here).
- Works fully with a **controller**: the D-pad moves a focus ring on every screen, A selects, B goes back.
- Has a carousel home screen with system tabs, a Steam-style library, and a page for each game with its box art, title screen and gameplay screenshots. Pictures are matched automatically by game name. Games without a match get generated artwork.
- Opens **MeloNX** (Switch) and **Madeira** (Windows PC games) straight from their tiles, using their `melonx://` and `madeira://` app links. Both apps have to be sideloaded separately and need JIT.
- Adds **shortcut tiles** for anything else: Delta, cloud gaming, any app link or iOS Shortcut.
- Runs **1990s PC (DOS) games** from a .zip, with on-screen arrows and keys, tap-to-click, controller support and automatic saves (DOSBox engine from js-dos).
- Has a **Free games** shop with 60+ openly licensed fan-made Game Boy games from the gbdev database (Homebrew Hub). One tap downloads a game into the library.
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
Box art and screenshots are matched by name against the libretro-thumbnails catalogue, so even loose names like `pokemon emerald.gba` work. The name lists live in `thumbs/`, and the images load from the libretro-thumbnails repositories on GitHub.

## Controls

- Touch: an on-screen gamepad appears in every game.
- Bluetooth controllers (Xbox, PlayStation, MFi): the D-pad or stick moves the focus on every screen, **A** selects, **B** goes back, **X** opens game options, **Y** opens the library, **L/R** switch tabs, **Start** opens settings, **Select** opens the free games. In a game, hold **Select + Start** to return to the hub.

## Files

| Path | What it is |
| --- | --- |
| `index.html`, `app.css`, `app.js` | The launcher UI |
| `db.js` | IndexedDB storage and the list of systems |
| `art.js` | Generates the original cover artwork |
| `boxart.js`, `thumbs/` | Matches games to box art and screenshots |
| `freegames.json` | The free games catalogue (names and file names only; games download from the gbdev database) |
| `play.html` | Hosts the emulator for one game |
| `dos.html`, `dos/` | The PC (DOS) player and the DOSBox engine from js-dos `emulators` 8.5.3 (GPL-2.0, see `dos/LICENSE`) |
| `sw.js`, `manifest.webmanifest`, `icons/` | Offline support and the home screen app |
| `emulatorjs/` | EmulatorJS 4.2.3 with the gambatte, mGBA, melonDS, parallel-n64, Mupen64Plus-Next, PCSX ReARMed, FCEUmm and Snes9x cores (GPL-3.0, see `emulatorjs/LICENSE`) |
