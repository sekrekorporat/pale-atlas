#!/bin/bash
# Rebuild every generated character/animation asset from the raw CC0 packs in $SRC (see README.md).
set -e
cd "$(dirname "$0")/../.."
SRC=${SRC:-/work/pale-atlas-assets-src}
BODY="$SRC/ubc/Universal Base Characters[Standard]/Base Characters/Godot - UE/Superhero_Male_FullBody.gltf"
python3 tools/assets/make_details.py game/assets/characters/shared
# the cast: one recipe per human, all on the same 65-bone rig (male or female base body, see "body" in the recipe)
for who in teo mirela oona pip wren; do
  python3 tools/assets/build_character.py tools/assets/recipes/$who.json game/assets/characters/$who
done
# ADDUCT: hanging arms pulled in by 65 % of their sideways angle in idle/locomotion clips (see build_anims.py)
ADDUCT=${ADDUCT:-0.65} python3 tools/assets/build_anims.py "$BODY" game/assets/characters/anims/humanoid_anims \
  "$SRC/ual1/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb:Idle_Loop,Walk_Loop,Jog_Fwd_Loop,Sprint_Loop,Jump_Start,Jump_Loop^Jog_Fwd_Loop@0.20@0.85,Jump_Land,Roll,Hit_Chest,Hit_Head,Death01,Sword_Attack,Sword_Idle,Idle_Talking_Loop,Sitting_Idle_Loop,Sitting_Talking_Loop,Interact,Spell_Simple_Shoot,Idle_Torch_Loop,Walk_Formal_Loop" \
  "$SRC/ual2/Universal Animation Library 2[Standard]/Unreal-Godot/UAL2_Standard.glb:Sword_Regular_A,Sword_Regular_A_Rec,Sword_Regular_B,Sword_Regular_B_Rec,Sword_Regular_C,Sword_Dash,Hit_Knockback,Idle_Lantern_Loop,Idle_FoldArms_Loop,Idle_No_Loop,Yes"
# Textures: VRAM-compressed + mipmaps (needs the .import files; on a fresh clone run `godot --headless --path game --import` once first)
python3 tools/assets/fix_imports.py game/assets/characters
