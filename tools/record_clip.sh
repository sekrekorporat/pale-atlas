#!/usr/bin/env bash
# Record a gameplay clip with Godot Movie Maker (offline render at a fixed frame rate, so it is smooth even though
# this machine renders in software at ~3 fps). Needs: xvfb (apt), Mesa llvmpipe, ffmpeg.
#   tools/record_clip.sh <demo> [out_dir] [qa_flag]
# demos (game/scripts/qa/demo_driver.gd): title_hub, combat, waystone, belfry, moth, shaft
# Writes <out_dir>/<demo>.mp4 (1280x720, 30 fps, H.264 yuv420p + AAC, faststart) and <demo>.log.
# HEADLESS=1 runs the demo without rendering (fast, to debug a timeline: prints the "[demo t] ..." notes).
# art23 P1.4: CLIP_RES=640x360 CLIP_FPS=15 record small (round 22's 1280x720 take gave 10 s in a 470 s hold);
# CLIP_QUIT = frames before Godot quits (default 1500; the demos quit by themselves when done).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEMO="${1:?demo name}"
OUT="${2:-$ROOT/build/clips}"
case "$DEMO" in
  title_hub) QA="" ;;
  combat) QA="qa=arena" ;;
  waystone) QA="qa=field" ;;
  belfry) QA="qa=belfry" ;;
  moth|boss|shaft|stage16|wayout) QA="qa=moth" ;;  # art21: wayout too (without it the demo has no Belfry)
  *) QA="${3:-}" ;;
esac
[ -n "${3:-}" ] && QA="$3"
mkdir -p "$OUT"
GODOT="${GODOT:-godot}"
if [ "${HEADLESS:-0}" = 1 ]; then
  exec "$GODOT" --headless --path "$ROOT/game" --fixed-fps 30 --quit-after 2400 -- $QA "demo=$DEMO"
fi
AVI="$OUT/$DEMO.avi"
RES="${CLIP_RES:-1280x720}"
FPS="${CLIP_FPS:-30}"
QUIT="${CLIP_QUIT:-1500}"
# Godot under Xvfb sometimes dies in the first frames ("caller thread can't call propagate_notification", signal 11),
# mostly when another instance starts at the same moment: record one clip at a time and retry.
for try in 1 2 3 4; do
  rm -f "$AVI"
  LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path "$ROOT/game" \
    --rendering-driver opengl3 --write-movie "$AVI" --fixed-fps "$FPS" --resolution "$RES" --quit-after "$QUIT" \
    -- $QA "demo=$DEMO" > "$OUT/$DEMO.log" 2>&1 || true
  grep -q "Done recording movie" "$OUT/$DEMO.log" && break
  echo "try $try failed, again"; sleep 2
done
[ -s "$AVI" ] || { tail -20 "$OUT/$DEMO.log"; echo "no movie written"; exit 1; }
ffmpeg -y -loglevel error -i "$AVI" -vf "scale=in_range=full:out_range=tv,format=yuv420p" -color_range tv -c:v libx264 -preset medium -crf 22 \
  -c:a aac -b:a 128k -movflags +faststart "$OUT/$DEMO.mp4"
rm -f "$AVI"
ls -la "$OUT/$DEMO.mp4"
