#!/bin/bash
# Native 1280x720 frames of the HUD package (art14 side a): hud_hub, hud_downs, hud_belfry, hud_boss, hud_map,
# hud_map_quests. Compatibility renderer on Mesa llvmpipe under Xvfb. Usage (from the repo root, through the queue):
#   /work/pale-atlas-ops/heavyq side_a -- game/dev/look_wayfinder.sh <out_dir> [hub|downs|belfry|boss|map]
#   then: python3 game/dev/look_wayfinder_measure.py <out_dir>
# Needs an imported project (godot --headless --path game --import). Own XDG_DATA_HOME: never shares the save.
cd "$(dirname "$0")/../.."
out=$(realpath "${1:-/tmp/look_wayfinder}"); mkdir -p "$out"
export XDG_DATA_HOME="$(mktemp -d "${TMPDIR:-/tmp}/look_wf.XXXXXX")"
only="${2:-}"   # optional: render one group alone (hub, downs, belfry, boss, map, menu)
last=hud_map_quests; case "$only" in hub) last=hud_hub;; downs) last=hud_downs;; belfry) last=hud_belfry;; boss) last=boss_line;; menu) last=menu_options;; esac
rm -f "$out/$last.png"
for try in 1 2; do   # llvmpipe sometimes dies in the first frames: retry once, only after an early death (hold <= 7 min)
  LIBGL_ALWAYS_SOFTWARE=1 timeout 380 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
    --resolution 1280x720 --fixed-fps 30 res://dev/look_wayfinder.tscn -- "$out" $only > "$out/look_wayfinder${only:+_$only}.log" 2>&1
  [ -s "$out/$last.png" ] && break
  [ "$SECONDS" -gt 60 ] && break
done
rm -rf "$XDG_DATA_HOME"
grep "look_wayfinder \|SCRIPT ERROR\|ERROR:" "$out/look_wayfinder${only:+_$only}.log" | head -20
[ -s "$out/$last.png" ] && echo "saved $out/hud_*.png" || { echo "frames missing; log:"; tail -20 "$out/look_wayfinder${only:+_$only}.log"; exit 1; }
