# Credits and licences

- Engine: Godot Engine 4.7.2 (MIT), godotengine.org.
- Code, story, level greybox: original, made for this project.
- Music: original compositions for this project (music/src/*.py). Since art loop 6 ("Music A") every cue is rendered
  by our own sampler (`music/src/palesampler.py`, numpy) from real recorded instruments and voices, all **CC0**:
  - **VSCO 2: Community Edition** (orchestra: strings, brass, woodwinds, harp, piano, glockenspiel, timpani and
    percussion) by Versilian Studios LLC / Sam Gossner, licence **CC0 1.0**, https://github.com/sgossner/VSCO-2-CE
    (https://versilian-studios.com/vsco-community/).
  - Choir: **"Choir Full Octave wExample.wav"** by BaDoink (a real choir, one sung note per pitch), licence
    **CC0 1.0**, https://freesound.org/people/BaDoink/sounds/534114/. Our choir sections (women, men an octave lower)
    are built from these notes.
  - Men's voices: **"CRWDSing_Uh Vowel Sung Near F 02_ShaneVincent_GSC24_XY-AKG214-96k.wav"** by ShangusBurger
    (Shane Vincent; a crowd singing one vowel), licence **CC0 1.0**,
    https://freesound.org/people/ShangusBurger/sounds/763914/.
  - Solo voice: **"high note.aiff"** and **"female e reverb loop.aiff"** by bevibeldesign (two held notes of one
    singer, a high G and an E), both licence **CC0 1.0**, https://freesound.org/people/bevibeldesign/sounds/315942/
    and https://freesound.org/people/bevibeldesign/sounds/315856/ (licence re-checked on the page 4 Dec 2026). The solo
    lines are these two notes moved to each pitch; the songs keep the line within 4 semitones of a sung note.
  - Tools only (nothing of them ships): Rubber Band 3.3 (GPL) to stretch and re-pitch the voice notes
    (`music/src/build_voices.py`), ffmpeg. The hall reverb is a synthesised impulse response (our own code).
  - Test material, NOT in the game (art loop 8): sfizz (BSD-2-Clause) as a second sample player; **VCSL** by
    Versilian Studios / Sam Gossner, **CC0 1.0**, https://github.com/sgossner/VCSL (Kawai grand, folk harp, tenor
    recorder, frame drum); **Salamander Grand Piano V3** by Alexander Holm (sfz by kinwie), **CC BY 3.0**,
    https://github.com/sfzinstruments/SalamanderGrandPiano, heard only in the listening clip "title D" posted to the
    group. If a shipped cue ever uses the Salamander piano, move it up into the shipped list and add it to the
    in-game credits (attribution is required).
  - No General MIDI soundfont is used any more (FluidR3_GM / FluidSynth rendered the cues until art loop 5).
  - No singer is cloned or imitated and no voice model is used: the choir and solo parts are the recordings above,
    played back note by note.
- Ambience and stingers (art loop 12): **generated with Stable Audio Open Small by Stability AI**, licence
  **Stability AI Community License** (https://stability.ai/license; copy in `music/gen/STABILITY_AI_COMMUNITY_LICENSE.txt`).
  **Powered by Stability AI.** Notice: "This Stability AI Model is licensed under the Stability AI Community License,
  Copyright © Stability AI Ltd. All Rights Reserved". Model: https://huggingface.co/stabilityai/stable-audio-open-small,
  run on our own CPU from the unchanged-weights ONNX export https://huggingface.co/atauser001/stable-audio-open-small-onnx
  (export by atauser001; tokenizer from google-t5/t5-base, Apache-2.0). The model itself is NOT shipped or re-hosted;
  only the generated audio is (`game/audio/amb/*.ogg`: area beds for the Saltgrass Downs and Thistlecombe, a bell
  stinger and a shimmer stinger, the shimmer re-made in art loop 14; and, from art loop 14, the sound effects
  `game/audio/sfx/flare.ogg` and `step_grass_1.ogg`; from art loop 15 the art-loop-14 hit thump is one layer of
  `hit_pale_1/2/3.ogg`, and the Belfry bed `amb_belfry_a.ogg` / `amb_belfry_b.ogg` is the Downs bed processed for the
  Belfry interior by `music/gen/make_belfry.py`). Under the licence we own the outputs; this free, unpaid game
  is a non-commercial use (licence section 2). If the game is ever sold or monetised, the licence requires a free
  registration at https://stability.ai/community-license first (section 3, revenue under US$1M). Prompts describe
  sound only (no names of games, composers or performers); prompts, seeds and build steps: `music/gen/README.md`.
- Sound effect recordings by **Gravity Sound** (https://www.gravitysound.studio/), licence **CC BY 4.0**
  (https://creativecommons.org/licenses/by/4.0/), from Wikimedia Commons (art loop 15). Changes: trimmed and layered
  (cut, filtered, levelled, limited, mixed with our own noise layer) by `music/gen/build_hits.py` / `build_steps.py`:
  - "Hit 1 (Gravity Sound).wav", https://commons.wikimedia.org/wiki/File:Hit_1_(Gravity_Sound).wav — trimmed and layered into `hit_pale_1/2/3.ogg`.
  - "Hit 3 (Gravity Sound).wav", https://commons.wikimedia.org/wiki/File:Hit_3_(Gravity_Sound).wav — trimmed and layered into `hit_pale_1/2/3.ogg`, `hurt_teo_2.ogg`.
  - "Hit 2 (Gravity Sound).wav", https://commons.wikimedia.org/wiki/File:Hit_2_(Gravity_Sound).wav — trimmed and layered into `hurt_teo_1/2/3.ogg`.
  - "Punch Flesh (Gravity Sound).mp3", https://commons.wikimedia.org/wiki/File:Punch_Flesh_(Gravity_Sound).mp3 — trimmed and layered into `hurt_teo_1/2/3.ogg`.
  - "Walking on grass (Gravity Sound).wav", https://commons.wikimedia.org/wiki/File:Walking_on_grass_(Gravity_Sound).wav — three single steps cut,
    high-passed and levelled: `step_grass_2/3/4.ogg`. (Round 16 also low-passed them into the wading steps; since round 17 the
    wading steps come from the Yo Frankie! recording below.) Round 19: those steps (and the SAO `step_grass_1.ogg`) layered
    into the landings `land_grass_1/2.ogg` (`music/gen/build_steps.py land`: take A + take B 22 ms later + take A at varispeed 0.8;
    since round 20 with a low body from "Step Indoors" below and the varispeed layer at -9 dB).
  - "Step Indoors (Gravity Sound).mp3", https://commons.wikimedia.org/wiki/File:Step_Indoors_(Gravity_Sound).mp3 — cut three ways, high-passed,
    high shelf +4…+9 dB at 2 kHz, levelled (round 15); since round 16 the body layer under the stone steps
    (`step_stone_1..4.ogg`, at -9 / -10 dB under the "Walking in sandals" click). Round 20: two of those body cuts, low-passed
    at 400 Hz, -8 dB under take A, are the low body of the grass landings `land_grass_1/2.ogg` (`build_steps.py land`).
  - "Walking in sandals (Gravity Sound).wav", https://commons.wikimedia.org/wiki/File:Walking_in_sandals_(Gravity_Sound).wav —
    four single steps cut, high-passed, limited, layered over the Step Indoors body: `step_stone_1/2/3/4.ogg` (round 16).
    Round 19: the stone steps (this click + the Step Indoors body) layered into the landings `land_stone_1/2.ogg` (`build_steps.py land`).
  - "Dropping rocks on ground (Gravity Sound).wav", https://commons.wikimedia.org/wiki/File:Dropping_rocks_on_ground_(Gravity_Sound).wav —
    rumble: debris layer from Dropping rocks on ground (cut 0.12–0.82 s, high-passed 300 Hz, faded, levelled) added on top of
    the synthesised deck-collapse rumble in `rumble.ogg` by `music/gen/stage_sfx.py` (round 17).
  - "Sword 10 (Gravity Sound).mp3", https://commons.wikimedia.org/wiki/File:Sword_10_(Gravity_Sound).mp3 — swish layer
    high-passed (2.5 kHz), pitched (varispeed 0.85–1.07), faded, levelled, on top of the synthesised swings
    `swing_light_1/2/3.ogg` and `swing_heavy.ogg` by `music/gen/whoosh.py layer` (round 18).
- **"Water Step Splashes (Yo Frankie!)"** by the **Blender Foundation** (Yo Frankie! open game project), licence
  **CC BY 3.0** (https://creativecommons.org/licenses/by/3.0/), https://opengameart.org/content/water-step-splashes-yo-frankie —
  the wading steps in the flooded Belfry, `game/audio/sfx/step_wade_1/2/3/4.ogg` (round 17): four cuts, high-passed, levelled,
  limited (`music/gen/build_steps.py wade`). Round 19: those wading steps layered into the landings `land_wade_1/2.ogg`
  (`build_steps.py land`: take A + take B 22 ms later + take A at varispeed 0.8, levelled, limited).
- The hub's life layer `game/audio/amb/amb_hub_life_1.ogg` (round 20, `music/gen/build_hub_life.py`: a 36 s loop played
  12 dB under the Thistlecombe bed) is made from two field recordings on Wikimedia Commons:
  - **"Restaurant ambience"** by **stephan** (PDSounds no. 274), **public domain**,
    https://commons.wikimedia.org/wiki/File:Restaurant_ambience.ogg — 38 s of the crowd, band-passed 150–750 Hz until no
    word can be made out, level-ridden, crossfaded into a loop.
  - **"Hammer and nails (Antti Luode)"** by **Antti Luode**, licence **CC BY 3.0**
    (https://creativecommons.org/licenses/by/3.0/), https://commons.wikimedia.org/wiki/File:Hammer_and_nails_(Antti_Luode).mp3 —
    three short groups of knocks, band-passed 200–1800 Hz with a short room tail (a hammer somewhere down the street).
- Shot sounds `orb_fire_1/2/3.ogg` (a Smudge's volley) and `orb_pop_1/2/3/4.ogg` (the sword cutting a shot): synthesised for this
  game by `music/gen/stage_sfx.py` (our own code, no samples; rounds 17–18).
- Enemy wind-up sounds `tell_1/2/3.ogg` (art loop 21, the soft rising "inhale" heard when an enemy's pink tell lights up):
  synthesised for this game by `music/gen/build_tell.py` (gliding inharmonic glass partials + band noise; our own code, no
  samples, no model).
  The short noise "dust" layer in the hits and hurts is our own (band-passed noise, `build_hits.py`).
- Sword swings and the dodge roll (art loop 14, `game/audio/sfx/swing_light_1.ogg`, `swing_light_2.ogg`, `swing_heavy.ogg`,
  `roll_cloth.ogg`): our own,
  synthesised from filtered noise by `music/gen/whoosh.py` (no samples, no model). The burn-away of a defeated
  Pale-born (art loop 15, `game/audio/sfx/burn_away.ogg`): our own, filtered noise and crackle by `music/gen/burn_away.py`.
  The stage sounds (art loop 16, `game/audio/sfx/area.ogg`, `rumble.ogg`, `unravel.ogg`: area-card chime, deck collapse,
  the Cantor's end): synthesised for this game by `music/gen/stage_sfx.py` (additive bells, filtered noise, plucked threads; no samples, no model;
  since round 17 the rumble also carries the Gravity Sound debris layer listed above).
- External assets (add each one here: what, author, URL, licence; CC0, CC-BY or our own; each one also goes into the in-game credits, `game/scripts/ui/title_screen.gd` CREDITS_TEXT):
  - **Universal Base Characters [Standard]** by Quaternius, https://quaternius.com/packs/universalbasecharacters.html
    (download: https://quaternius.itch.io/universal-base-characters), licence **CC0 1.0**. Used: male and female base bodies
    ("Superhero_Male_FullBody", "Superhero_Female_FullBody"), eyes, eyebrows, skin/eye/hair textures (resized,
    retouched: stubble painted out, age lines painted in), hairstyles "SimpleParted", "BuzzedFemale", "Long" and
    "Buns", the 65-bone rig. Modified by `tools/assets/build_character.py` (slimmed, face reshaped, skin under
    clothes removed, own generated clothes) into `game/assets/characters/{teo,mirela,oona,pip,wren}/` and
    `game/assets/characters/shared/folk_*`.
  - **Universal Animation Library [Standard]** by Quaternius, https://quaternius.com/packs/universalanimationlibrary.html
    (download: https://quaternius.itch.io/universal-animation-library), licence **CC0 1.0**. Used: 20 clips (idle, walk,
    jog, sprint, jump, roll, hits, death, sword attack, sitting/talking), retargeted by `tools/assets/build_anims.py`
    into `game/assets/characters/anims/`.
  - **Universal Animation Library 2 [Standard]** by Quaternius, https://quaternius.com/packs/universalanimationlibrary2.html
    (download: https://quaternius.itch.io/universal-animation-library-2), licence **CC0 1.0**. Used: 11 clips (sword
    combo A/B/C + recoveries, sword dash, knockback, lantern / folded-arms idles, yes/no), same retarget.
  - Teo's clothes (jacket, trousers, boots, belt, bracers, scarf), the wickblade and the courier lantern: our own,
    generated in code (`tools/assets/build_character.py`, `game/scripts/actors/wickblade.gd`).
  - Cloth weave and leather grain detail textures (`game/assets/characters/shared/detail_*.png`): our own,
    generated in code (`tools/assets/make_details.py`), no external source.
  - **Medieval Village Pack** by Quaternius, https://quaternius.com/packs/medievalvillage.html, licence **CC0 1.0**
    (GLB copies taken from the mirror github.com/trebeljahr/quaternius-showcase `public/glb/medieval_village_pack/`).
    Used (art05, the Thistlecombe set): House_1..4, Inn, Blacksmith, Stable, Mill, Bell_Tower, Well, MarketStand_1, MarketStand_2, Bags, Bonfire, Cart, Barrel, Crate, Fence,
    Bench_1, Hay, in `game/assets/world/kit/`. Geometry unchanged; every flat-colour material is replaced at load by
    our surface shader (`game/scripts/world/world_kit.gd`).
  - **Ultimate Nature Pack** by Quaternius, https://quaternius.com/packs/ultimatenature.html, licence **CC0 1.0**
    (same mirror, `public/glb/nature_pack/`). Used: CommonTree_1, CommonTree_3, Bush_1, Bush_2, Rock_1, Rock_4,
    Rock_Moss_2 in `game/assets/world/kit/`; trunks re-surfaced, crowns covered with our own leaf cards.
  - **Poly Haven** textures, https://polyhaven.com, licence **CC0 1.0** (all Poly Haven assets). 1K albedo + normal
    + roughness, packed by `tools/assets/build_world.py` into `game/assets/world/tex/<name>_ar.webp` (colour +
    roughness in alpha) and `<name>_n.webp`:
    - plaster: "Worn Plaster Wall" by Dimitrios Savva, https://polyhaven.com/a/worn_plaster_wall
    - stone: "Rustic Stone Wall" by Dimitrios Savva, https://polyhaven.com/a/rustic_stone_wall
    - cobble: "Cobblestone 05" by Rob Tuytel, https://polyhaven.com/a/cobblestone_05
    - slate: "Roof Slates 02" by Rob Tuytel, https://polyhaven.com/a/roof_slates_02
    - thatch: "Thatch Roof Angled" by Rob Tuytel and Dimitrios Savva, https://polyhaven.com/a/thatch_roof_angled
    - beam: "Dark Wooden Planks" by Amal Kumar, https://polyhaven.com/a/dark_wooden_planks
    - planks: "Weathered Brown Planks" by Dimitrios Savva and Rico Cilliers, https://polyhaven.com/a/weathered_brown_planks
    - grass: "Leafy Grass" by Charlotte Baglioni, https://polyhaven.com/a/leafy_grass
    - dirt: "Stony Dirt Path" by eye-candy.xyz, https://polyhaven.com/a/stony_dirt_path
    - bark: "Bark Brown 02" by Rob Tuytel, https://polyhaven.com/a/bark_brown_02
    - linen: "Rough Linen" by colormass and Rico Cilliers, https://polyhaven.com/a/rough_linen
  - **Poly Haven** HDRI "Overcast Soil (Pure Sky)" by Jarod Guest and Sergej Majboroda,
    https://polyhaven.com/a/overcast_soil_puresky, licence **CC0 1.0**. Tonemapped 4096x2048 as
    `game/assets/world/tex/sky_overcast.webp` (the hub's sky).
  - Leaf card and grass card textures (`game/assets/world/tex/leaf_card.webp`, `grass_card.webp`): our own, drawn in
    code by `tools/assets/build_world.py`. Lantern posts, washing lines, shop sign, dry-stone walls, terrain, grass
    and wildflower fields: our own, built in code (`game/scripts/world/`).
  - **World B sets** (parallel sprint, 4 Dec): Saltgrass Downs (`game/scripts/world/saltgrass_set.gd`) and the Drowned
    Belfry (`game/scripts/world/belfry_set.gd`) use only the assets already listed above (Quaternius Ultimate Nature
    Pack rocks, trees and bushes, CC0; the Poly Haven stone, cobble, dirt, grass, planks and beam sets and the
    "Overcast Soil" sky, CC0). Terrain, dry-stone walls, the chapel ruin, the waystone, flood water
    (`game/shaders/world_water.gdshader`), candles, bells, rubble and timbers: our own, built in code. No new download.
