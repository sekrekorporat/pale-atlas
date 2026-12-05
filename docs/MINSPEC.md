# PALE ATLAS — minimum spec (measured)

What the web build needs, as far as this server can MEASURE it. Every number below has the command that produced it and
its date. MB = 1,000,000 bytes. Written by art20a (spec 20 A3, for William's question in msg 37139). Re-measure with
`tools/minspec.py` (modes `sizes`, `heap`, `native`; `heap` opens a browser, so run it through heavyq).

## Hard requirement
- **A browser with WebGL 2.0.** The game renders with Godot's Compatibility renderer on desktop and mobile
  (`renderer/rendering_method="gl_compatibility"`, `renderer/rendering_method.mobile="gl_compatibility"`), which on the
  web is WebGL 2.0; there is no WebGL 1 fallback.
  Command: `grep -n rendering_method game/project.godot` (2026-12-05 20:32).
- Textures ship twice, S3TC/BPTC for desktops and ETC2/ASTC for phones (`import_s3tc_bptc=true`, `import_etc2_astc=true`,
  same command with `vram_compression`), so a phone's WebGL2 gets textures it can read.

## Download (what a player waits for)
Live site, 2026-12-05 20:23 — `python3 tools/minspec.py sizes https://sekrekorporat.github.io/pale-atlas/`
(raw output: `iter_20/side_a_work/minspec_sizes_live.json` in the ops folder):

| file | on disk | on the wire (gzip, as GitHub Pages sends it) |
|---|---|---|
| index.pck (game data) | 40.78 MB | 31.18 MB |
| index.wasm (engine) | 39.51 MB | 10.25 MB |
| index.js + index.html + 2 audio worklets | 0.30 MB | 0.08 MB |
| **first load** | **80.59 MB** | **41.51 MB** |
| music.pck (fetched after the start, while you play) | 26.53 MB | 25.69 MB |
| **total on disk** | **107.12 MB** | |

After the round-20 deploy (ambience beds out of the first load into amb.pck): local Web export of main at f22cfc2 + 4bc1c40
(+ the round-20 hub life file), 2026-12-05 20:26 — `godot --headless --path game --export-release Web <dir>/index.html`, then
`dev/pack_music.gd -- amb.pck res://audio/amb/ amb_` and gzip -6 of each file (`iter_20/side_a_work/export_sizes.txt`):
index.pck 27.70 MB, index.wasm 10.11 MB, the rest 0.07 MB = **first load 37.89 MB** (gzip -6; GitHub Pages' gzip came out
0.28 MB above gzip -6 on the live files, so about 38.2 MB on the wire: estimate), plus **amb.pck 3.42 MB** fetched after
the start. Check it once deployed: `python3 tools/minspec.py sizes` again.

## Per scene: draw calls and triangles
Last measured on 2026-12-05 in QA 16's native hub run (`iter_16/qa/hub_perf.log`, 11:39) and the round-15 web shot
(`tools/shot_web.py …?qa=hub`, `iter_15/shots/hub/shot.log`, 09:16): the hub (`?qa=hub`, which prints a `Godot perf hub:` line every 4 s) at **258–319 draw calls, 432–434 k triangles**.
These are from an older build (round 15/16): the round-20 hub has more people, stands and a tree, so re-measure.
Not measured yet for the title, Downs, Belfry and the boss, and no video-memory number yet. `minspec.py native` tabulates
`PERF <scene> draw=… prims=… vmem_mb=…` lines; nothing prints them yet: the next step is one native run per scene that
prints `Performance.RENDER_*` that way, through heavyq (which was full with other loops' jobs during round 20).

## Memory
Not measured yet: `heavyq <who> -- python3 tools/minspec.py heap` loads the title in headless Chromium and prints the JS
heap (`performance.memory`) and the size of every WebAssembly memory the page makes. Not run in round 20 (heavyq full).

## Not measured here
This server has no GPU and its test browser draws with SwiftShader (software WebGL2), so these cannot be measured here:
- **Frame rate on a real graphics card or phone.** The `1 fps` in the logs above is the software renderer, not the game.
- Whether a given phone (iOS Safari, Android Chrome) keeps the tab alive with this much memory.
- How long the download takes on a given connection (estimate: 38.6 MB at 10 Mbit/s ≈ 31 s, at 50 Mbit/s ≈ 6 s; plain
  arithmetic, not a measurement).
- Audio on a real device (sound and the swings are Parvez's ear test, round 20).

**Try it on your machine: open `?qa=hub`, read the fps line in the console.**
