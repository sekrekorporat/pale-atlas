#!/bin/bash
# Fast look check (native Godot + Mesa llvmpipe under Xvfb, ~1 min) before the slow web screenshots.
# usage: tools/assets/look.sh <out_dir>     -> ig_idle.png, ig_run.png, ig_light1.png, ig_heavy.png, ig_roll.png ...
cd "$(dirname "$0")/../.."
out=$(realpath "${1:-/tmp/look}"); mkdir -p "$out"; rm -f "$out"/ig_*.png
godot --headless --path game --import > /tmp/look_import.log 2>&1
for try in 1 2 3; do   # llvmpipe sometimes dies in the first frames; retry
  LIBGL_ALWAYS_SOFTWARE=1 timeout 240 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
    --resolution 1280x720 --fixed-fps 30 res://dev/look.tscn -- "$out" > /tmp/look.log 2>&1
  [ -s "$out/ig_end.png" ] && break
done
echo LOOKDONE >> /tmp/look.log
