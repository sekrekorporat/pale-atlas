# PALE ATLAS music sources

Original cues composed as Python data (`src/cue_<id>.py`, helpers in `src/palelib.py`), rendered by our own sampler
(`src/palesampler.py`: real CC0 recordings, see below) into `game/audio/music/<cue>_<stem>.ogg` (Vorbis q4, 44.1 kHz stereo) plus `<cue>.json`
(bpm, bars, exact loop length in samples, LUFS per stem). Rebuild: `music/build.sh [cue ...]` (~1 min per cue).

- Every cue is one seamless loop. The renderer plays the loop once plus its tail (held notes, releases, hall) and
  folds that tail back onto the start, so the loop is exact; the EQ runs over two copies and the second is kept.
- Stems quiet / full / voice are complete mixes of the same length; the game crossfades them at the same position.
- One gain per cue (the `full` stem is set to −16 LUFS), so `quiet` stays softer; a limiter at −1 dBFS.
- Melodies are written note by note in the cue files; nothing is sampled or transcribed from existing music.

- Mix pass (M2): `MIX_EQ` in palelib (low-mid dip + rumble cut + a little air), voice/quiet stems capped at the full
  stem's loudness, limiter 0.84. Check every render with `python3 music/src/qa.py game/audio/music <png_dir>`.
- Cues: title, hub, field (M1); dungeon, boss (7/8, beats_per_bar 3.5), end (reuses cue_title.THEME) (M2).

## Music A (art loop 6): real instruments and voices
- `src/palesampler.py` plays note-named WAVs: VSCO 2 CE (CC0) for the orchestra, and a voice bank (choir women /
  men, men's crowd, solo soprano) built by `src/build_voices.py` from three CC0 Freesound recordings (CREDITS.md).
  Sources live outside git in `$PALE_SAMPLES` (default `/work/pale-atlas-assets-src/music`: `vsco2/`, `voices/`).
  Key maps come from the note names in the file names (octave convention detected per folder by pitch), velocity
  layers and round robins are used where the library has them, sustained notes loop with a crossfade, each
  instrument sits at its orchestral seat (pan) and sends to one synthesised hall (`hall_ir`).
  `bank_cache.json` in `$PALE_SAMPLES` caches the scan: delete it after changing the bank code or the voice bank.
- Tracks choose an instrument with `S.track(..., inst="horns")`; without `inst` the old GM program number maps to
  one (`palesampler.GM`). `palelib.orchestrate()` adds the symphonic layer of a full stem (horns, trombones, tuba,
  timpani, violins above, choir on the theme's second half); `palelib.solo_takes()` hands part of a choir line to
  the solo voice. Melodies and harmony are unchanged from M1–M3: Music A is sound only.
- sfizz (planned in docs/MUSIC_BRIEF.md) is not packaged for this machine (arm64 Debian), so the sampler is ours.
