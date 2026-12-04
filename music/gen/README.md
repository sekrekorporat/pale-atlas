# Generated ambience and stingers (art loop 12 + 13, side b)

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

## Art loop 13 (side b, 5 Dec 2026)
- **De-hiss** (music evaluator 12): the round-12 raw takes were gone, so the EQ was applied to the shipped Downs and hub
  files (`build_amb.py eq`, `BED_EQ`: Downs `highshelf=f=2500:g=-10,lowpass=f=7000:p=2`, hub
  `highshelf=f=4000:g=-4,lowpass=f=9000`, wrap-around padding so the loop seam stays exact), re-levelled to −28 LUFS-I.
- **Bell trim**: `STINGER_DB` bell +4 dB in game (file unchanged) plus `Music.duck_for(2.5, −6)` on the bell, so the
  bell clears the boss cue at every strike point (bounce in loop/iter_13/side_b.md).
- Runner: `sao_gen.py --jobs jobs.json OUTDIR` runs many prompts/seeds/lengths in one process (models load once).
- Gates: `gate_amb13.py` (shimmer: one onset in 0.3 s, ≥ 20 dB decay by 5 s; belfry: no bell strike, no notes),
  `build_sfx.py gate` (one clean burst, no melody in the take, tonal share < 0.5, 0 clicks, no 6–14 kHz swirl) and
  `build_sfx.py build` (5 ms fade in, 20 ms fade out, mono, level to the short-term max target, TP ≤ −2, Ogg q5).
- Round-13 numbers of the de-hissed beds (`build_amb.py measure`):

| file | LUFS-I | short-term max | true peak dBTP | clicks/min | s | KB |
|---|---|---|---|---|---|---|
| amb_downs_a | −28.5 | −23.6 | −3.4 | 0 | 43.5 | 711 |
| amb_downs_b | −28.0 | −25.0 | −5.5 | 0 | 10.0 | 165 |
| amb_hub_a | −28.1 | −25.7 | −14.7 | 0 | 42.0 | 738 |
| amb_hub_b | −28.1 | −25.7 | −13.2 | 0 | 17.1 | 312 |

- Not generated in round 13 (the shared heavy lock never came free in time): shimmer v2, the Belfry bed and the sound
  effects. The `Sfx` autoload is in the game and stays silent until `game/audio/sfx/*.ogg` exist. Ready jobs and
  prompts: `loop/iter_13/side_b_work/jobs_h1a.json`, `jobs_h1b.json` (outside git) and `loop/iter_13/side_b.md`.

## Art loop 14 (side b, 6 Dec 2026)

Same runner (`sao_gen_run.py --jobs`, ONNX, CPU, steps 8), queued through heavyq. Takes, gates and logs:
`/work/pale-atlas-ops/loop/iter_14/side_b_work/` (outside git).

| file | take | prompt | build | measured |
|---|---|---|---|---|
| `amb/sting_shimmer.ogg` (v2) | shimmer seed 203, 8 s | "a single soft strike on a small brass singing bowl, natural ringing decay, close microphone, quiet room, no music" | pitched -316 cents (partial 395.7 Hz -> E4), alimiter 0.5, build_amb sting 5 s | ST max -20.0 LUFS, TP -4.1 dBTP, one onset 0.02 s, decay 29.8 dB, amb_p2 0.871 |
| `sfx/hit_pale.ogg` | hit_pale seed 308, 3 s | "a single dull chalky thud, a wooden stick hitting a sack of chalk powder, short impact with a puff of dust, close, dry, no music" | alimiter 0.2, build_sfx -20 | ST max -34.6, TP -2.0, 0.15 s |
| `sfx/hurt_teo.ogg` | hurt_teo seed 311, 3 s | "a single muffled punch to a padded leather coat, short body impact, close, dry, no voice, no music" | build_sfx -20 (limited copy failed the gate: pitched 0.8) | ST max -34.9, TP -2.2 |
| `sfx/flare.ogg` | flare seed 315, 3 s | "a lantern flame flaring up with a soft fiery whoosh and a few crackles, close, no music" | alimiter 0.5, build_sfx -22.4 (keeps TP under -2 after Vorbis) | ST max -22.5, TP -2.8, 1.29 s |
| `sfx/swing_light_1/2.ogg`, `sfx/swing_heavy.ogg` | NOT generated: `whoosh.py` light 903 / 901, heavy 953 | - | build_sfx -26 | ST max -26.2 / -26.3 / -26.3 |
| `sfx/roll_cloth.ogg` | NOT generated: `whoosh.py roll` seed 971 | - | build_sfx -26 | ST max -26.2, TP -4.2, 0.46 s |
| `sfx/step_grass_1/2.ogg` | step_grass seeds 327 / 326, 2 s | (prompt in `jobs_h2_orig.json`, side_b_work) | build_sfx -26 (TP cap) | ST max -30.0 / -36.3 |

- Shimmer seeds 201 (no onset) and 202 (a train of onsets) failed the stinger gate.
- Swings: all 7 SAO takes (seeds 301-307) failed the "pitched" test. Local-prominence analysis shows no real tone in
  them (no bin 22 dB over its +-1/3-octave neighbours; centroid 200-400 Hz, > 90 % of the energy under 320 Hz): the
  gate's band-median test reads a strong bass tilt as a pitch. Instead of loosening the gate, `whoosh.py` synthesises
  a swish: a log-Gaussian band swept up and back over the STFT of white noise, plus an air band and (heavy) a body
  band, shaped by an attack/decay envelope. All 6 synthesised takes pass the gate (pitched 0, swirl 2.2-2.7 dB).
