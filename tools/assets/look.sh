#!/bin/bash
# Fast look check (native Godot + Mesa llvmpipe under Xvfb, ~1-2 min) before the slow web screenshots.
# usage: tools/assets/look.sh <out_dir>          -> ig_idle.png, ig_run.png, ig_light1_contact.png ... (Teo, dev/look.gd)
#        tools/assets/look.sh <out_dir> enemies  -> en_hare_idle.png, en_moth_top.png ... (the Pale-born, dev/look_enemies.gd)
#        tools/assets/look.sh <out_dir> people   -> pp_mirela_face.png, pp_children.png ... (the cast, dev/look_people.gd)
#        tools/assets/look.sh <out_dir> clip     -> hub_fly.mp4 (6 s fly-through of the hub, dev/clip_world.gd)
#        tools/assets/look.sh <out_dir> field    -> fd_*.png (Saltgrass Downs roads + finger posts, dev/look_field.gd)
#        tools/assets/look.sh <out_dir> belfry   -> bf_*.png (the Drowned Belfry set, flooded and drained, dev/look_belfry.gd)
#        tools/assets/look.sh <out_dir> world    -> wd_hub_*.png, wd_kit_*.png (the hub + every kit piece, dev/look_world.gd)
#        tools/assets/look.sh <out_dir> stage    -> st_{before,after}_*.png + st_perf.json (bell deck + nave water, dev/look_stage.gd)
#        tools/assets/look.sh <out_dir> toproom  -> tr_off_mid, tr_{flood,hud}_{south,mid,north}.png (foci z -1.35/-9/-17), tr_var_*.png, tr_perf.json
#        tools/assets/look.sh <out_dir> toproom2 -> tr_drained_{south,mid,north,vestry}.png, tr_entrance.png, threshold variants (art18a A2f)
#                                                   (spec 17 A: then iter_17/visual/top_room_measure.py per frame)
#        tools/assets/look.sh <out_dir> fade     -> fp_*.png + fp_rects.json (camera-fade pixel proof, dev/look_fade.gd;
#                                                   then python3 tools/fade_proof.py <out_dir> <proof.png>)
cd "$(dirname "$0")/../.."
out=$(realpath "${1:-${LOOKTMP:-/tmp/look}}"); mkdir -p "$out"
scene=look; pre=ig
[ "$2" = "people" ] && { scene=look_people; pre=pp; }
[ "$2" = "enemies" ] && { scene=look_enemies; pre=en; }
[ "$2" = "world" ] && { scene=look_world; pre=wd; }
[ "$2" = "field" ] && { scene=look_field; pre=fd; }
[ "$2" = "packs" ] && { scene=look_packs; pre=pk; }   # art22 P1: the field packs waiting / woken + perf (dev/look_packs.gd)
[ "$2" = "belfry" ] && { scene=look_belfry; pre=bf; }
[ "$2" = "fade" ] && { scene=look_fade; pre=fp; }
[ "$2" = "stage" ] && { scene=look_stage; pre=st; }   # art16a: deck stage + nave water, before/after (dev/look_stage.gd)
[ "$2" = "toproom" ] && { scene=look_toproom; pre=tr; }   # art17a: the Belfry as a top-down room from MAIN 17's camera (dev/look_toproom.gd)
[ "$2" = "toproom2" ] && { scene=look_toproom; pre=tr; }   # art18a A2f: drained room, vestry, entrance, threshold variants (same scene, 2nd half)
extra=""; case "$2" in toproom|toproom2) extra="$2";; esac   # art18a: look_toproom reads its half from the 2nd user arg
[ "$2" = "perf" ] && { scene=perf_hub; pre=pf; }   # hub draw calls / tris per view + surface census (dev/perf_hub.gd)
if [ "$2" = "clip" ]; then   # fly-through of the hub -> <out>/hub_fly.mp4 (dev/clip_world.gd, ~3 min)
  rm -f "$out"/f_*.png
  godot --headless --path game --import > ${LOOKTMP:-/tmp/look}_import.log 2>&1
  LIBGL_ALWAYS_SOFTWARE=1 timeout 600 xvfb-run -a -s "-screen 0 960x540x24" godot --path game --rendering-driver opengl3 \
    --resolution 960x540 --fixed-fps 20 res://dev/clip_world.tscn -- "$out" > ${LOOKTMP:-/tmp/look}.log 2>&1
  ffmpeg -y -loglevel error -framerate 20 -i "$out/f_%04d.png" -c:v libx264 -pix_fmt yuv420p -crf 23 "$out/hub_fly.mp4" && rm -f "$out"/f_*.png
  echo LOOKDONE >> ${LOOKTMP:-/tmp/look}.log
  exit 0
fi
rm -f "$out"/${pre}_*.png
godot --headless --path game --import > ${LOOKTMP:-/tmp/look}_import.log 2>&1
for try in 1 2 3; do   # llvmpipe sometimes dies in the first frames; retry
  LIBGL_ALWAYS_SOFTWARE=1 timeout 240 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
    --resolution 1280x720 --fixed-fps 30 res://dev/$scene.tscn -- "$out" $extra > ${LOOKTMP:-/tmp/look}.log 2>&1
  [ -s "$out/${pre}_end.png" ] && break
done
echo LOOKDONE >> ${LOOKTMP:-/tmp/look}.log
