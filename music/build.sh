#!/usr/bin/env bash
# Render PALE ATLAS music cues: music/build.sh [cue ...]  (default: all music/src/cue_*.py)
# Needs: python3 + mido, fluidsynth, FluidR3_GM.sf2 (Debian fluid-soundfont-gm), ffmpeg with libvorbis.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/game/audio/music"; WORK="${TMPDIR:-/tmp}/pale_music_work"
cd "$ROOT/music/src"
cues=("$@"); [ ${#cues[@]} -eq 0 ] && cues=($(ls cue_*.py | sed 's/cue_//;s/\.py//'))
for c in "${cues[@]}"; do echo "== $c"; python3 "cue_$c.py" "$OUT" "$WORK"; done