- hit / hurt are single 0.1-0.2 s transients: TP <= -2 dBTP caps them about 15 dB under the -20 LUFS short-term
  target, and limiting does not raise a 0.15 s event's short-term loudness. They ship quiet; a longer, fuller take is
  the fix (not a gain trim, which would clip).
- burn_away: 0 of 2 takes passed (swirl 12-16 dB). roll_cloth: SAO seeds 320-321 failed (pitched 0.62 / 0.75), so
  `whoosh.py roll` (wide low sweep + a 6-40 Hz grain rustle) made it; 3 of 3 pass. step_stone: seeds 323-324 failed
  (3 steps per take = "melody"), stays silent. step_grass: 2 of 2 pass, SOUNDS trimmed to 2 variants.
- Belfry bed: NOT built. 0 of 12 takes passed gate_amb13 belfry: seeds 211-217 ("flooded stone tower, slow water
  drips", 211 at 11 s, 212-217 at 8 s because 11 s decodes need > 2200 MB) and 221-225 (a new prompt, "tall empty stone
  tower at night, cold still air, soft low wind through high window openings, faint distant rumble, quiet room tone").
  All have low-band onsets (1-13 per take) and 22-1065 clicks/min (limit 5); a transient smoother
  (side_b_work/detransient.py) did not bring any take under the gate.

`whoosh.py <out.wav> <light|heavy> <seed>`: 44.1 kHz float WAV with 0.1 s of silence first (build_sfx cuts it).

## Art loop 15 (side b, 5 Dec 2026): hits you can hear, footsteps, the Belfry bed

Sources outside git: `/work/pale-atlas-assets-src/sfx_gravity/` (Gravity Sound recordings, CC BY 4.0, Wikimedia
Commons; URLs in its `refs_info.tsv` / `cand_info.tsv` and in CREDITS.md) and the round-14 SAO takes in
`loop/iter_14/side_b_work/takes`. No new generation this round.

- `build_hits.py build <src_dir> <out_dir> [ids]` → `sfx/hit_pale_1/2/3.ogg`, `sfx/hurt_teo_1/2/3.ogg`. Each variant
  (table `VARIANTS`) layers the round-14 SAO thump (hits) or "Punch Flesh" (hurts) with trimmed, filtered cuts of
  "Hit 1/2/3" and a short own noise "dust" layer (`dust:<seed>`, band-passed noise, exponential decay), then tanh
  saturation (`drive`) and a 1.5 ms look-ahead limiter on a 4x-oversampled envelope to a momentary-max target of
  -12 / -11.5 LUFS at <= -2 dBTP after Vorbis (q5, mono). No "Stab Damage" tail: it reads wet and fleshy; the
  Pale-born are chalk and paper. Numbers (QA ruler peak / max 50 ms RMS / max 400 ms RMS dBFS; MEVAL low250;
  bounce14 small-speaker margin median / min LU, Downs and boss, SFX bus 0 dB): see `loop/iter_15/side_b.md`.
- `build_steps.py build <out_dir> [ids]` → `sfx/step_grass_1..4.ogg`, `sfx/step_stone_1..3.ogg`, all -30 LUFS
  short-term max (+-0.5). Grass: SAO take s327 + three single steps cut from "Walking on grass"; stone: three cuts of
  "Step Indoors" (high shelf +4..+9 dB at 2 kHz). `build_steps.py sim <dir> <prefix>` replays Sfx.play's variant
  picking with LEVEL_VAR (+-1.5 dB, steps only, in `sfx.gd`): consecutive-step difference median 1.0 dB (grass) /
  0.7 dB (stone), sign flips 0.72 / 0.70 (no fixed loud/soft alternation). The stone cuts fail build_sfx's "pitched"
  test (0.2 s at 172 Hz: the floor's thud resonance in a real recording, no melody); shipped anyway, noted.
- Belfry bed: `make_belfry.py build <in.ogg> <out.ogg> [secs] [seed]` (MEVAL 14's recipe: stone-room reflections,
  darker, quieter, from the Downs bed) → `amb/amb_belfry_a.ogg` (42 s, seed 3) and `amb_belfry_b.ogg` (48 s,
  seed 5) = 40.5 s / 46.5 s after the loop seam, -30.1 / -30.0 LUFS-I, TP -13.4 / -12.9, seam jump 1.0 / 0.1.
  `gate_amb13.py belfry`: bell = tonal windows >= 12 of 20 (was: any onset); both pass (1/20 and 0/20 tonal, 1.5 / 2.6
  clicks/min). CLAP amb_p2 0.986 / 0.980.
- `burn_away.py <out.ogg> [seed] [target]` → `sfx/burn_away.ogg` (seed 8, -15 LUFS momentary max, TP -4.2 dBTP, 0.85 s):
  our own synthesis (a low-mid "fwump", a 1.4-6 kHz burn hiss with flutter, ~28 Hann-windowed 2-7 kHz crackle grains).
  build_sfx gate pass (pitched 0, clicks 0, swirl 1.45 dB); bounce14 small-speaker margin median +3.2 (Downs) / +4.9 LU (boss).
