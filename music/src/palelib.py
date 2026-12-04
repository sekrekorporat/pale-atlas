"""PALE ATLAS music helper: compose cues as data, write one MIDI per stem, render with FluidSynth.

All melodies, harmonies and arrangements in music/src/*.py are original, written for this project.
Times are in quarter-note beats. A cue is one seamless loop; every stem of a cue has the same length.
Stems are complete mixes: quiet (exploring), full (combat/danger), voice (story beats); the game crossfades
between them at the same playback position.
"""
import json, os, random, re, subprocess, sys
import mido

NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
STEMS = ("quiet", "full", "voice")
# Mix pass (M2): the GM strings/cello/choir pile up at 100-250 Hz (muddy, heavy low end in the spectrograms).
# Rumble cut below 35 Hz, a broad -3 dB dip at 170 Hz, a little air back at 8 kHz. Applied to every stem
# before loudness is measured, so the -16 LUFS target still holds.
MIX_EQ = "highpass=f=35:poles=2,equalizer=f=170:t=o:w=1.2:g=-3.5,equalizer=f=320:t=o:w=1:g=-1,highshelf=f=8000:g=1.5"
# Music A (art loop 6): real samples carry less low-mid build-up than the GM patches did; a lighter pass.
MIX_EQ_SAMPLES = "highpass=f=32:poles=2,equalizer=f=230:t=o:w=1.3:g=-2,highshelf=f=9000:g=1"
SF2 = os.environ.get("PALE_SF2", "/usr/share/sounds/sf2/FluidR3_GM.sf2")


def n(name):
    """'C#4' / 'Bb3' / 'E5' -> MIDI number (C4 = 60)."""
    m = re.fullmatch(r"([A-G])([#b]?)(-?\d)", name)
    if not m:
        raise ValueError(name)
    v = NOTE[m.group(1)] + {"#": 1, "b": -1, "": 0}[m.group(2)]
    return 12 * (int(m.group(3)) + 1) + v


def ns(s):
    return [n(x) for x in s.split()]


class Track:
    def __init__(self, name, ch, prog, stems, vol=100, pan=64, vel_scale=None, inst=None, gain=0.0):
        self.name, self.ch, self.prog, self.stems = name, ch, prog, set(stems)
        self.inst, self.gain = inst, gain  # sampler instrument (palesampler) + trim in dB; None = from the GM program
        self.vol, self.pan = vol, pan
        self.vel_scale = vel_scale or {}  # per-stem velocity multiplier
        self.notes = []  # (start, dur, pitch, vel)

    def add(self, start, dur, pitch, vel=80):
        if isinstance(pitch, str):
            pitch = n(pitch)
        self.notes.append((float(start), float(dur), int(pitch), int(vel)))

    def line(self, start, seq, vel=80, legato=0.95):
        """seq: list of (pitch|None, dur). Returns end time."""
        t = start
        for p, d in seq:
            if p is not None:
                self.add(t, d * legato, p, vel)
            t += d
        return t

    def chord(self, start, dur, pitches, vel=70):
        for p in pitches:
            self.add(start, dur, p, vel)


