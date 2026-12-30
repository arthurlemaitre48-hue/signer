#!/bin/sh
# Draws the interface without Studio. An approximation: Roblox lays out and shades text a little differently.
# LUNE=/path/to/lune FONTS=/folder OUT=/folder tools/ui_preview/run.sh [scene ...]
# FONTS holds node_modules from: npm i @fontsource/grenze-gotisch @fontsource/merriweather. Node needs playwright.
set -e
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
: "${LUNE:=lune}" "${FONTS:=$here}" "${OUT:=/tmp/saltgrave_ui}"
mkdir -p "$OUT"
[ $# -gt 0 ] || set -- title home hardcore online oath fallen settings hud boss dead memorial fire iron passage firelit victory chapter scene passage2 place talk choice
for s in "$@"; do
	"$LUNE" run "$here/stage.luau" "$root" "$OUT" 1920 1080 0 "$s"
	"$LUNE" run "$here/stage.luau" "$root" "$OUT" 844 390 1 "$s"
done
node "$here/render.js" "$OUT" "$FONTS" "$@"
