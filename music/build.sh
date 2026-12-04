#!/usr/bin/env bash
# Render PALE ATLAS music cues: music/build.sh [cue ...]  (default: all music/src/cue_*.py)
# Needs: python3 + numpy/scipy/soundfile/mido, ffmpeg with libvorbis, and the CC0 sample sources in $PALE_SAMPLES
# (default /work/pale-atlas-assets-src/music): vsco2/ = github.com/sgossner/VSCO-2-CE, voices/bank/ = built by
# music/src/build_voices.py (needs rubberband) from the Freesound recordings listed in CREDITS.md. ~1 min per cue.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/game/audio/music"; WORK="${TMPDIR:-/tmp}/pale_music_work"
cd "$ROOT/music/src"
cues=("$@"); [ ${#cues[@]} -eq 0 ] && cues=($(ls cue_*.py | sed 's/cue_//;s/\.py//'))
for c in "${cues[@]}"; do echo "== $c"; python3 "cue_$c.py" "$OUT" "$WORK"; done