class Song:
    def __init__(self, cue, bpm, beats_per_bar, bars, seed=1):
        self.cue, self.bpm, self.bpb, self.bars = cue, bpm, beats_per_bar, bars
        self.loop_beats = beats_per_bar * bars
        self.tracks = []
        self.rng = random.Random(seed)
        self.eq = ""  # extra ffmpeg EQ for this cue's mix, after MIX_EQ_SAMPLES (e.g. a low-mid dip for low-string cues)

    @property
    def loop_seconds(self):
        return self.loop_beats * 60.0 / self.bpm

    def track(self, *a, **k):
        t = Track(*a, **k)
        self.tracks.append(t)
        return t

    def write_mid(self, path, stem, repeats=2, tpb=480):
        mid = mido.MidiFile(ticks_per_beat=tpb)
        meta = mido.MidiTrack()
        meta.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(self.bpm), time=0))
        mid.tracks.append(meta)
        rng = random.Random(hash((self.cue, stem)) & 0xFFFF)
        for tr in self.tracks:
            if stem not in tr.stems:
                continue
            mt = mido.MidiTrack()
            ev = [(0, 0, mido.Message("program_change", channel=tr.ch, program=tr.prog, time=0)) if tr.ch != 9 else None,
                  (0, 0, mido.Message("control_change", channel=tr.ch, control=7, value=tr.vol, time=0)),
                  (0, 0, mido.Message("control_change", channel=tr.ch, control=10, value=tr.pan, time=0))]
            ev = [e for e in ev if e]
            sc = tr.vel_scale.get(stem, 1.0)
            for r in range(repeats):
                off = r * self.loop_beats
                for (s, d, p, v) in tr.notes:
                    jit = 0 if tr.ch == 9 else rng.uniform(-0.012, 0.012)  # humanise (tiny)
                    st = max(0.0, s + off + jit)
                    vel = max(1, min(127, int(v * sc + rng.randint(-4, 4))))
                    a = int(round(st * tpb))
                    b = int(round((s + off + d) * tpb))
                    ev.append((a, 1, mido.Message("note_on", channel=tr.ch, note=p, velocity=vel, time=0)))
                    ev.append((max(a + 1, b), 0, mido.Message("note_off", channel=tr.ch, note=p, velocity=0, time=0)))
            # tail: a few silent beats so reverb can ring out
            end = int((repeats * self.loop_beats + 4) * tpb)
            ev.append((end, 0, mido.Message("control_change", channel=tr.ch, control=123, value=0, time=0)))
            ev.sort(key=lambda e: (e[0], e[1]))
            last = 0
            for t, _, m in ev:
                mt.append(m.copy(time=t - last))
                last = t
            mid.tracks.append(mt)
        mid.save(path)


# Music B (art loop 7) leitmotifs, shared by the cues.
# PALE: the Pale's own 4-note cell, two falling semitones a fifth apart (b2-1, b6-5 of the cue's tonic), short-short-long-long.
PALE = ((1, .5), (0, .5), (8, 1.0), (7, 2.0))


def pale_motif(track, t, tonic, vel=70, scale=1.0, legato=1.0):
    """Write the Pale motif on `track` at beat t; `tonic` = MIDI pitch of the tonic below the cell; scale stretches it."""
    for off, d in PALE:
        track.add(t, d * scale * legato, tonic + off, vel)
        t += d * scale
    return t


def fit(p, lo, hi):
    """Move a pitch by octaves into [lo, hi]."""
    while p < lo:
        p += 12
    while p > hi:
        p -= 12
    return p


