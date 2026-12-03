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
