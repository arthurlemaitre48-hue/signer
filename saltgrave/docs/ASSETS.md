# Textures and sounds

All of it is made by code. Nothing is sampled or downloaded.
The game runs without it. It then uses built-in Roblox content.

## What is here
- `assets/textures`: 8 material sets. They tile without a seam.
  Color and normal are 1024 px. Roughness and metalness are 512 px.
  Normals are OpenGL style (+Y up). Only `worn_iron` has a metalness map. No map means "not metal".
- `assets/audio/sfx`: 26 effects. `assets/audio/music`: 3 pieces. Mono Ogg, 44.1 kHz.
  These loop: `fire_loop`, `wind_loop`, `wind_high_loop`, `sea_loop`, `menu_theme`, `boss_theme`.
- `assets/ids.json`: the Roblox id of each uploaded file. Empty until you upload.

## Upload
1. Open create.roblox.com, then Credentials, then make an API key.
2. Give it the Assets API with read and write. Allow your IP address.
3. Find your user id. It is the number in the link to your profile.
4. Run this in the `saltgrave` folder:

```
export ROBLOX_API_KEY=your-key
export ROBLOX_USER_ID=your-user-id
python3 tools/upload_assets.py        # shows the plan, sends nothing
python3 tools/upload_assets.py --go   # uploads
```

5. Build the place again. It picks up the new ids.

Does a group own the game? Use `ROBLOX_GROUP_ID` and not `ROBLOX_USER_ID`.
The owner of the assets must be the owner of the game, or sounds may stay silent.

Good to know:
- Roblox allows 10 audio uploads a month. With a verified ID it is 100. There are 29 sounds.
  The most needed sounds go first. Use `--only tex/` or `--limit 10` to do a part.
- The script never pays. If Roblox wants Robux, the upload fails. `--price` changes that.
- Stop and start as you like. Finished files are not sent twice.
- Keep the key secret. Do not put it in a file here.
- Roblox checks every file. A new texture can look blank for a while.

## Change something
Edit `builder/textures.py` or `builder/audio.py`. Then:

```
python3 tools/make_assets.py basalt parry   # only these; no names means all
python3 -m unittest tests.test_assets
```

An uploaded file cannot be replaced. Delete its line in `ids.json` and upload again.
