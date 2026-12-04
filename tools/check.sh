#!/usr/bin/env bash
# Headless checks: import, then run the game 300 frames and fail on any script/engine error.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
# Every Godot process of this check gets its own throw-away data dir, so user:// (the save file) is never shared
# with a game, a shot run or another check running at the same time (eval 06 MUST 1: slice_test failed once when
# another run rewrote pale_atlas_save.json). Logs are per run too.
PALE_CHECK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/pale_check.XXXXXX")"
trap 'rm -rf "$PALE_CHECK_DIR"' EXIT
export XDG_DATA_HOME="$PALE_CHECK_DIR/data"
mkdir -p "$XDG_DATA_HOME"
"$GODOT" --headless --path "$ROOT/game" --import >"$PALE_CHECK_DIR/import.log" 2>&1 || { tail -30 "$PALE_CHECK_DIR/import.log"; exit 1; }
"$GODOT" --headless --path "$ROOT/game" --fixed-fps 60 --quit-after 400 >"$PALE_CHECK_DIR/smoke.log" 2>&1 || true
if grep -E "SCRIPT ERROR|Parse Error|ERROR:" "$PALE_CHECK_DIR/smoke.log"; then echo "smoke test FAILED"; exit 1; fi
# Extra test scenes: every res://tests/*.tscn must print "PASS" and no errors.
for t in "$ROOT"/game/tests/*.tscn; do
  [ -e "$t" ] || continue
  n="res://tests/$(basename "$t")"
  # A long test asks for more frames with a first-lines comment "## check-frames: N" in its .gd (art13: the boss
  # pacing test plays two whole fights, ~26000 frames); everything else keeps the 4000-frame budget.
  frames=4000
  gd="${t%.tscn}.gd"
  if [ -f "$gd" ]; then
    f="$(head -5 "$gd" | sed -n 's/^## check-frames: *\([0-9][0-9]*\).*/\1/p' | head -1)"
    [ -n "$f" ] && frames="$f"
  fi
  out="$("$GODOT" --headless --path "$ROOT/game" "$n" --fixed-fps 60 --quit-after "$frames" 2>&1 || true)"
  if echo "$out" | grep -E "SCRIPT ERROR|Parse Error|ERROR:|FAIL"; then echo "test $n FAILED"; exit 1; fi
  echo "$out" | grep -q "PASS" || { echo "test $n printed no PASS"; exit 1; }
  echo "ok $n"
done
echo "checks ok"
