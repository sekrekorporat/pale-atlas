#!/bin/bash
# Three native 1280x720 frames of the wayfinding package (art13 side a): wf_edge, wf_front, wf_map.
# Compatibility renderer on Mesa llvmpipe under Xvfb. Usage (from the repo root, through the heavy lock):
#   flock /work/pale-atlas-ops/heavy.lock game/dev/look_wayfinder.sh <out_dir> [wf_map]
#   then: python3 game/dev/look_wayfinder_measure.py <out_dir>
# Needs an imported project (godot --headless --path game --import). Own XDG_DATA_HOME: never shares the save.
cd "$(dirname "$0")/../.."
out=$(realpath "${1:-/tmp/look_wayfinder}"); mkdir -p "$out"
export XDG_DATA_HOME="$(mktemp -d "${TMPDIR:-/tmp}/look_wf.XXXXXX")"
only="${2:-}"   # optional: "wf_map" renders the map frame alone (keeps the other two)
if [ "$only" = "wf_map" ]; then rm -f "$out"/wf_map.png; else rm -f "$out"/wf_edge.png "$out"/wf_front.png "$out"/wf_map.png; fi
for try in 1 2; do   # llvmpipe sometimes dies in the first frames: retry once, only after an early death (hold <= 6 min)
  LIBGL_ALWAYS_SOFTWARE=1 timeout 300 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
    --resolution 1280x720 --fixed-fps 30 res://dev/look_wayfinder.tscn -- "$out" $only > "$out/look_wayfinder${only:+_$only}.log" 2>&1
  [ -s "$out/wf_map.png" ] && break
  [ "$SECONDS" -gt 60 ] && break
done
rm -rf "$XDG_DATA_HOME"
grep "look_wayfinder " "$out/look_wayfinder${only:+_$only}.log"
[ -s "$out/wf_map.png" ] && echo "saved $out/wf_*.png" || { echo "frames missing; log:"; tail -20 "$out/look_wayfinder${only:+_$only}.log"; exit 1; }
