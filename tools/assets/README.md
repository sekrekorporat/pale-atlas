# Asset pipeline (art loop, iterations 1–3)

No Blender on the build box, so characters are built by small numpy tools straight from glTF.

| File | What it does |
|---|---|
| `itch_get.py` | Download a free itch.io pack without an account: `itch_get.py <page-url> list`, then `get <upload_id> <out.zip>`. |
| `gltfio.py` | Minimal glTF/GLB reader + writer (numpy). Writes the `.bin` sha1 into the `.gltf` (`asset.extras.bin_sha1`), because Godot only re-imports when the `.gltf` file changes. |
| `build_character.py <recipe.json> <out_dir>` | Dressed, slimmed character on the 65-bone rig: clothes as skinned shell meshes, hair merged, textures resized. |
| `build_anims.py <body.gltf> <out> <lib.glb>:<clips>` | World-space retarget of Universal Animation Library clips onto the base-character rig. Env `ADDUCT` (0..1, `build_all.sh` uses 0.65) pulls hanging arms in toward the body for the clips whose names start with a prefix in `ADDUCT_CLIPS` (the source mannequin is wider than our slimmed bodies, so arms hung ~25° out). |
| `make_details.py` | Own tileable detail textures (twill weave, leather grain; albedo + normal, 512 px) into `game/assets/characters/shared/`. A garment uses one with `"detail": {"name": "weave", "scale": 10, "strength": 1.0}` in its material (tiled over the body UVs via KHR_texture_transform). |
| `fix_imports.py` | Sets VRAM compression + mipmaps on the texture `.import` files (the headless glTF import leaves them lossless). |
| `build_all.sh` | Rebuilds everything under `game/assets/characters/`. |
| `preview.gd` | Turnaround render of a character file (front, 3/4, side, back). |
| `look.sh <out_dir> [people]` | In-game look check in ~1 min: native Godot + llvmpipe under Xvfb runs `game/dev/look.tscn` (Teo in the field) or, with `people`, `game/dev/look_people.tscn` (cast close-ups in the hub and at the waystone, files `pp_*.png`). |
| `recipes/*.json` | One recipe per character (garment selections by bone weights + height, colours in sRGB). |

## Raw sources (not in git): `/work/pale-atlas-assets-src`
All CC0 1.0, by Quaternius (quaternius.com). Fetched 4 Dec 2026 from the free "Standard" downloads on itch.io:

| Pack | Page | upload_id | Unzipped to |
|---|---|---|---|
| Universal Base Characters [Standard] | https://quaternius.itch.io/universal-base-characters | 15861669 | `ubc/` |
| Universal Animation Library [Standard] | https://quaternius.itch.io/universal-animation-library | 17958403 | `ual1/` |
| Universal Animation Library 2 [Standard] | https://quaternius.itch.io/universal-animation-library-2 | 17958478 | `ual2/` |

```
python3 tools/assets/itch_get.py https://quaternius.itch.io/universal-base-characters get 15861669 $SRC/itch/UBC.zip
```
The free tier only has the two "Superhero" bodies (in underwear) and the hairstyles, hence the generated clothes.

## Notes for the next iterations
- Godot's importer drops the `_Loop` suffix and sets the loop flag: `Idle_Loop` is clip `Idle`, `Jump_Loop` is `Jump`.
- Recipe expressions see bone-weight regions (`torso`, `neck`, `head`, `uarm`, `larm`, `hand`, `thigh`, `calf`,
  `foot`), coordinates (`x`, `y`, `z`, `ax` = |x|) and landmarks (`y_pelvis`, `y_waist`, `y_chest`, `y_neck`,
  `y_head`, `y_knee`, `y_ankle`, `x_wrist`, `x_elbow`, `x_shoulder`) of the T-pose body, in metres.
- A new human = a new recipe + its name in the loop in `build_all.sh` + an entry in `Npc.CAST`
  (`game/scripts/actors/npc.gd`); it reuses `game/assets/characters/anims/` as is. The female base body has the same
  65 bones and rest rotations (checked: < 0.01 apart), so no second clip library.
- Recipe keys added in iteration 3: `"body"` (male/female base file), `"face": {"jaw","chin","cheek"}`,
  `"brows": {"thin","level","lift"}`, `slim.chest` (0..1, how much of the chest depth is kept), garments with
  `"kind": "tube"` (`top`, `bottom`, `rings`, `segs`, `margin`, `top_margin`, `flare`, `follow`, `open`, `gap_at`,
  `hide`), materials with `"shared": true, "tex": "<name>"` (textures written once into `characters/shared/`),
  `"toe_cap": {"p": 2.6}` on boots (toes pushed out onto one rounded cap per foot), `"normal_scale"`, and `"fx"` lists for the skin albedo (`heal`, `tone`, `line`; UV coordinates 0..1). Hair files
  are authored on one of the two heads; `"fit"` moves them by the difference between the Head joints.
- Recipe keys added in the 4 Dec character sprint (pchr): `"decimate": {"garments": 0.6, "<garment name>": 0.5,
  "hair": 0.8, "skin": 0.6}` (fraction of triangles kept; needs `pip install pyfqmr`; open borders and UV seams are
  kept, `skin` only touches limbs and trunk, hair made of cards does not reduce), `"child": {"brow", "nose",
  "ears"}` (0..1: how much of the brow ridge / nose / ear size is taken away; also moves the brow mesh). The eye
  mesh is always rebuilt for `game/shaders/eye.gdshader`: front half only, UV (0.5, 0.5) = straight ahead with the
  eyeball radius = 0.187 (`EYE_R_UV`, same constant in `face_life.gd`), vertex colour = the lid's skin colour.
- After a build that adds texture files: `godot --headless --path game --import`, then
  `python3 tools/assets/fix_imports.py game/assets/characters`, then import again.
- Clip specs in `build_all.sh`: `Clip` (as is), `Clip=NewName`, `Clip^Other@time@weight` (arm chains blended towards
  Other's pose at that time; the jump loop uses running arms because the library pose reads as a T-pose).
- `stride_speed.py <anims.gltf> Walk_Loop ...` prints the ground speed at which a locomotion clip's planted foot
  stands still; `player.gd` divides the real speed by it (`STRIDE_*`), so feet do not slide.
- `look.sh <out_dir>` is the 2–3 minute visual check (native Godot, software GL). Never run it together with
  `tools/shot_web.py`: both starve and the web shots time out.