def orchestrate(S, B, bars, VO, theme, t0, big_from=None, level=0.0, brass=True, timp=True, choir=True,
                violins=True, horn_theme=True, stems=("full",)):
    """Music A (art loop 6, Parvez: "orchestra heavy and choirs"): the symphonic layer of a full stem.
    `bars` = chord name per bar, `VO[chord]` = voicing (root first), `theme` = bars of (pitch, beats) starting at beat
    t0. Horns hold the harmony under the whole theme; from bar `big_from` of the theme (default: its second half)
    the tutti comes in: trombones + tuba on root and fifth, timpani, violins an octave above the theme, horns an
    octave below it, and the choir singing the theme. Returns the new tracks by name."""
    nb = len(theme)
    big_from = nb // 2 if big_from is None else big_from
    tb0 = int(round(t0 / B))
    st = set(stems)
    g = level
    T = {
        "horns": S.track("horns", 11, 60, st, vol=100, inst="horns", gain=g - 2),
        "trombones": S.track("trombones", 12, 57, st, vol=100, inst="trombones", gain=g + 1),
        "tuba": S.track("tuba", 13, 58, st, vol=100, inst="tuba", gain=g + 3),
        "timpani": S.track("timpani_orch", 14, 47, st, vol=100, inst="timpani", gain=g + 3),
        "choir": S.track("choir_full", 15, 52, st, vol=100, inst="choir", gain=g),
        "violins": S.track("violins_theme", 16, 48, st, vol=100, inst="violins", gain=g - 1),
        "horn_theme": S.track("horn_theme", 17, 60, st, vol=100, inst="horns", gain=g - 1),
    }
    for bar, c in enumerate(bars):
        k = bar - tb0
        if not 0 <= k < nb:
            continue
        t = bar * B
        v = VO[c]
        big = k >= big_from
        swell = min(10, (k - big_from) * 2) if big else 0
        T["horns"].chord(t, B * .97, [fit(v[1], 53, 64), fit(v[2], 57, 68)], 50 + (12 if big else (k % 4) * 2))
        if big and brass:
            T["trombones"].chord(t, B * .97, [fit(v[0], 41, 52), fit(v[1], 46, 57)], 60 + swell)
            T["tuba"].add(t, B * .97, fit(v[0], 29, 40), 60 + swell)
        if timp:
            if big:
                T["timpani"].add(t, 1.0, fit(v[0], 36, 47), 74 + swell)
                if k % 2 == 1:
                    T["timpani"].add(t + B - B / 6.0, .5, fit(v[0], 36, 47), 56)
            elif k == big_from - 1:  # a short crescendo roll into the tutti
                for j in range(6):
                    T["timpani"].add(t + B * (0.5 + j / 12.0), .3, fit(v[0], 36, 47), 40 + j * 8)
            elif k % 4 == 0:
                T["timpani"].add(t, 1.0, fit(v[0], 36, 47), 52)
    pitches = [n(p) if isinstance(p, str) else p for seq in theme for p, _d in seq if p is not None]
    lo, hi = min(pitches), max(pitches)
    ch_sh = 0
    while hi + ch_sh > 81:
        ch_sh -= 12
    for k, seq in enumerate(theme):
        if k < big_from:
            continue
        t = t0 + k * B
        num = [((n(p) if isinstance(p, str) else p) if p is not None else None, d) for p, d in seq]
        if choir:
            T["choir"].line(t, [(p + ch_sh if p is not None else None, d) for p, d in num], vel=84, legato=1.0)
        if violins and hi + 12 <= 98:
            T["violins"].line(t, [(p + 12 if p is not None else None, d) for p, d in num], vel=80, legato=1.0)
        if horn_theme:
            T["horn_theme"].line(t, [(fit(p - 12, 45, 72) if p is not None else None, d) for p, d in num], vel=76, legato=.98)
    return T


