# Credits and licences

- Engine: Godot Engine 4.7.2 (MIT), godotengine.org.
- Code, story, level greybox: original, made for this project.
- Music: original compositions for this project (music/src/*.py), rendered with:
  - FluidSynth (LGPL-2.1, fluidsynth.org) as a tool only; nothing of it ships in the game.
  - Soundfont **FluidR3_GM.sf2** by Frank Wen and contributors, Debian package `fluid-soundfont-gm`, licence MIT
    (https://packages.debian.org/stable/fluid-soundfont-gm). Rendered audio made with it is ours to ship.
- External assets (add each one here: what, author, URL, licence; CC0 or our own only):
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
