# Chapter 2 contract: Three Jarls

Read CONTRACT.md and STORY.md first. Everything there still holds. Original world, own characters, own faces, own words.
All figures are blocky avatars with drawn faces (builder/blocky.py is the style). Scenery may be detailed.
Chapter 1 must keep working exactly as it does: tests/playtest.py stays green.

## What the player does
After the ending of chapter 1 a ferry waits at the Landing: `Interact("ferry")` rows to the Outer Shore and back.
Four fires: `AudsFarm` (arrival, middle), `Kaldvik` (west), `Hollowness` (north, up the valley), `Ternholt` (east, on rock).
Each hall has its jarl standing inside, to be talked to in any order: talks `Asgrim`, `Thyra`, `Orm`, and `Aud` at the gate.
Each jarl shows one human scene (STORY.md), blames another, and lets a shame slip. Then the choice: `keep` it or `carry` it.
- keep: flag `<jarl>_kept`. Nothing opens; the way round, past the dead, stays.
- carry: flag `<jarl>_carried`. The shortcut gate of the NEXT hall opens (Asgrim -> Hollowness, Thyra -> Ternholt, Orm -> Kaldvik),
  and two more guards stand on that road (markers `Extra_<Hall>_1..2`).
Neither is called right. When all three jarls are heard (flag `asgrim`,`thyra`,`orm`), the canvas gate on Orm's beach opens:
the boss, `Canvas`, "The One in Canvas". He is one of the nineteen Orm sent to the ferry without a name. He carries the beacon
basket he was steering for. He cannot see; he goes toward warmth. He is Signe's husband (chapter 3); nobody knows it yet.
All they know is a mark on Orm's stick: red socks, darned by someone patient. He wears them.
Boss flag: `canvas`. Reward: weapon upgrade material is not a system; he gives toll and the flag `redsocks`. Scene `Ending2`.
Living guards (`Config.Enemies.Guard.yields`) are never killed: at 0 HP they go to State `Yield`, kneel, drop their guard, can no longer
be hit, pay their toll ("a debt let go"), and stay kneeling until the next rest. No kill sound, no death scene.

## Place
- `Workspace.World` is the open chapter. The other waits in `ServerStorage.Worlds` as Folder `Shore` or `Halls` (named `World` when open).
  Built by `builder/halls.py: build() -> Inst` with the same children: Props, Fires, Markers, Lights. Terrain: `halls.module_source()`,
  ModuleScript `ReplicatedStorage.Saltgrave.TerrainDataHalls`, same format as TerrainData. Same map size, axes, sea level, scale.
- `Workspace:GetAttribute("Chapter")` 1 or 2, set by the server after the swap. Clients drop every cached world lookup when it changes.
- World budget 6000 parts. Same tags, same lights rules, same mesh-swappable models (Rock, Pine, Runestone, Driftwood, FireRing, Prow).
- Markers: `Spawn2` (at the farm jetty), `Ferry` (both worlds; a boat to interact with), `Enemy_*` (Kind Draugr|Shieldman|Guard, ~18),
  `Extra_Kaldvik_1..2 Extra_Hollowness_1..2 Extra_Ternholt_1..2` (Kind Guard),
  `Talk_Asgrim Talk_Thyra Talk_Orm Talk_Aud` (feet, facing the visitor), `TalkCam_Asgrim ..._Aud` (over the shoulder two-shot),
  `Gate_Kaldvik Gate_Hollowness Gate_Ternholt` (invisible blocking part each; its timber gate leaves are in
  `Props.HallGate_<Hall>`, Model with parts `LeafL`,`LeafR` that the client may swing),
  `BossSpawn BossArena(Radius) BossGate` for the Canvas, `Actor_Canvas Actor_YlvaBoss Actor_Ylva2`,
  cameras `Row_1A Row_1B Row_2A Row_2B` (arrival), `BossCam_A BossCam_B`, `End2_1A End2_1B End2_2A End2_2B`.
- Fire ids as above, with `FireId`, `Title`.

## Rigs (all through builder/blocky.py)
New in `build_rigs()`: `Guard` (living, spear, hall colours, round cap), `Canvas` (k about 1.5, sewn sailcloth head and body with stitched
seams and no eyes, red darned socks, iron beacon basket on a chain in both hands as Model `Weapon`), and the talkers
`Asgrim` (sixty, seed pouch, ox-hair coat), `Thyra` (thirty-four, sleeves rolled, cracked hands, no jewels), `Orm` (fifty, broad, tally stick
at his belt), `Aud` (farmer, about thirty, fencing mallet). Clips for the new moves and States/poses `Yield`, `Talk`, `Listen`.

## Net
`PlayTalk(talkId)` server -> client. The client plays it and answers `TalkDone(talkId, choiceId?)`. The server checks distance, order, that the
choice belongs to that talk, and that it was not made before. State is `Scene` during a talk. Timeout 150 s.
`Interact` ids: fires, `toll`, `ferry`, and `talk_<Name>`. A heard talk can be opened again: short version without choice (`<Name>Again`).
Scenes: `Arrival2` (first landing), `CanvasIntro`, `Ending2`.
Content modules: `Content/Scenes` (new scenes), `Content/Talks.luau`: `Talks.get(id, flags, generation): Types.Talk?`, `Talks.choices(id): { string }`.
Client UI: `UiRoot.choose(choices: { Types.TalkChoice }, picked: (string) -> ())` and `UiRoot.closeChoice()`.
