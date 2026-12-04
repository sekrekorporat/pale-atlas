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

## Status (M2, 4 Dec 01:30–01:55)
- New cues (original melodies): **dungeon** "The Drowned Belfry" C# phrygian 4/4 72 bpm, 24 bars (80 s): C# drone,
  tubular bells, seeded pizzicato drips, celesta melody; full adds low choir, tremolo strings, cello an octave down,
  timpani; voice = choir melody. **boss** "Choir Moth" B minor 7/8 (2+2+3) 140 bpm, 32 bars (48 s;
  `beats_per_bar` 3.5 = quarter beats per bar): string ostinato, kit, piano melody; full adds string melody, choir
  stabs, taiko, tom fills, piano runs (B section bars 21–28); voice = wordless "ooh" melody + stabs. **end**
  "Kindled" D dorian 3/4 60 bpm, 24 bars (72 s): the title THEME (imported from cue_title.py) slowed, music box /
  solo voice, last theme bar and outro turn to D major.
- Mix pass (palelib.render, applies to every cue): `MIX_EQ` = highpass 35 Hz, −3.5 dB at 170 Hz, −1 dB at 320 Hz,
  +1.5 dB shelf at 8 kHz, applied before loudness is measured; no stem may be louder than full's −16 LUFS (+0.5);
  limiter at 0.84 (true peak stays under −1 dBTP after Vorbis). Title cello and boss contrabass/ostinato turned
  down (100–250 Hz share was 32 % in title_full).
- Listen-check by numbers: `python3 music/src/qa.py game/audio/music [png_dir]` (LUFS, LRA, true peak, 100–250 Hz
  share, >6 kHz share, loop-seam jump, size; spectrogram PNG per full stem).

## Status (M3, 4 Dec 04:00–04:15)
- All 6 cues re-rendered with the M2 mix pass; qa: −15.3…−23.7 LUFS, TP ≤ −1.5 dBTP, mud ≤ 19 %, 19.0 MB total.
- In game: autoload `Music` (game/scripts/music_director.gd). `Music.play(cue)`, `Music.set_layer(l)`, bar-synced
  crossfades (layer 1.6 s, cue 2.4 s). Follows the game by itself: scene meta `music_cue` or scene file name → cue;
  enemies within 22 m → full (4 s hold); group "boss" → boss cue. Test: game/tests/music_test.tscn. Details in HANDOFF (m3).

## Status (Music A, art loop 6, run art06, 4 Dec 13:25–15:25): sound
Parvez (msg 36502 / MUSIC_BRIEF): "orchestra heavy and choirs", real instruments, no GM soundfont.
- **Renderer**: `music/src/palesampler.py` (our own numpy sampler; sfizz is not packaged for this arm64 machine)
  plays **VSCO 2: Community Edition** (CC0) for the orchestra and a **voice bank** built by
  `music/src/build_voices.py` from three CC0 Freesound recordings: a real choir singing one note per pitch
  (BaDoink 534114), a crowd of men singing a vowel (ShangusBurger 763914) and one sung soprano note (bevibeldesign
  315942). Choir sections: women (the choir notes), men (the same an octave lower + the crowd). Solo voice: the
  soprano note moved to each pitch with formants kept. No voice model, nobody cloned or imitated.
- **Arrangement** (melodies and harmony unchanged): `palelib.orchestrate()` gives every full stem horns under the
  whole theme and, on the theme's second half, trombones + tuba, timpani, violins an octave above (title, hub,
  end), horns an octave below and the **choir singing the theme**. Voice stems: title = solo voice on the first
  half of the theme, choir on the second; end = solo voice; hub, field, dungeon, boss = choir. Boss ostinato and
  the field's driving low strings are spiccato sections; the Belfry's low choir is the men; boss choir stabs use
  a fast attack (`palesampler.render_track`, voices shorter than 0.7 s).
- **Mix**: orchestral seating by pan, one synthesised hall (`hall_ir`, RT60 2.6 s), `MIX_EQ_SAMPLES`, full stem at
  −16 LUFS, other stems between −23 and −15.5 LUFS, limiter 0.84.
