# PALE ATLAS music sources

Original cues composed as Python data (`src/cue_<id>.py`, helpers in `src/palelib.py`), rendered with FluidSynth
+ FluidR3_GM (MIT) into `game/audio/music/<cue>_<stem>.ogg` (Vorbis q4, 44.1 kHz stereo) plus `<cue>.json`
(bpm, bars, exact loop length in samples, LUFS per stem). Rebuild: `music/build.sh [cue ...]` (~95 s per cue).

- Every cue is one seamless loop. The renderer plays the MIDI loop twice and keeps the second pass, so the reverb
  tail of the loop end is already in its start.
- Stems quiet / full / voice are complete mixes of the same length; the game crossfades them at the same position.
- One gain per cue (the `full` stem is set to −16 LUFS), so `quiet` stays softer; a limiter at −1 dBFS.
- Melodies are written note by note in the cue files; nothing is sampled or transcribed from existing music.

- Mix pass (M2): `MIX_EQ` in palelib (low-mid dip + rumble cut + a little air), voice/quiet stems capped at the full
  stem's loudness, limiter 0.84. Check every render with `python3 music/src/qa.py game/audio/music <png_dir>`.
- Cues: title, hub, field (M1); dungeon, boss (7/8, beats_per_bar 3.5), end (reuses cue_title.THEME) (M2).
