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
  `tools/assets/recipes/teo.json`). Mirela (54) and the Thistlecombe folk get their own recipes in iteration 3.
- Clothes are generated shells over the body (`tools/assets/build_character.py`): layered, practical travelling
  clothes, late-pre-industrial countryside. Cloth is matte (roughness ≥ 0.85), leather semi-gloss (≈ 0.5), metal
  only on tools. No armour plates, no capes yet (no cloth sim on web).
- Budget: ≤ 15k triangles per character, textures ≤ 1K (skin albedo/normal/roughness), garments = one PBR
  colour × an own tiling detail map (twill weave for cloth, grain for leather: `tools/assets/make_details.py`).
- Props follow bones through `Humanoid.attach(bone)`: wickblade in `hand_r`, courier lantern on `pelvis`.

## Animation
- State drives animation (`Player._animate_model`, one-shots started where the state starts). Blend 0.15–0.2 s for
  locomotion, 0.04–0.08 s into attacks/hits so input still feels instant.
- Locomotion clips are in place (no root motion); speed scales with ground speed to limit foot sliding.
- Combat windows stay authored in code (`LIGHT`/`HEAVY` tables); clips are time-fitted to them, never the reverse.

## Scenery (iterations 4–6)
- Real-world scale: doors 2.1 m, steps 0.18 m, a waystone 2.6 m. Poly Haven / ambientCG CC0 PBR sets at 1K, tiled
  with macro variation; no flat untextured greybox left visible in a fixed view.
- Fog always on (depth + height), sky a soft overcast gradient, sun low and pale; glow on emissives only.

## Technical guard-rails
- Godot 4.7.2 Compatibility renderer, web export without threads; .pck ≤ 120 MB (aim ≤ 80).
- Raw downloads live outside git in `/work/pale-atlas-assets-src`; only generated/optimised files are committed.
  Rebuild everything with `tools/assets/build_all.sh`; fetch the packs with `tools/assets/itch_get.py`.
- Five fixed QA views for before/after: `?qa=arena`, `waystone`, `hub`, `belfry`, `moth`.
