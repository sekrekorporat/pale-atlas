# Pale Atlas (working title)

An original, melancholy third-person action RPG made with Godot 4 (web build on GitHub Pages).
Play: https://sekrekorporat.github.io/pale-atlas/

- `SPEC.md` is the source of truth (phases + acceptance checks).
- `HANDOFF.md` says where the last work session stopped.
- `docs/STORY.md` is the story and world bible.
- `game/` is the Godot 4.7 project (renderer: Compatibility, so it runs in browsers).

All story, characters, code, art and music here are original or CC0. No assets from any existing game.

## Controls (combat prototype)
| | Keyboard / mouse | Gamepad |
|---|---|---|
| Move / camera | WASD / mouse (click to capture, Esc pauses) | left stick / right stick |
| Light combo / heavy | LMB or J / RMB or K | X / Y |
| Dodge (i-frames; dodge right as a hit lands for a slow-mo "evade") | Shift | B |
| Jump | Space | A |
| Ember shot | E | RB |
| Lock-on / switch | Tab or MMB / Q | R3 / LB or flick right stick |

White glyph-shots can be cut with the sword; dark ones must be dodged. Walk past the waystone to wake the Pale.
QA shortcuts: `?qa=arena` (start in the fight), `?qa=waystone` (start at the waystone).

## Dev
`tools/check.sh` (headless import, smoke run and `game/tests/*.tscn`, all with `--fixed-fps 60`),
`tools/deploy_web.sh` (check, export, publish to gh-pages), `tools/shot_web.py <url> <dir>` (browser screenshots).
