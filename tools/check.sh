#!/usr/bin/env bash
# Headless checks: import, then run the game 300 frames and fail on any script/engine error.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path "$ROOT/game" --import >/tmp/pale_import.log 2>&1 || { tail -30 /tmp/pale_import.log; exit 1; }
"$GODOT" --headless --path "$ROOT/game" --fixed-fps 60 --quit-after 400 >/tmp/pale_smoke.log 2>&1 || true
if grep -E "SCRIPT ERROR|Parse Error|ERROR:" /tmp/pale_smoke.log; then echo "smoke test FAILED"; exit 1; fi
# Extra test scenes: every res://tests/*.tscn must print "PASS" and no errors.
for t in "$ROOT"/game/tests/*.tscn; do
  [ -e "$t" ] || continue
  n="res://tests/$(basename "$t")"
  out="$("$GODOT" --headless --path "$ROOT/game" "$n" --fixed-fps 60 --quit-after 4000 2>&1 || true)"
  if echo "$out" | grep -E "SCRIPT ERROR|Parse Error|ERROR:|FAIL"; then echo "test $n FAILED"; exit 1; fi
  echo "$out" | grep -q "PASS" || { echo "test $n printed no PASS"; exit 1; }
  echo "ok $n"
done
echo "checks ok"
