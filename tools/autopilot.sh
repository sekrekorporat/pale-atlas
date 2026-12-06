#!/usr/bin/env bash
# art27a A1 (spec 27 PARALLEL A1): the autopilot route, headless. Plays the demo legs title_hub, packs, belfry, wayout
# (game/scripts/qa/demo_driver.gd with `autopilot=1`: stuck watch, Teo's lowest hp, deaths, double hits) and then
# tests/boss_pace_test (two whole Cantor fights by bot), each in its own Godot process under the shared godot.lock with
# `timeout 300` and its own XDG_DATA_HOME, counts SCRIPT ERROR lines per leg and writes one line per leg:
#   AUTOPILOT <leg> ok|STUCK|TIMEOUT|FAIL game_s <n> wall_s <n> teo_hp_min <x> deaths <n> double_hits <n> script_errors <n>
# and last `AUTOPILOT route <n> of 5 legs ok`.
#   tools/autopilot.sh [out.txt]        (default build/autopilot/autopilot.txt; logs next to it)
# fps cannot be measured headless: the report copies draw calls / primitives from a rendered LOOKFIELD log
# (AUTOPILOT_PERF_LOG=<field_log.txt>) and says "fps: needs a person".
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
LOCK="${PALE_GODOT_LOCK:-/work/pale-atlas-ops/godot.lock}"
OUT="${1:-$ROOT/build/autopilot/autopilot.txt}"
LOGS="$(dirname "$OUT")/autopilot_logs"
mkdir -p "$LOGS"
TMPD="$(mktemp -d "${TMPDIR:-/tmp}/autopilot.XXXXXX")"
trap 'rm -rf "$TMPD"' EXIT
LEGS="${AUTOPILOT_LEGS:-title_hub packs belfry wayout boss_pace_test}"
: > "$OUT.tmp"
ok=0
n=0
t_route=$(date +%s)
for leg in $LEGS; do
  n=$((n + 1))
  case "$leg" in
    title_hub) args=(--fixed-fps 60 --quit-after 30000 -- autopilot=1 demo=title_hub) ;;
    packs) args=(--fixed-fps 60 --quit-after 30000 -- autopilot=1 qa=field demo=packs) ;;
    belfry) args=(--fixed-fps 60 --quit-after 30000 -- autopilot=1 qa=belfry demo=belfry) ;;
    wayout) args=(--fixed-fps 60 --quit-after 30000 -- autopilot=1 qa=moth demo=wayout) ;;
    boss_pace_test) args=(res://tests/boss_pace_test.tscn --fixed-fps 60 --quit-after 54000 -- autopilot=1) ;;
    *) echo "unknown leg $leg"; continue ;;
  esac
  log="$LOGS/$leg.log"
  export XDG_DATA_HOME="$TMPD/$leg/data"
  mkdir -p "$XDG_DATA_HOME"
  # wall_s = the Godot run itself (the wait for the lock is not the game's time)
  flock "$LOCK" bash -c 'date +%s.%N > "$0"; timeout 300 "$@"; echo $? > "$0.rc"' "$TMPD/$leg.t0" \
    "$GODOT" --headless --path "$ROOT/game" "${args[@]}" > "$log" 2>&1
  t1=$(date +%s.%N)
  rc=$(cat "$TMPD/$leg.t0.rc" 2>/dev/null || echo 1)
  wall=$(awk -v a="$(cat "$TMPD/$leg.t0" 2>/dev/null || echo "$t1")" -v b="$t1" 'BEGIN{printf "%.0f", b - a}')
  errs=$(grep -c "SCRIPT ERROR" "$log")
  st=$(grep "^AUTOPILOT_STATS" "$log" | tail -1)
  game=$(echo "$st" | awk '{for(i=1;i<NF;i++) if($i=="game_s") print $(i+1)}')
  hpmin=$(echo "$st" | awk '{for(i=1;i<NF;i++) if($i=="teo_hp_min") print $(i+1)}')
  deaths=$(echo "$st" | awk '{for(i=1;i<NF;i++) if($i=="deaths") print $(i+1)}')
  dbl=$(echo "$st" | awk '{for(i=1;i<NF;i++) if($i=="double_hits") print $(i+1)}')
  if [ "$rc" = 124 ]; then res=TIMEOUT
  elif [ "$rc" = 4 ] || grep -q "^AUTOPILOT STUCK" "$log"; then res=STUCK
  elif [ "$leg" = boss_pace_test ]; then
    if grep -q "^PASS boss_pace_test" "$log"; then res=ok; else res=FAIL; fi
  elif echo "$st" | grep -q " ok game_s"; then res=ok
  else res=FAIL
  fi
  [ "$res" = ok ] && [ "$errs" = 0 ] && ok=$((ok + 1))
  line="AUTOPILOT $leg $res game_s ${game:-na} wall_s $wall teo_hp_min ${hpmin:-na} deaths ${deaths:-na} double_hits ${dbl:-na} script_errors $errs"
  echo "$line" | tee -a "$OUT.tmp"
  grep "^AUTOPILOT STUCK\|^AUTOPILOT double hit\|^BOSSPACE" "$log" | sed 's/^/  /' >> "$OUT.tmp"
done
{
  echo "AUTOPILOT route_wall_s $(( $(date +%s) - t_route ))"
  if [ -n "${AUTOPILOT_PERF_LOG:-}" ] && [ -f "$AUTOPILOT_PERF_LOG" ]; then
    echo "perf (copied from the last LOOKFIELD perf lines of $AUTOPILOT_PERF_LOG, a rendered run; not measured here):"
    grep "LOOKFIELD perf" "$AUTOPILOT_PERF_LOG" | tail -3 | sed 's/^/  /'
  fi
  echo "fps: needs a person"
  echo "AUTOPILOT route $ok of $n legs ok"
} >> "$OUT.tmp"
mv "$OUT.tmp" "$OUT"
tail -1 "$OUT"
