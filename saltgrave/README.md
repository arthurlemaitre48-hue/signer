# Saltgrave

An original Viking souls-like for Roblox. Chapter 1: The Rowing Dead. Story, characters, faces, art and music are our own.

## Play
1. Open `Saltgrave.rbxlx` in Roblox Studio. Press Play.
2. For saves that last: publish the place, then turn on *Enable Studio Access to API Services* in the game settings.
3. Set the server size to 1 player. Story mode is made for one player per server.
4. Published games only: the sculpted props need *Allow Mesh / Image APIs* and an ID-verified owner. Without it, simpler props show.

Keys: left mouse light, R heavy, hold right mouse block, F parry, Space dodge, hold Shift run, Tab lock on, X drink, E interact.
Gamepad and touch also work.

## Build
    pip install numpy pillow
    python3 build.py                 # writes Saltgrave.rbxlx
    python3 tools/check.py           # strict type check
    python3 tests/playtest.py        # a bot plays the chapter in a stand-in engine (needs lune)

    lune run tests/engine/stress.luau  # gamepad, menu trips, leak check

`tools/make_assets.py` makes textures and sounds, `tools/make_voices.py` the voices, `python3 -m builder.meshes` the props.
`tools/upload_assets.py` uploads textures, sounds and voices to your account. See `docs/ASSETS.md`.

## Voices
35 lines are recorded with Kokoro, an open text-to-speech model (Apache 2.0). Its stock voices are blended; they imitate no actor.
Check the terms of each stock voice before you sell the game. Until the files are uploaded, Roblox text-to-speech speaks the lines.

## Not tested in Roblox Studio
Nothing here has been opened in Studio. The stand-in engine checks logic, not looks or feel. Unknown:
- real lighting, water, fog, materials, reflections; terrain writing and its height
- frame rate and loading time, on PC and on phones
- how fights, camera, dodge distance and animation feel at full speed
- how the drawn faces look at a distance
- building props with EditableMesh, and their memory use
- all sound and voices: nobody has listened to them
- touch and gamepad, real DataStores, real network delay

Roblox offers no ray tracing and no screen space reflection setting. Light shafts, bounce light and contact shadows are partly faked.
Online mode is on the menu but sealed.
