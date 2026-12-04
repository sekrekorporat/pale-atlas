#!/bin/bash
# Fast look check (native Godot + Mesa llvmpipe under Xvfb, ~1-2 min) before the slow web screenshots.
# usage: tools/assets/look.sh <out_dir>          -> ig_idle.png, ig_run.png, ig_light1_contact.png ... (Teo, dev/look.gd)
#        tools/assets/look.sh <out_dir> enemies  -> en_hare_idle.png, en_moth_top.png ... (the Pale-born, dev/look_enemies.gd)
#        tools/assets/look.sh <out_dir> people   -> pp_mirela_face.png, pp_children.png ... (the cast, dev/look_people.gd)
#        tools/assets/look.sh <out_dir> world    -> wd_hub_*.png, wd_kit_*.png (the hub + every kit piece, dev/look_world.gd)
cd "$(dirname "$0")/../.."
out=$(realpath "${1:-/tmp/look}"); mkdir -p "$out"
scene=look; pre=ig
[ "$2" = "people" ] && { scene=look_people; pre=pp; }
[ "$2" = "enemies" ] && { scene=look_enemies; pre=en; }
[ "$2" = "world" ] && { scene=look_world; pre=wd; }
rm -f "$out"/${pre}_*.png
godot --headless --path game --import > /tmp/look_import.log 2>&1
for try in 1 2 3; do   # llvmpipe sometimes dies in the first frames; retry
  LIBGL_ALWAYS_SOFTWARE=1 timeout 240 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
    --resolution 1280x720 --fixed-fps 30 res://dev/$scene.tscn -- "$out" > /tmp/look.log 2>&1
  [ -s "$out/${pre}_end.png" ] && break
done
echo LOOKDONE >> /tmp/look.log
