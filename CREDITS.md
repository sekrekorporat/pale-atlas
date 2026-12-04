# Credits and licences

- Engine: Godot Engine 4.7.2 (MIT), godotengine.org.
- Code, story, level greybox: original, made for this project.
- Music: original compositions for this project (music/src/*.py), rendered with:
  - FluidSynth (LGPL-2.1, fluidsynth.org) as a tool only; nothing of it ships in the game.
  - Soundfont **FluidR3_GM.sf2** by Frank Wen and contributors, Debian package `fluid-soundfont-gm`, licence MIT
    (https://packages.debian.org/stable/fluid-soundfont-gm). Rendered audio made with it is ours to ship.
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
