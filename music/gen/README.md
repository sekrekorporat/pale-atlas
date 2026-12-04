# Generated ambience and stingers (art loop 12, side b)

**Generated with Stable Audio Open Small by Stability AI — Stability AI Community License — Powered by Stability AI.**
Notice (licence section IV.a): "This Stability AI Model is licensed under the Stability AI Community License,
Copyright © Stability AI Ltd. All Rights Reserved". Licence copy: `STABILITY_AI_COMMUNITY_LICENSE.txt` (5 Jul 2024).
Allowed by Parvez's decision of 4 Dec 2026 20:47 (msg 37000: AI audio allowed, free route only).

What ships: `game/audio/amb/*.ogg` (Ogg Vorbis q5, 44.1 kHz stereo), played by the `Ambience` autoload
(`game/scripts/audio/ambience_director.gd`, bus "Ambience"). Not music: the score stays with `Music`.
The model is never shipped or re-hosted; only its outputs are, which we own (licence IV.c.iii). Free, unpaid game =
non-commercial use (section II); selling or monetising the game later needs Stability's free registration first (III).

## Model and runner (outside git)
- Weights: https://huggingface.co/atauser001/stable-audio-open-small-onnx (fp32 ONNX export of
  https://huggingface.co/stabilityai/stable-audio-open-small, weights unchanged; SHA-256 checked against its README),
  kept in `/work/pale-atlas-assets-src/sao_small_onnx/` (2.0 GiB, not in git).
- Runner: `sao_gen.py` here (copy of the music evaluator's `music_ref/sao/gen.py`): onnxruntime on CPU, no torch, no
  GPU; 8-step ping-pong sampler, CFG 1. `python3 -I sao_gen.py OUTDIR 11 SEED "prompt" ["prompt" ...]`, prompt k uses
  seed SEED+k. On this machine (3 cores): ~15–26 s diffusion + ~17–32 s decode per 11 s take (an 11 s request holds ~10.05 s of sound, then digital silence).
- Build: `build_amb.py` here (gates, crossfades, loop seam, loudness, encode, measure). See its docstring.

## Prompts (sound only: no game, composer or performer names) and seeds
- Downs (Saltgrass Downs, `main.tscn`): "steady wind over open chalk grassland, dry grass rustling, a distant skylark,
  natural field recording, no music" — seeds 101–104, 123–126
- Thistlecombe (hub): "quiet hillside village at dusk, soft wind in trees, distant birds, a far wooden creak, natural
  field recording, no music" — seeds 116–122
- Belfry interior: "inside a flooded stone bell tower, slow water drips, faint hum of a large bell resonating, cold room
  tone, no music" — seeds 108–115
- Stinger "bell" (boss phase change): "a single low bronze church bell strike with a long natural reverb tail inside a
  stone tower" — seeds 105–107
- Stinger "shimmer" (waystone kindled): "a soft glassy shimmer swelling and fading, like a struck crystal bowl, close
  and quiet" — seeds 127–128

## Picks and numbers (art loop 12, 5 Dec 2026)
Gates (music evaluator round 11, §6): no notes/melody in beds, no metallic swirl in the highs (6–14 kHz flux), no hard
cuts (> 12 dB jump between 50 ms frames), clicks ≤ 5/min (isolated clicks repaired by `declick`, ±3 ms).
- `amb_downs_a.ogg` 43.5 s = seeds 102, 123, 101, 125, 104 (1.5 s equal-power crossfades, exact loop seam).
  `amb_downs_b.ogg` 10.0 s = seed 124 (0–8.0 s) + seed 126 (0–5.0 s), cut before short 15–20 dB thumps.
  Rejected: 103 (crackle, 25 clicks in 10 s).
- `amb_hub_a.ogg` 42.0 s = seeds 118, 117, 121, 122, 119; `amb_hub_b.ogg` 17.1 s = seeds 116, 120.
- Belfry: NO bed. All 8 takes (108–115) ring the bell (2–6 strikes or a peal = notes), several with hard cuts; the one
  steady take (113) alone is too short for a 40 s loop.
- `sting_bell.ogg` 10.18 s = seed 107 (~102 Hz hum + inharmonic partials 339/559/621/928 Hz, T60 ≈ 14.7 s).
- `sting_shimmer.ogg` 5.0 s = seed 128, lowered 16 cents to E4 (329.6 Hz, in tune with the D-dorian Lantern Hymn that
  starts at the same moment), cut at 5 s with a 1.5 s fade. Seed 127 was noise, not a bowl.

| file | LUFS-I | short-term max | true peak dBTP | clicks/min | s | KB |
|---|---|---|---|---|---|---|
| amb_downs_a | −28.1 | −24.4 | −4.3 | 0 | 43.5 | 773 |
| amb_downs_b | −28.0 | −24.7 | −5.2 | 0 | 10.0 | 184 |
| amb_hub_a | −28.1 | −25.4 | −15.1 | 0 | 42.0 | 819 |
| amb_hub_b | −28.1 | −25.6 | −12.1 | 0 | 17.1 | 348 |
| sting_bell | −21.8 | −20.0 | −7.3 | 0 | 10.18 | 162 |
| sting_shimmer | −20.9 | −19.9 | −12.5 | 0 | 5.0 | 71 |

Total 2.30 MB (limit 4 MB). Targets: beds −28 ±2 LUFS-I, TP ≤ −3; stingers −20 ±2 short-term max, TP ≤ −2.
Ogg Vorbis q5, 44.1 kHz stereo. In game: bus "Ambience" → Master 0 dB, layer b at −6 dB, 2.0 s crossfades, −6 dB
under a song (`scripts/audio/ambience_director.gd`).
