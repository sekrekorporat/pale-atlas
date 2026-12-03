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
    def __init__(self, name, ch, prog, stems, vol=100, pan=64, vel_scale=None):
        self.name, self.ch, self.prog, self.stems = name, ch, prog, set(stems)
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


def _run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode:
        sys.stderr.write(r.stderr[-2000:])
        raise SystemExit(f"failed: {' '.join(cmd[:3])}")
    return r


def measure_lufs(wav):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", wav, "-af", "loudnorm=print_format=json", "-f", "null", "-"],
                       capture_output=True, text=True)
    js = r.stderr[r.stderr.rfind("{"):r.stderr.rfind("}") + 1]
    return float(json.loads(js)["input_i"])


def render(song, outdir, workdir, target_lufs=-16.0, quality=4):
    """Render every stem: MIDI x2 loops -> FluidSynth WAV -> keep the 2nd loop (seamless, reverb tail included)
    -> same gain for all stems (full stem hits target LUFS) -> limiter -> OGG Vorbis."""
    os.makedirs(outdir, exist_ok=True)
    os.makedirs(workdir, exist_ok=True)
    sr = 44100
    L = int(round(song.loop_seconds * sr))
    wavs = {}
    for stem in STEMS:
        mid = os.path.join(workdir, f"{song.cue}_{stem}.mid")
        raw = os.path.join(workdir, f"{song.cue}_{stem}_raw.wav")
        cut = os.path.join(workdir, f"{song.cue}_{stem}_loop.wav")
        song.write_mid(mid, stem)
        _run(["fluidsynth", "-ni", "-q", "-g", "0.45", "-r", str(sr),
              "-o", "synth.reverb.room-size=0.78", "-o", "synth.reverb.level=0.55",
              "-o", "synth.reverb.width=0.9", "-o", "synth.reverb.damp=0.35",
              "-o", "synth.chorus.active=0",
              "-F", raw, SF2, mid])
        _run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", raw,
              "-af", f"atrim=start_sample={L}:end_sample={2 * L},asetpts=N/SR/TB,{MIX_EQ}", cut])
        wavs[stem] = cut
    gain = target_lufs - measure_lufs(wavs["full"])
    info = {"cue": song.cue, "bpm": song.bpm, "beats_per_bar": song.bpb, "bars": song.bars,
            "loop_seconds": round(L / sr, 4), "loop_samples": L, "gain_db": round(gain, 2), "stems": {}}
    for stem, w in wavs.items():
        ogg = os.path.join(outdir, f"{song.cue}_{stem}.ogg")
        # Mix rule (M2): no stem may end up louder than the full stem's target, so layer crossfades never jump
        # up in level (the voice stems of dungeon/end came out 4-5 LU hot before this).
        g = gain if stem == "full" else min(gain, target_lufs + 0.5 - measure_lufs(w))
        info["stems"][stem] = {"gain_db": round(g, 2)}
        _run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", w,
              "-af", f"volume={g:.2f}dB,alimiter=limit=0.84:level=false",
              "-c:a", "libvorbis", "-q:a", str(quality), ogg])
        info["stems"][stem].update({"file": os.path.basename(ogg), "lufs": round(measure_lufs(ogg), 1),
                                    "kb": os.path.getsize(ogg) // 1024})
    with open(os.path.join(outdir, f"{song.cue}.json"), "w") as f:
        json.dump(info, f, indent=1)
    return info