def opera(S, B, bars, VO, theme, t0, T=None, solo_from=None, stems=("full", "voice"), choir_gain=2.5, solo_gain=3.0,
          men=True, men_stems=("full",), min_beats=1.0):
    """Parvez, 4 Dec 18:37 (msg 36898): "more choirs/solo opera" (art loop 8; the Belfry cue got it by hand in 7).
    On top of orchestrate(): (1) the mixed choir sings the theme from its FIRST bar (orchestrate only gives it the
    second half) and is lifted by `choir_gain` dB; (2) a low men's choir holds root + fifth under the whole theme;
    (3) a solo soprano sings the tune over the choir from bar `solo_from` of the theme (default: its second half), in
    long notes (anything shorter than `min_beats` is tied to the note before) and moved by whole octaves, bar by
    bar, into C5-B5: the two recorded notes of the singer are E5 and G5, so nothing is shifted further than a third
    or so. `T` = the dict orchestrate() returned. Returns the new tracks.
    MEASURED, NOT SHIPPED (art loop 8): on boss / field / hub / title / end this layer lowered Audiobox CE by 0.13-0.24
    and PQ by 0.04-0.10 against iteration 7 (numbers in docs/MUSIC.md), the same drop the Belfry cue took; no cue calls it.
    Kept for the A/B record: a thicker choir on a two-note voice bank is not the way to the sound Parvez asked for."""
    nb = len(theme)
    solo_from = nb // 2 if solo_from is None else solo_from
    tb0 = int(round(t0 / B))
    num = [[((n(p) if isinstance(p, str) else p) if p is not None else None, d) for p, d in seq] for seq in theme]
    out = {}
    if T is not None and "choir" in T:
        pitches = [p for seq in num for p, _d in seq if p is not None]
        ch_sh = 0
        while max(pitches) + ch_sh > 81:
            ch_sh -= 12
        for k in range(nb // 2):  # orchestrate() wrote bars nb//2.. already
            T["choir"].line(t0 + k * B, [(p + ch_sh if p is not None else None, d) for p, d in num[k]], vel=74, legato=1.0)
        T["choir"].gain += choir_gain
    if men:
        mn = S.track("men_drone", 19, 52, set(men_stems), vol=100, inst="choir_low", gain=1.0)
        for bar, c in enumerate(bars):
            k = bar - tb0
            if 0 <= k < nb:
                v = VO[c]
                mn.chord(bar * B, B * .99, [fit(v[0], 40, 51), fit(v[1], 45, 56)], 56 + min(14, k))
        out["men"] = mn
    so = S.track("opera_solo", 20, 53, set(stems), vol=100, pan=64, inst="solo", gain=solo_gain)
    for k in range(solo_from, nb):
        seq = [(p, d) for p, d in num[k]]
        ps = [p for p, _d in seq if p is not None]
        if not ps:
            continue
        # one octave shift for the whole bar: the one that leaves the fewest semitones outside C5-B5
        sh = min((-24, -12, 0, 12, 24), key=lambda x: (sum(max(0, 72 - (p + x)) + max(0, (p + x) - 83) for p in ps), abs(x)))
        merged = []
        for p, d in seq:
            if merged and (d < min_beats or p is None and k < nb - 1):
                merged[-1] = (merged[-1][0], merged[-1][1] + d)
            else:
                merged.append((p + sh if p is not None else None, d))
        so.line(t0 + k * B, merged, vel=90, legato=1.0)
    out["solo"] = so
    return out


def solo_takes(choir_track, S, t_from, t_to, stems=("voice",), gain=0.0):
    """Hand the notes of `choir_track` between two beats to the solo voice (quiet verse before the choir)."""
    so = S.track("solo_voice", 18, 53, set(stems), vol=100, inst="solo", gain=gain)
    keep = []
    for note in choir_track.notes:
        (so.notes if t_from <= note[0] < t_to else keep).append(note)
    choir_track.notes[:] = keep
    return so


def _run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode:
        sys.stderr.write(r.stderr[-2000:])
        raise SystemExit(f"failed: {' '.join(cmd[:3])}")
    return r


def encode_loop(wav, ogg, gain_db, L, quality=4):
    """Gain + limiter + Ogg Vorbis. The limiter runs over two copies of the loop and the second is kept, so its
    gain is the same on both sides of the loop point (a single pass left a level step there)."""
    _run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-stream_loop", "1", "-i", wav,
          "-af", f"volume={gain_db:.2f}dB,alimiter=limit=0.84:level=false,atrim=start_sample={L},asetpts=PTS-STARTPTS",
          "-c:a", "libvorbis", "-q:a", str(quality), ogg])


def measure_lufs(wav):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", wav, "-af", "loudnorm=print_format=json", "-f", "null", "-"],
                       capture_output=True, text=True)
    js = r.stderr[r.stderr.rfind("{"):r.stderr.rfind("}") + 1]
    return float(json.loads(js)["input_i"])