- **Shipping**: the stems are no longer in `index.pck`. `tools/deploy_web.sh` packs them into `music.pck`
  (`game/dev/pack_music.gd`), the Web preset excludes `audio/music/*.ogg`, and the `Music` autoload fetches the
  pack after start (`pack_state`: local / loading / ready / failed; a cue asked for while loading starts when the
  pack arrives). Native runs and tests read the stems from the project as before.
- **Rebuild**: `music/build.sh [cue ...]` (needs `$PALE_SAMPLES`, see music/README.md), then
  `python3 music/src/qa.py game/audio/music <png_dir>`.
- Open for Music B (iteration 7): vocal songs with invented-language lyrics, the leitmotif web, a rhythm section,
  more takes per choir note (the choir has one recording per pitch, so fast repeated notes can sound alike),
  woodwind colour (flute/oboe/clarinet/bassoon are in the sampler but only the flute is used).

## Status (Music B, art loop 7, run art07, 4 Dec 17:46–19:46): leitmotifs, rhythm section, vocal songs
- **Leitmotif web** (the tunes now quote each other):
  - *Kindling head* = the first five notes of the title theme (A D C B A). Thistlecombe and the Saltgrass Downs
    each quote it once per loop (bar 29, a horn; the solo voice doubles it in the voice stem), the Downs in their
    own key (E aeolian). The chapter-end cue already was the theme.
  - *The Pale motif* = `palelib.PALE` / `pale_motif()`: tonic+1, tonic, tonic+8, tonic+7 (in C#: D C# A G#), a
    half-step sigh and a fall. Bells open the Belfry cue with it and the men's voices sing it slowly near the end
    of the loop; the boss cue starts with it in the low piano and the trumpets + trombones (full) or the men
    (voice) throw it over the last four bars; "Belfry Lament" opens and closes with it.
- **Rhythm section**: Downs = plucked basses, a soft bass drum every other bar and a tambourine on 2 and 4 from
  bar 9; boss = bass drum on every downbeat from bar 5, tambourine on the accents, a snare push every fourth bar.
- **Belfry cue, "more choirs/solo opera" (Parvez, 4 Dec 18:37)**: `choir_mel` now also plays in the full stem (the
  choir carries the Belfry tune through the whole loop), the men's drone choir and the tutti choir are louder, and
  a solo soprano sings the second half of the tune over the choir in the full and voice stems (at pitch, then an
  octave above the falling close). Same treatment for the other cues: open.
- **Web**: `Music._on_pack` writes the downloaded pack itself (`HTTPRequest.download_file` never produced a file in
  the 4.7.2 web build, so the web build was silent from art06 until this fix).
- **Vocal songs** (`music/src/song_<id>.py` -> `game/audio/music/song_<id>.ogg` + `.json`, one mix, no stems, no
  loop; `palelib.render_song()`; `music/build.sh song_<id>`). Sung on a vowel: no lyrics and no voice model
  (the brief's invented-language words would need one, which the project rules exclude). The solo voice is built
  from two notes of one singer (Freesound 315942 + 315856, CC0), so the songs' solo lines stay between A4 and A5
  (the older solo lines of the title and end cues lie lower and are still shifted further from the recordings).
  - `lantern` "Lantern Hymn" (D dorian, 3/4, 2:45): solo + harp, the women's choir answers, refrain = the theme's
    first half by the mixed choir under a solo descant, a solo violin, third verse, then the whole theme tutti.
    Plays when a waystone is kindled, and on the title screen after 60 s without input.
  - `lament` "Belfry Lament" (C# phrygian, 4/4, 2:00): the Pale motif on bells, solo over the basses' and the men's
    drone, refrain = the head of the Belfry tune by the choir under a solo descant. Plays when the water drains.
  - `kindled` "Kindled (sung)" (G dorian, 3/4, 3:10): the main theme as a song: solo sings its first half, the
    choir its second; twice; horn; tutti chorus with the solo descant; the solo ends alone, in G major. Plays on
    the chapter-end card (the end cue comes back after it).
- **In the game**: `Music.play_song(id, alone := false)` plays a song once on its own player; the area cue ducks
  to `Music.DUCK` (0.05; 0 with `alone`), comes back when the song ends (`song_finished`). A song stops when a
  fight starts (full layer or the boss cue) and when the scene changes. `Music.SONGS` lists them; they ship in
  `music.pck` with the stems (`play_song` returns false while the pack is still loading; the story never waits).
- Open: more recorded notes for the solo voice (two notes carry everything, the line cannot go below A4 or sing
  consonants), a second choir take per pitch, woodwind colour.

## Status (art loop 8, run art08, 4 Dec 19:21–): the "NieR sound" turn, sfizz, an A/B instead of a new render
**VERDICT, read this first — Parvez, 4 Dec 20:09 (msg 36982), on the posted title clip A: "song is still bad, the
instrument quality is subpar".** The music is NOT accepted. Consequences:
- Audiobox CE/PQ is a regression alarm only. Clip A scores 7.47 / 7.96 and he calls it bad; never report a score as
  proof that a cue is good again.
- Do not rebuild the Act 1 cues on arrangement B below: it changes the player (sfizz) and the setting, not the
  recordings, and it is darker than A (4–8 kHz at −29 dB of the stem against −21 dB).
- Suspected causes, with the measurements, and the plan for one test cue: `iter_08/music_research.md` section 7
  (few-layer free recordings; solo voice and choir stretched from TWO recorded notes; nothing performed: flat
  velocities, no pedal, no swells, no rubato; dark mix; synthetic room).
- Better piano in place: **Salamander Grand Piano V3** (Yamaha C5, 16 velocity layers, Alexander Holm, **CC-BY 3.0**),
  `$PALE_SAMPLES/salamander/` (714 MB, outside git), instrument name `sfz:salamander`; `PALE_AB=d python3
  music/src/ab_title.py <out> <work>` = arrangement B with it. **The moment any shipped audio uses it, add the credit
  to CREDITS.md and to `CREDITS_TEXT` in `scripts/ui/title_screen.gd`** (CC-BY needs it; today no game audio does).
- Next sources (listed CC0, licence files not read yet): Karoryfer "Bigcat Cello", "String Cyborgs", "Emilyguitar".
- Keep the two-note voice bank off every exposed line until a real recorded voice exists.

Parvez, 19:26 (msg 36954): "for music i want u to make it similar to nier music, right now it isnt good enough. use
proper tools. search the internet". Research with sources: `/work/pale-atlas-ops/loop/iter_08/music_research.md`.

**What the reference is (style only; never a tune, a word or a recording of it):** an intimate acoustic core (piano,
acoustic guitar, harp, small strings, folk colours), ONE close, breathy, double-tracked solo female voice carrying
the tune in an invented language, choir and full orchestra saved for builds and climaxes, a kit + bass only under
action, long wet reverb, and a few themes re-arranged many times.
**Choice made for PALE ATLAS (Parvez can overrule):** acoustic core + solo voice as the bed of every Act 1 cue; the
choir and the operatic solo he asked for at 18:37 stay, as the peak of a cue.

**Measured and NOT shipped:** `palelib.opera()` (choir on the whole tune + men's drone + solo soprano over the second
half) on five cues. Audiobox CE / PQ of the full stems, iteration 7 → with the layer: boss 7.72/7.92 → 7.55/7.86,
field 7.63/7.94 → 7.50/7.90, hub 7.69/8.10 → 7.46/8.01, title 7.47/7.96 → 7.31/7.92, end 7.52/8.06 → 7.28/7.96.
All down, as the Belfry cue was in iteration 7. The game keeps the iteration-7 audio; the five renders are outside git
in `$PALE_SAMPLES/ab/iter08_opera/`. Lesson: the choir and solo are built from very few recorded notes; more of them
shows the stretching. Do not thicken them; replace the solo voice bank with more recorded notes first.

**Tools added:**
- `sfizz_render` (sfizz, BSD-2-Clause, built from source: `/work/sfizz/build.sh`, in `~/.setup.sh`).
- SFZ maps: VSCO 2 CE's `SFZ` branch copied into `$PALE_SAMPLES/vsco2/` (49 maps); VCSL's `sfz` branch (CC0) under
  `$PALE_SAMPLES/sfz/vcsl/`: Grand Piano (Kawai), Folk Harp, Baroque Tenor Recorder, Frame Drum so far. Fetch more with
  the tree of `github.com/sgossner/VCSL` branch `sfz` (one folder + one `.sfz` per instrument).
- `music/src/sfzrender.py`: a track with `inst="sfz:<name>"` is rendered by sfizz (the library authors' own velocity
  layers, round robins, releases) and goes through the same hall send / EQ / limiter / loop fold as the rest. Table
  `SFZ` holds map, gain (levelled against palesampler: sfizz plays 10–20 dB lower), pan, send.
- `music/src/ab_title.py`: the title tune on the acoustic core (grand piano, folk harp, double-tracked solo voice from
  the first note, recorder answers; full: quiet strings, cello counter line, basses, soft choir, a second voice a third
  below). `python3 ab_title.py <out> <work>` (~40 s). NOT a game cue (build.sh ignores it).
- A/B clips for Parvez's ear: `iter_08/clips/title_A_old.mp4` (in the game) and `title_B_acoustic_sfizz.mp4`.

**Still missing for that sound (in order of payoff):** (1) a real multi-note solo voice: no CC0 / CC-BY set found
(VCSL and VSCO 2 have none; "Clare Solo" is Kontakt-only, licence unverified); needs a human singer's "ah" scale under
CC0 / CC-BY, no voice models; (2) nylon / acoustic guitar (FreePats "Spanish Classical Guitar": licence to verify);
(3) a recorded hall impulse response instead of our synthesised one, bus compression; (4) re-arrange hub / field /
Belfry / end on the core once Parvez has picked A or B. When a cue ships with VCSL sounds, add VCSL to CREDITS.md and
the in-game credits (nothing of it is in the game yet).

## Status (art loop 9, side run art09m, 4 Dec 20:57–21:05): ACE-Step 1.5 title takes — blocked on HF quota
- Tool: `music/gen/acestep_take.py <name> <seed> "<caption>"` → official Space **ACE-Music/Ace-Step-v1.5**
  (gradio_client 2.7.2), endpoint **`/generation_wrapper`** (99 named endpoints; full dump of `view_api()` in
  /work/pale-atlas-assets-src/music/gen/iter09/view_api.txt). Its parameters are anonymous; mapping used:
  `selected_model` (acestep-v15-xl-turbo | acestep-v15-turbo), `generation_mode`="custom", param_4 caption,
  param_5 lyrics ("[instrumental]"), param_6 bpm, param_7 key ("D minor"), param_8 time sig ('' auto), param_9 vocal
  language, param_10 steps (8), param_11 guidance (7.0), param_12 random-seed checkbox (False), param_13 seed (str),
  param_14 reference audio (None), param_15 duration s, param_16 batch size, param_17 source audio (None),
  param_23 task "text2music", param_30 format (mp3|flac), param_32 LM "think" (True). Output 0 = first audio file,
  9 = details, 10 = status, 11 = seed, 12 = quality score. The mapping is inferred from the ACE-Step 1.5 UI order:
  check the returned `generation_details` on the first successful call.
- Result: **every call refused** — `You have exceeded your ZeroGPU quota (180s requested vs. 170s left) …
  Authenticate with a Hugging Face token for more quota`. The Space asks a fixed 180 s GPU slot whatever the
  duration/model (95 s + turbo model refused the same way); anonymous quota from our IP is below that, reset ~24 h.
- **Needs a free HF token: William/Parvez send `/secret HF_TOKEN <token>`** (huggingface.co/settings/tokens, "read"
  is enough). The script picks up `$HF_TOKEN` by itself. No third-party Space was used as a workaround.
- Licence (for when a take ships): ACE-Step 1.5 = MIT; credit line "Title music generated with ACE-Step 1.5
  (ACE Studio & StepFun, MIT licence), arranged by the PALE ATLAS team" in CREDITS.md + in-game CREDITS_TEXT.
