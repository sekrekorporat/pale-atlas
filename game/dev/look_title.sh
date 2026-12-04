#!/bin/bash
# One native 1280x720 frame of the title scene (art12 side a), Compatibility renderer on Mesa llvmpipe under Xvfb.
# usage (from the repo root, through the heavy lock):
#   flock /work/pale-atlas-ops/heavy.lock game/dev/look_title.sh <out_dir> [name]   -> <out_dir>/<name>.png
#   then: python3 game/dev/look_title_measure.py <out_dir>/<name>.png
# Needs an imported project (godot --headless --path game --import). Own XDG_DATA_HOME: never shares the save.
cd "$(dirname "$0")/../.."
out=$(realpath "${1:-/tmp/look_title}"); mkdir -p "$out"
name="${2:-title_native}"
export XDG_DATA_HOME="$(mktemp -d "${TMPDIR:-/tmp}/look_title.XXXXXX")"
rm -f "$out/$name.png"
for try in 1 2 3; do   # llvmpipe sometimes dies in the first frames; retry
  LIBGL_ALWAYS_SOFTWARE=1 timeout 180 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
    --resolution 1280x720 --fixed-fps 30 res://dev/look_title.tscn -- "$out" "$name" > "$out/$name.log" 2>&1
  [ -s "$out/$name.png" ] && break
done
rm -rf "$XDG_DATA_HOME"
[ -s "$out/$name.png" ] && echo "saved $out/$name.png" || { echo "no frame; log:"; tail -20 "$out/$name.log"; exit 1; }
