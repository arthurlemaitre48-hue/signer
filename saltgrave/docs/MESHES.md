# Sculpted meshes

Weapons, the shield and shore props, sculpted in Python and built on the player's machine while the game runs.
All designs, ornament and stone letters were made for Saltgrave. Fighters are blocky avatars and get no mesh.

| id | goes on | origin | reference size (studs) | triangles |
|---|---|---|---|---|
| `axe` | `Handle` of `Weapons/Axe` and of the `Weapon` in Draugr and Shieldman | grip; haft along Z, blade -Z, bit -Y | haft 2.75 long | 13900 |
| `driftwood` | `Bounds` of `Driftwood` | box centre; roots -X | box 7.5 x 1.6 x 4.0 | 7700 |
| `fire_ring` | `Bounds` of `FireRing`, inside each shorefire (`Coal` stays) | box centre | box 5.6 x 1.4 x 5.6 | 14400 |
| `oar` | `Handle` of `Weapons/Oar` | grip; blade -Z | 6.6 long | 17700 |
| `oar_drowned` | `Handle` of Hallvard's `Weapon` | grip; blade -Z | 6.6 long | 20900 |
| `pine1` | `Bounds` of `Pine`, taking turns | box centre | box 8.4 x 20.0 x 8.4 | 15026 |
| `pine2` | `Bounds` of `Pine`, taking turns | box centre | box 8.4 x 20.0 x 8.4 | 13510 |
| `prow_heron` | `Bounds` of `Prow` models with a beast head | box centre; outward -Z | box 1.3 x 8.2 x 5.1 | 20100 |
| `prow_spiral` | `Bounds` of `Prow` models with a `Spiral` | box centre; outward -Z | box 1.3 x 8.2 x 5.1 | 8600 |
| `rock1` | `Bounds` of `Rock`, taking turns | box centre | box 4.5 x 3.0 x 4.2 | 6898 |
| `rock2` | `Bounds` of `Rock`, taking turns | box centre | box 4.5 x 3.0 x 4.2 | 6900 |
| `rock3` | `Bounds` of `Rock`, taking turns | box centre | box 4.5 x 3.0 x 4.2 | 6900 |
| `rock4` | `Bounds` of `Rock`, taking turns | box centre | box 4.5 x 3.0 x 4.2 | 6900 |
| `runestone` | `Bounds` of `Runestone` | box centre; carved face -Z | box 3.91 x 7.0 x 1.4 | 17400 |
| `shield` | `ShieldBrace` of the Shieldman (`Shield*` parts are hidden) | middle of the boards; painted face -X | 2.45 across | 15500 |

## How to put them in the build

```python
from builder import meshes
meshes.tag_rigs(rig_folder, weapon_folder)   # before the rigs are cloned into ActorRigs
meshes.tag_world(world_inst)
salt.add(Inst("Folder", "MeshData", [Inst("ModuleScript", n, Source=s) for n, s in meshes.module_sources().items()]))
```

`module_sources()` returns 33 strict ModuleScripts, 3.8 MB, each under 200 000 characters. Without the `MeshData` folder the client does nothing.

## Attributes (written by the tag functions)

- Tag `Hero` and `HeroMesh` = id on the host part. `HeroScale` (Vector3, times the reference size) and `HeroOffset` (mesh origin in the host's
  space). `HeroTint` (Vector3) darkens the enemies' axes.
- `HeroHides` = the same id on every part the mesh replaces. Attachments, sounds and effects stay, and so do parts named
  `Bounds`, `Coal`, `Collider`, `Contact`, `Horn`.

## In the game

- `Play/HeroMeshes.luau` picks what is near the camera (120 studs for fighters, 170 for props, less on phones), one mesh at a time, about 4 ms a frame.
- `Play/HeroForge.luau` decodes with `MeshCodec`, fills an `EditableMesh`, freezes it to cheap content, and makes one template per id. Uses are clones.
- Hidden parts get `Transparency = 1` and `CastShadow = false` on the client only. The scenes and the rowing pose reset
  `LocalTransparencyModifier` on whole models, so hiding through that would bring the old parts back. The new pieces copy their host's modifier.
- Colour sits in the vertices, with baked shade. Fine grain comes from small tiling height maps that become normal and roughness `EditableImage`s.
- Any failure gives one warning and leaves the part-built models as they are.
- Published games: the owner must be ID-verified and turn on *Allow Mesh / Image APIs* in Experience Settings, Security. Studio needs nothing.

## Changing a mesh

`python3 -m builder.meshes [ids]` sculpts whatever is older than its source (needs scipy, scikit-image, fast-simplification) and rewrites
`assets/meshes/packed` and `assets/meshes/saltgrave_meshes_obj.zip` (one .obj per mesh for a later upload).
Look at it with `python3 tools/mesh_preview.py axe --yaw 90`. Tests: `python3 tests/test_meshes.py`, `lune run tests/test_meshcodec.luau`.
`mesh_body.py` and `mesh_heads.py` also hold unused full bodies; the props borrow helpers from them.
