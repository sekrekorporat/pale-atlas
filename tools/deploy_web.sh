#!/usr/bin/env bash
# Build the Web export with the local Godot and publish it to the gh-pages branch (GitHub Pages).
# Used because the bot's GitHub token has no `workflow` scope, so Actions workflows can't be pushed.
# The ready-made Actions workflow is kept in tools/ci/pages.yml for when that changes.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
cd "$ROOT"
"$ROOT/tools/check.sh"
rm -rf build/web && mkdir -p build/web
"$GODOT" --headless --path game --export-release "Web" ../build/web/index.html >/tmp/pale_export.log 2>&1 || { tail -30 /tmp/pale_export.log; exit 1; }
test -s build/web/index.wasm && test -s build/web/index.pck
# Music ships as its own pack (first-load budget): the Web preset excludes audio/music/*.ogg, Music fetches music.pck.
"$GODOT" --headless --path game -s res://dev/pack_music.gd -- "$ROOT/build/web/music.pck" >/tmp/pale_pack_music.log 2>&1 || { tail -20 /tmp/pale_pack_music.log; exit 1; }
test -s build/web/music.pck
if grep -aq "title_full.ogg-" build/web/index.pck; then echo "music stems are still in index.pck"; exit 1; fi
for f in build/web/*; do [ "$(stat -c %s "$f")" -lt 99614720 ] || { echo "$f is over 95 MB"; exit 1; }; done
touch build/web/.nojekyll
SHA="$(git rev-parse --short HEAD)"
echo "$SHA $(date -u +%FT%TZ)" > build/web/version.txt
TMP="$(mktemp -d)"
git worktree add -f "$TMP" gh-pages 2>/dev/null || { git worktree add -f --detach "$TMP" && (cd "$TMP" && git checkout --orphan gh-pages && git rm -rqf . || true); }
find "$TMP" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
cp -r build/web/. "$TMP/"
(cd "$TMP" && git add -A && git commit -qm "web build $SHA" && git push -q origin gh-pages) || echo "nothing new to publish"
git worktree remove --force "$TMP"
echo "published $SHA -> https://sekrekorporat.github.io/pale-atlas/"
