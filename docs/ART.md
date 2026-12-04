# PALE ATLAS — art bible

Bar set by Parvez on 4 Dec 2026: **"go AAA"**. Aim as high as Godot 4 Compatibility / WebGL2 allows: realistic
proportions and motion, PBR materials, soft atmospheric light. Everything ORIGINAL or CC0 (CREDITS.md). No design,
silhouette, costume or logo that could be mistaken for another game's.

## Mood
Melancholy, washed, soft. A country being erased like chalk: where the Pale has passed the world is paper-white and
quiet; where a waystone burns, colour comes back warm. Two lights only matter: **cold daylight through fog** and
**warm ember** (lanterns, waystones, the wickblade's spine).

## Palette
- World, un-kindled: desaturated greys and bone whites, value range compressed (no pure black).
- World, kindled: muted earth (ochre grass, slate stone, weathered oak), never saturated except light sources.
- Ember accent `#FF8C33` → `#FFC27A` (emissive only: lantern, wickblade spine, waystones, UI highlights).
- Teo: slate-blue jacket `#2B3645`, undyed canvas trousers `#5C5447`, dark leather `#33241A`,
  **ember-orange scarf `#B84D1F`** (his mother's courier colour; the one saturated thing on him, so the player is
  always readable from behind and in fixed cameras).
- Enemies of the Pale stay chalk-white with drawn black line; telegraphs use pink/ember so they never blend with Teo.

## Characters
- Realistic proportions (7.5 heads), not chibi, not superhero. One shared **65-bone rig** (Quaternius Universal Base
  Characters, CC0) so every human uses the same clip library (Universal Animation Library 1 + 2, CC0).
- Height: model metres × `MODEL_SCALE`. Teo 1.81 × 0.93 ≈ 1.68 m (17 years old, lean: the base body is slimmed in
  `tools/assets/recipes/teo.json`). The cast (iteration 3) are recipes too, see the table below.
- Clothes are generated shells over the body (`tools/assets/build_character.py`): layered, practical travelling
  clothes, late-pre-industrial countryside. Cloth is matte (roughness ≥ 0.85), leather semi-gloss (≈ 0.5), metal
  only on tools. No armour plates, no capes yet (no cloth sim on web).
- Budget: **≤ ~15k triangles for the named cast** (Teo, Mirela, Oona, Pip, Wren: hair, brows and eyes included;
  reached 4 Dec with the recipe key `"decimate"`, tests cap at 15.2k), **≤ 15k for enemies and crowd people**; textures ≤ 1K (skin albedo/normal/roughness), garments = one PBR
  colour × an own tiling detail map (twill weave for cloth, grain for leather: `tools/assets/make_details.py`).
- Props follow bones through `Humanoid.attach(bone)`: wickblade in `hand_r`, courier lantern on `pelvis`.
  The wickblade is 0.96 m long and lives in a leather scabbard slung steeply across the back (grip over the right
  shoulder, tip above the knees and behind the body plane); the scabbard stays on the back when the blade is drawn.
- Age and build are bone scales on the shared rig (`Humanoid.set_proportions`): Teo = head 1.07, clavicles 0.88
  (arms counter-scaled so they keep their length). A recipe's `slim` handles girth; proportions handle age.

### Faces: eyes, blinking, gaze (parallel sprint "pchr", 4 Dec)
- **Eyes are drawn, not textured**: `game/shaders/eye.gdshader` paints sclera, iris, pupil, catch light and the
  upper lid on the front half of each eyeball (the build writes front-projected UVs and the lid's skin colour as
  vertex colour). Per person: `iris_color`, `iris_r` (`Npc.CAST[..]["iris"]`; children 0.098, adults ~0.088).
- **`FaceLife`** (`game/scripts/actors/face_life.gd`, one per `Humanoid`, `human.face`): blinks every 2.2–6 s
  (0.06 s down, 0.04 s shut, 0.12 s up, 18 % double blinks, and at once on a gaze jump over 20°), eyes move in
  jumps (±28° / ±16°), small darts when nobody is near. `shut` / `frozen` hold the lids for story beats.
- **Eyes first, head after**: `HeadLook` reports what it has not turned yet (`eye_yaw`, `eye_pitch`) and the eyes
  take that, so a glance starts in the eyes and they re-centre as the head arrives. Teo has a `HeadLook` too: on
  the person he talks to (at their eye height, so down to a child), or on the locked enemy while not swinging.
- **Children are not small adults** (`Npc.CHILD`): head 1.36, neck 0.9, clavicles 0.86, thighs 0.87 (the whole
  leg is shorter and thinner; `Humanoid.set_proportions` lowers the model by `foot_drop` so the feet stay down),
  slightly bigger feet, and a `"child"` face in the recipe (softer brow ridge, smaller nose, smaller ears).
- Not done: lip movement, brow/mouth expressions (needs blend shapes or face bones the base body lacks).

### The cast (iteration 3; triangles after the 4 Dec decimation)
| Who | Body | Height | Look | Triangles (all meshes) |
|---|---|---|---|---|
| Teo, 17, courier | male, slim | 1.68 m | slate jacket, madder scarf, wickblade on the back; no stubble, narrower jaw | 14.8k (was 17.2k) |
| Mirela, 54, mapmaker | female | 1.65 m | cropped grey hair, eye patch (left), oak-brown long coat open at the front, ink-dark shawl, satchel with map rolls; folds her arms | 14.9k (was 18.9k) |
| Oona, baker | female | 1.62 m | long hair, slate-blue ankle-length dress, undyed apron, sash | 15.0k (was 18.1k) |
| Pip, child | male, slim | 1.23 m | ochre tunic, knee breeches; talks with his hands | 14.9k (was 16.8k) |
| Wren, child | female, slim | 1.15 m | hair in buns, madder knee-length dress; shakes her head | 14.7k (was 18.6k) |

- **Triangle budget met on 4 Dec** (`"decimate"` in each recipe: quadric simplification of garments, for Wren and
  Oona also the limbs' skin; heads, hands, hair cards and brows are untouched; the back half of the eyeballs is
  dropped). `npc_test` and `face_test` cap at 15.2k.
- Palette for people: undyed linen, oak brown, slate blue, ochre, madder red, ink. One accent per person, no pure
  hues; the Pale drains them like everything else.
- **Skirts and coat skirts** are lofted tubes (`"kind": "tube"` in a recipe) skinned to pelvis + both thighs, with
  an optional slit (`open`, `gap_at`) and `hide` to drop the leg skin underneath. No cloth simulation.
- **Boots** are shells over a bare foot, so the builder rounds the toes into one cap (`"toe_cap"` on the garment).
- **Faces**: a recipe's `face` (`jaw`, `chin`, `cheek`) narrows the lower face for a younger read; `brows` thins
  and levels the eyebrow mesh; skin `fx` retouches the albedo (`heal` paints stubble out, `line` paints age lines,
  `tone` warms or cools a patch). Children = the adult body at 0.63–0.66 scale with head ×1.4 and smaller hands
  (`Npc.CAST[...].proportions`) and a flattened chest (`slim.chest`). They still read as small adults up close:
  the next step is shorter limbs and a rounder face.
- **People in the world** are `Npc` nodes (`game/scripts/actors/npc.gd`): idle clip per person, the body turns to
  Teo while they talk, the head follows him inside 7 m (`HeadLook`, a SkeletonModifier3D on neck + head, ±62° yaw),
  the talk clip plays only while their own line is on screen. Props are attached to bones in code.

## Animation
- State drives animation (`Player._animate_model`, one-shots started where the state starts). Blend 0.15–0.2 s for
  locomotion, 0.04–0.08 s into attacks/hits so input still feels instant.
- Locomotion clips are in place (no root motion); speed scales with ground speed to limit foot sliding.
- The heavy cut and the combo finisher have no recovery clip: with 62 % of the recovery left the blade starts back
  to `Sword_Idle` over 0.26 s (`Player.BIG_SETTLE_AT/BLEND`), so the weight comes down before control returns.
- Combat windows stay authored in code (`LIGHT`/`HEAVY` tables); clips are time-fitted to them, never the reverse.
  Rule (iteration 2): a swing clip's **contact moment** = the frame its blade tip moves fastest
  (`Humanoid.blade_contact`, dev tool `game/dev/contact_times.gd`). The clip is started late
  (`Player.attack_clip_start`) so that contact falls 35 % into the active window, at a playback speed ≤ 1.5
  (`Player.ATTACK_CLIPS` = clip, speed, contact time). `tests/anim_test.gd` re-measures every swing.
- The library was animated on a mannequin with narrower shoulders and a wider chest than our slimmed bodies, so
  its hanging arms sat 16–29° out. `build_anims.py` (`ADDUCT=0.65`) pulls hanging upper arms in for idle/locomotion
  clips (idle ≈ 6°, jog ≈ 14°); swings and raised arms are untouched.
- Jump = push-off (`Jump_Start` from its take-off frame) → air loop → `Jump_Land` on touch-down unless he lands
  running. Dodge = `Roll` from the frame he leaves the ground at 2×; the get-up tail plays on briefly after the
  i-frames end. Hits: `Hit_Chest`, hard knocks `Hit_Head`. Ember cast gesture when standing.
- **Dodge afterimages** (`scripts/actors/afterimage.gd`): pooled ghost copies of the real mesh in the pose of that
  frame, ember-orange, alpha-blended so they also read on the white Pale; a perfect evade leaves brighter, longer
  ghosts that bloom. **Blade trail** (`blade_trail.gd`): a ribbon through the real blade positions; the flat arc on
  the ground stays as the hit-area cue.
- Secondary motion: Teo's scarf tail is a 7-point verlet chain (`scripts/actors/scarf.gd`). Use the same trick for
  other dangling cloth (Mirela's shawl ends, banners) instead of a cloth solver.

## The Pale-born (iteration 4)
Enemies are **drawings that stood up**: chalk-white bodies with a black ink line, pencil hatching where the form
turns away from the light, and an outline that "boils" (re-drawn about 8 times a second, like hand animation).
They carry no colour of their own, so the only colour on them is information: **pink = it is about to hit you**,
white flash = you hit it, orange ember edge = it is burning away.
- All three are our own models, built in code (`game/scripts/enemies/pale_mesh.gd`, class `PaleMesh`: tubes lofted
  along curves, ellipsoids, wing membranes; vertex colour red = how much ink). No downloaded meshes or textures.
- Shaders (unshaded, so they look the same in every light): `shaders/pale_chalk.gdshader` (body), `pale_hull`
  (outline, an inverted hull as `next_pass`), `pale_wing` (veins, eye-spots, flap bend), shared noise in
  `pale_noise.gdshaderinc`. Every one takes `tell`, `flash` and `dissolve` (0..1); `Enemy` drives them.
- What they throw and where they will hit is drawn in the same hand: white glyph shot = chalk ball with an ink
  line, dark = ink blot in a boiling pink line; the hare's lunge lane is pink chalk scrawl with chevrons
  (`shaders/pale_lane.gdshader`).
- The ink line ignores fog and keeps at least ~1.2 px at any distance; the chalk body takes the fog. So far away a
  Pale-born is a line drawing in the haze, never a white blob on white ground.
- Parts sit on joints (MeshInstance3D at the pivot) and are posed in code from the AI state: no skeleton needed.

| | Chalk Hare | Smudge | The Cantor (boss; the Choir Moth until art09) |
|---|---|---|---|
| Idea | a hare someone stopped drawing: **three legs**, the fourth only a scribbled outline | a blot of spilt ink with dry brush strokes orbiting it | a hooded choirmaster hanging on three bell ropes; stole + hymn book carry **eight drawn eyes** (design: loop iter_09/visual/cantor_design.png) |
| Size (measured) | ear tips at ≈ 1.1 m | ≈ 2 m across with its strokes, floats at 1.3 m | 3.2 m hood to hem, ropes 12 m up |
| Triangles | 3,000 | 5,368 | 4,236 |
| Tell | crouches, ears flat back, turns pink | core swells, strokes spin 2.4× faster, pink | body, stole and irises flush pink |
| Reads its health | – | – | an eye-spot closes for every eighth of health lost and stays shut |
| Death | burns away from noise with an ember edge in 0.55 s (all three) | | |

Check them up close with `tools/assets/look.sh <out> enemies` (`game/dev/look_enemies.gd`); `tests/enemy_test.tscn`
holds the counts and behaviours above.

## Scenery (iterations 4–6)
- Real-world scale: doors 2.1 m, steps 0.18 m, a waystone 2.6 m. Poly Haven / ambientCG CC0 PBR sets at 1K, tiled
  with macro variation; no flat untextured greybox left visible in a fixed view.
- Fog always on (depth + height), sky a soft overcast gradient, sun low and pale; glow on emissives only.

### World kit (iteration 5, "World A": Thistlecombe)
- `game/scripts/world/world_kit.gd` (class WorldKit) turns the CC0 kit models in `game/assets/world/kit/` into set
  pieces: `WorldKit.spawn(parent, "house_1", pos, yaw_deg, size, {"roof": "thatch", "lit": true})` replaces every
  material slot of the flat-colour kit (Plaster, Wood, RoofTiles, Stone, Windows ...) with a Poly Haven surface and
  adds a box collider; `WorldKit.tree()` / `bush()` add bark and a crown of swaying leaf cards scattered on the kit's
  crown blob; `lantern_post()`, `washing_line()`, `stone_wall()`, `box()`, `signpost()` (finger post with a
  painted board) and `track()` (worn cart track over any ground, shader `world_track`) are our own small pieces.
- Surfaces need **no UVs**: `shaders/world_surface.gdshader` maps by world position along the face's main axis
  (face normal from screen derivatives), with roughness in the albedo alpha, grime rising from the ground, large-scale
  colour variation and moss on up-facing parts. Kit scale: houses x2.6, props x2.4-3.6, trees x2.6-4.2
  (check with the 1.7 m posts in `tools/assets/look.sh <out> world`).
- Ground: `shaders/world_terrain.gdshader` blends grass / dirt / cobbles by a mask painted in code
  (`ThistlecombeSet.ground_at(x, z)`: x = cobbles, y = dirt, z = shade under houses). The same function decides where
  grass tufts and wildflowers (two MultiMeshes, `world_foliage` / `world_flower` shaders) may grow.
- Light (re-graded 4 Dec, par-hub, towards "washed, melancholy, soft"): Poly Haven overcast sky as panorama
  (ambient 0.92 + reflections from it), a weak pale sun from the south-east (energy 1.08, one orthogonal shadow map
  over 44 m, blur 2.4), cool blue-grey haze (density 0.0072), filmic tonemap, contrast 1.04, **saturation 0.8**, glow
  on lit windows and lanterns. Greens are olive / sage / turning ochre (tree tints in `_green`, grass tint in
  `_ground` and `_grass`), never lawn green. Cobbles are sampled at 0.92 per metre (`cobble_scale`).
- **Batching (4 Dec, par-hub):** `ThistlecombeSet.build()` ends with `WorldBatch.bake(set_root, 32)`
  (`scripts/world/world_batch.gd`): every static mesh surface that shares a material object and a 32 m ground cell
  is merged into one "Batch" mesh under `Village/Batches`; the kit nodes stay (metas, groups, colliders, lights) but
  lose their mesh (meta `batched_surfaces`). Opt out with `node.set_meta("no_batch", true)` (moving parts such as
  the mill sails, object-space shaders such as the washing); `set_meta("batch_as", [material, Color])` swaps the
  material and bakes a colour into the vertices (all tree crowns and bushes share one white leaf material, the tint
  is per vertex). Our world shaders work from world positions, so merged meshes look the same. Anything added to
  the Village after `build()` is not batched. `PALE_NO_BATCH=1` in the environment turns it off for comparisons;
  `tools/assets/look.sh <out> perf` prints draw calls per view and a surface census (`dev/perf_hub.gd`).
- Tree crowns: `tools/assets/make_leaf_card.py` paints one solid clump of broad leaves (`leaf_card.webp`); crowns use
  fewer, larger cards (170 near / 70 far) and the foliage shader's `far_solid` lowers the alpha cut-off with
  distance, so far crowns stay whole instead of dithering.
- Washing lines: the rope sags, all sheets of a line are one mesh hanging from it in folds (dye per vertex, weave
  from the linen set's light and dark only, `world_cloth` with `weave = 1`).
- The Pale: `WorldKit.pale_x / pale_w` (set before building) make every surface, the ground, grass and trees drain
  to paper white west of that line; `shaders/world_veil.gdshader` is the soft white curtain behind it.
- Textures are lossy WebP with hand-written `.import` files (`tools/assets/build_world.py` writes them; fetch the
  sources with `tools/assets/fetch_world.py`). To use a set elsewhere: `WorldKit.surface("stone", 0.5, tint, opts)`.

### World B sets (parallel sprint 4 Dec: Saltgrass Downs + the Drowned Belfry)
- Same kit, same textures, no new download. `game/scripts/world/saltgrass_set.gd` (class SaltgrassSet, called by
  prologue.gd on main.tscn) and `game/scripts/world/belfry_set.gd` (class BelfrySet, called by belfry.gd) dress the
  two greybox scenes; the CSG boxes stay as colliders and wear `WorldKit.surface()` materials.
- Saltgrass Downs: a walled pasture on rolling downs. Terrain mesh from `SaltgrassSet.height(x, z)` (flat where
  the play space needs it, banks and hills outside, both lanes sunk between banks) with the `world_terrain` blend
  from `SaltgrassSet.ground_at()` (old paving round the waystone and in the chapel ruin, trodden dirt on the lanes
  and the fighting ground). Dry-stone walls with fallen stretches, the chapel ruin, rocks, wind-bent trees, hedges,
  saltgrass + pale flowers as two MultiMeshes. Merged static meshes via `SaltgrassSet.add_box()/commit()`.
  Light: overcast panorama, pale low sun, haze; the scene stays drained (saturation 0.3) until the waystone is lit.
- Drowned Belfry: ragged wall tops, wall piers, buttresses, mossy rubble, flagstones, timber deck, reeds outside, three bronze
  bells on a timber frame (`BelfrySet.bell_mesh()`), the altar, the vestry's table and book press, candles on
  wall shelves (wax + flames as two MultiMeshes, three small warm lights for all of them), the shaft's pilasters
  and hanging timbers. Flood water = `shaders/world_water.gdshader`
  (no textures: three rotated noise octaves for ripples and drifting scum, clearer straight down so the top-down
  camera still reads the floor); it sinks when the nave is drained. Cold blue-grey haze, candles the only warm thing.
- Look checks: `tools/assets/look.sh <out> field` and `... belfry`; `tests/worldb_test.tscn` fails if any visible
  CSG shape still has a flat material or if the sets block the walk lines.

## Technical guard-rails
- Godot 4.7.2 Compatibility renderer, web export without threads; whole build ≤ 300 MB (hard cap 500), every file < 95 MB, first load ≤ ~60 MB (Parvez, msg 36605).
- Raw downloads live outside git in `/work/pale-atlas-assets-src`; only generated/optimised files are committed.
  Rebuild everything with `tools/assets/build_all.sh`; fetch the packs with `tools/assets/itch_get.py`.
- Five fixed QA views for before/after: `?qa=arena`, `waystone`, `hub`, `belfry`, `moth` (= `boss` since art09).