def render(song, outdir, workdir, target_lufs=-16.0, quality=4, verbose=False):
    """Render every stem with the sample renderer (palesampler: VSCO 2 CE orchestra + the built choir / solo voice):
    one pass of the loop + its tail folded back onto the start (exact loop, the hall tail of the end is in the start) -> same gain
    for all stems (full stem hits target LUFS) -> limiter -> OGG Vorbis."""
    import math
    import numpy as np
    import soundfile as sf
    import palesampler as ps
    os.makedirs(outdir, exist_ok=True)
    os.makedirs(workdir, exist_ok=True)
    sr = ps.SR
    L = int(round(song.loop_seconds * sr))
    tail = int(8.0 * sr)  # one pass + its tail (held notes, releases, hall), folded back onto the start: exact loop
    total = L + tail
    spb = 60.0 / song.bpm
    wavs = {}
    # Track by track (one render per velocity scale), added straight into the stems that use it: keeps memory at
    # six stem buffers + one track instead of a cache of every track (a 90 s cue with 18 tracks passed 3 GB).
    import zlib
    mixes = {st: np.zeros((total, 2), np.float32) for st in STEMS}
    sends = {st: np.zeros((total, 2), np.float32) for st in STEMS}
    used_sfz = False
    for ti, tr in enumerate(song.tracks):
        inst = tr.inst or ("drums" if tr.ch == 9 else ps.GM.get(tr.prog, "piano"))
        by_sc = {}
        for st in STEMS:
            if st in tr.stems:
                by_sc.setdefault(tr.vel_scale.get(st, 1.0), []).append(st)
        for sc, sts in by_sc.items():
            if inst == "wind":
                xf = int(2.0 * sr)  # a noise bed has no period: crossfade its end into its start instead
                w = ps.wind(L + xf, seed=ti + 3, level=0.02 * tr.vol / 46.0)
                k = np.sqrt(np.linspace(0.0, 1.0, xf, dtype=np.float32))[:, None]
                w[:xf] = w[:xf] * k + w[L:L + xf] * k[::-1]
                dry, wet = np.concatenate([w[:L], np.zeros((total - L, 2), np.float32)]), None
            else:
                rng = random.Random(zlib.crc32(f"{song.cue}/{tr.name}".encode()) & 0xFFFF)
                notes = [(s * spb, d * spb, p, int(v * sc + rng.randint(-5, 5))) for (s, d, p, v) in tr.notes]
                g = 20 * math.log10(max(tr.vol, 1) / 100.0) + tr.gain
                if inst.startswith("sfz:"):  # an SFZ instrument through sfizz (sfzrender.py)
                    import sfzrender
                    dry, wet = sfzrender.render_track(notes, inst[4:], total, seed=ti * 7 + 1, gain_db=g)
                    used_sfz = True
                else:
                    dry, wet = ps.render_track(notes, inst, total, seed=ti * 7 + 1, gain_db=g)
            if verbose and "full" in sts:
                d = dry[:L]
                print("   %-14s %-13s %6.1f dB rms" % (tr.name, inst, 20 * math.log10(float(np.sqrt((d ** 2).mean())) + 1e-9)))
            for st in sts:
                mixes[st] += dry
                if wet is not None and len(wet) == total:
                    sends[st] += wet
            del dry, wet
        if len(ps._wav) > 220:  # the sample cache: bounded
            ps._wav.clear()
    for stem in STEMS:
        mix = mixes[stem]
        mix += ps.reverb(sends[stem], level=0.55)
        sends[stem] = None
        raw = os.path.join(workdir, f"{song.cue}_{stem}_raw.wav")
        cut = os.path.join(workdir, f"{song.cue}_{stem}_loop.wav")
        loop = mix[:L].copy()
        loop[:tail] += mix[L:L + tail]
        pk = float(np.abs(loop).max()) or 1.0
        # the EQ runs over two copies of the loop and the second is kept, so the filters are settled at the seam too
        sf.write(raw, np.concatenate([loop, loop]) * min(1.0, 0.7 / pk), sr, subtype="FLOAT")
        eq = os.path.join(workdir, f"{song.cue}_{stem}_eq.wav")
        _run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", raw, "-af", MIX_EQ_SAMPLES + ("," + song.eq if song.eq else ""), "-c:a", "pcm_f32le", eq])
        y, _sr = sf.read(eq, dtype="float32")
        sf.write(cut, y[L:2 * L], sr, subtype="FLOAT")
        wavs[stem] = (cut, min(1.0, 0.7 / pk))
    # one gain for the cue: undo the per-stem safety scaling first so the stems keep their relative levels
    ref = wavs["full"][1]
    gain = target_lufs - measure_lufs(wavs["full"][0])
    info = {"cue": song.cue, "bpm": song.bpm, "beats_per_bar": song.bpb, "bars": song.bars,
            "loop_seconds": round(L / sr, 4), "loop_samples": L, "gain_db": round(gain, 2), "stems": {},
            "renderer": "palesampler (VSCO 2 CE + built choir/solo voice)" + (" + sfizz (SFZ: VSCO 2 CE, VCSL)" if used_sfz else "")}
    for stem, (w, k) in wavs.items():
        ogg = os.path.join(outdir, f"{song.cue}_{stem}.ogg")
        g = gain + 20 * math.log10(ref / k)
        if stem != "full":  # mix rule (M2): no stem louder than the full stem's target
            m = measure_lufs(w)
            g = min(g, target_lufs + 0.5 - m)
            g = max(g, target_lufs - 7.0 - m)  # Music A: and none more than 7 LU under it (the full stem got heavier)
        info["stems"][stem] = {"gain_db": round(g, 2)}
        encode_loop(w, ogg, g, L, quality)
        info["stems"][stem].update({"file": os.path.basename(ogg), "lufs": round(measure_lufs(ogg), 1),
                                    "kb": os.path.getsize(ogg) // 1024})
    with open(os.path.join(outdir, f"{song.cue}.json"), "w") as f:
        json.dump(info, f, indent=1)
    return info


def render_song(song, outdir, workdir, target_lufs=-17.0, quality=4, tail_s=7.0, verbose=False):
    """Music B (art loop 7): a SONG is played once, not looped: one mix of all tracks, the hall tail rings out at the
    end, 20 ms fade-in / 1.5 s fade-out, -17 LUFS (one under the cues' full stems, it plays over a ducked cue).
    Writes song_<id>.ogg + song_<id>.json (seconds, bpm, title) into outdir."""
    import math, zlib
    import numpy as np
    import soundfile as sf
    import palesampler as ps
    os.makedirs(outdir, exist_ok=True)
    os.makedirs(workdir, exist_ok=True)
    sr = ps.SR
    L = int(round(song.loop_seconds * sr))
    total = L + int(tail_s * sr)
    spb = 60.0 / song.bpm
    mix = np.zeros((total, 2), np.float32)
    send = np.zeros((total, 2), np.float32)
    for ti, tr in enumerate(song.tracks):
        inst = tr.inst or ("drums" if tr.ch == 9 else ps.GM.get(tr.prog, "piano"))
        rng = random.Random(zlib.crc32(f"{song.cue}/{tr.name}".encode()) & 0xFFFF)
        notes = [(s * spb, d * spb, p, int(v + rng.randint(-5, 5))) for (s, d, p, v) in tr.notes]
        g = 20 * math.log10(max(tr.vol, 1) / 100.0) + tr.gain
        dry, wet = ps.render_track(notes, inst, total, seed=ti * 7 + 1, gain_db=g)
        if verbose:
            print("   %-14s %-13s %6.1f dB rms" % (tr.name, inst, 20 * math.log10(float(np.sqrt((dry ** 2).mean())) + 1e-9)))
        mix += dry
        if wet is not None and len(wet) == total:
            send += wet
        del dry, wet
        if len(ps._wav) > 220:
            ps._wav.clear()
    mix += ps.reverb(send, level=0.6)
    fo = int(1.5 * sr)
    mix[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)[:, None] ** 2
    fi = int(0.02 * sr)
    mix[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)[:, None]
    pk = float(np.abs(mix).max()) or 1.0
    name = "song_" + song.cue
    raw = os.path.join(workdir, name + "_raw.wav")
    eq = os.path.join(workdir, name + "_eq.wav")
    sf.write(raw, mix * min(1.0, 0.7 / pk), sr, subtype="FLOAT")
    _run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", raw, "-af", MIX_EQ_SAMPLES + ("," + song.eq if song.eq else ""), "-c:a", "pcm_f32le", eq])
    gain = target_lufs - measure_lufs(eq)
    ogg = os.path.join(outdir, name + ".ogg")
    _run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", eq, "-af", f"volume={gain:.2f}dB,alimiter=limit=0.84:level=false",
          "-c:a", "libvorbis", "-q:a", str(quality), ogg])
    info = {"song": song.cue, "title": getattr(song, "title", song.cue), "bpm": song.bpm, "beats_per_bar": song.bpb, "bars": song.bars,
            "seconds": round(total / sr, 2), "gain_db": round(gain, 2), "file": os.path.basename(ogg),
            "lufs": round(measure_lufs(ogg), 1), "kb": os.path.getsize(ogg) // 1024,
            "renderer": "palesampler (VSCO 2 CE + built choir/solo voice)"}
    with open(os.path.join(outdir, name + ".json"), "w") as f:
        json.dump(info, f, indent=1)
    return info
