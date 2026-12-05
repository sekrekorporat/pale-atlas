#!/bin/bash
# art19 P1: native look frames of the way out (dev/look_wayout.gd): wo_{shaft,nave,south,card,hub}.png + boxes.json.
# usage: tools/look_wayout.sh <out_dir>   (run from the repo root; heavy: through /work/pale-atlas-ops/heavyq)
# then:  python3 /work/pale-atlas-ops/loop/iter_19/visual/wayout_measure.py <out_dir>
out=$(realpath -m "$1"); mkdir -p "$out"; rm -f "$out"/wo_*.png "$out"/boxes.json
cd "$(dirname "$0")/.."
export XDG_DATA_HOME=${XDG_DATA_HOME:-/tmp/look_wayout_xdg}; mkdir -p "$XDG_DATA_HOME"
[ -d game/.godot ] || godot --headless --path game --import > /tmp/look_wayout_import.log 2>&1
for try in 1 2 3; do   # llvmpipe sometimes dies in the first frames; retry
  LIBGL_ALWAYS_SOFTWARE=1 timeout 420 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
    --resolution 1280x720 --fixed-fps 30 res://dev/look_wayout.tscn -- "$out" > "$out/look_wayout.log" 2>&1
  [ -s "$out/wo_end.png" ] && break
  [ -s "$out/boxes.json" ] && [ -s "$out/wo_south.png" ] && break   # the ruler has what it needs
done
grep "look_wayout:\|QA wayout\|SCRIPT ERROR" "$out/look_wayout.log" | head -40
