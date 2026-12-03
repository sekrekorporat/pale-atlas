# PALE ATLAS — music direction

Asked by Parvez (msg 36247): music in a Yoko-Taro-game style. We make **original** music that shares the *style*
of that genre of game score, never its melodies, harmonies, lyrics or recordings.

## Style targets (general, not copied)
- Acoustic, intimate core: solo piano, nylon guitar, cello, soft strings, flute/recorder, glockenspiel, bells.
- Melancholy modal harmony: dorian / aeolian, suspended chords, slow 6/8 and 3/4, a few long crescendos.
- **Wordless or invented-language vocal lines** carry the melody in key moments. Our invented syllable set ("Pale
  tongue") is ours: open vowels + soft consonants (e.g. "ae-la mo, si-ren-ne, ta-lu"). No real or existing
  invented-language lyrics. Until we have a real voice, use choir/"aah" patches and a lead instrument.
- **Adaptive layers**: each area track has 3 synchronized stems: `quiet` (exploring), `full` (combat/danger),
  `voice` (story beats). The game crossfades stems at the same bar position (Okabe-style layered scoring is a
  common technique; we implement our own).
- Silence is a tool: the Pale has almost no music, only wind and a faint high drone.

## Cues for the vertical slice
| id | cue | feel | tempo/meter | key |
|---|---|---|---|---|
| title | "Pale Atlas" | lone piano, then the main theme on voice/choir | 66, 3/4 | D dorian |
| hub | "Thistlecombe" | guitar + recorder, warm but faded | 84, 6/8 | G mixolydian |
| field | "Saltgrass Downs" | strings + piano ostinato, wide, wind | 96, 4/4 | E aeolian |
| dungeon | "The Drowned Belfry" | bells, low choir, dripping pizzicato | 72, 4/4 | C# phrygian |
| boss | "Choir Moth" | driving 7/8 percussion, choir stabs, piano runs | 140, 7/8 | B minor |
| end | "Kindled" | main theme slowed, solo voice line | 60, 3/4 | D dorian |

## Pipeline (no money, no sign-ups)
1. Compose in Python with `mido` (melody + harmony + rhythm written as data, seeded variation only for humanising).
2. Render with FluidSynth and a free soundfont (record name + licence in CREDITS.md), mix stems with ffmpeg
   (light reverb, normalise to −16 LUFS), export OGG Vorbis q4 (~1–2 MB per stem minute).
3. Files: `music/src/*.py` (sources), `game/audio/music/<cue>_<stem>.ogg`, `game/scripts/music_director.gd`
   (autoload `Music`, `Music.play(cue)`, `Music.set_layer("quiet"|"full"|"voice")`).
4. Listen-check: render a 20-second preview per cue and make sure no phrase matches a real song (hum test against
   the NieR soundtrack track list on a wiki; if any melody feels familiar, rewrite it).

## Status (M1, 3 Dec 23:15–23:45)
- Tooling: `pip install mido`, apt `fluidsynth fluid-soundfont-gm` (in ~/.setup.sh). Sources in music/src, build with
  `music/build.sh [cue]`, details in music/README.md. Output game/audio/music/<cue>_{quiet,full,voice}.ogg + <cue>.json.
- Done: **title** (87.3 s loop, 32 bars), **hub** (45.7 s loop, 32 bars of 6/8), **field** (80 s loop, 32 bars).
  Each: 8-bar intro, 16-bar original theme, 8-bar outro; quiet ≈ −21 LUFS, full/voice ≈ −16 LUFS.
- Stem plan per cue: quiet = core instruments + lead; full = + strings/low strings/percussion; voice = choir/oohs
  carry the theme instead of the lead instrument.
- Next (M2): dungeon, boss, end cues; mix pass (low end is heavy in the spectrograms, check 100–250 Hz mud;
  consider OGG q3 if the web build grows too big; the end cue reuses the title theme, see cue_title.py THEME).
