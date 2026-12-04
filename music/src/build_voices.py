"""Build the PALE ATLAS choir + solo-voice sample bank from CC0 recordings of real people singing.

Sources (Freesound, all CC0 1.0; public previews, no account needed; see CREDITS.md):
  534114  BaDoink        "Choir Full Octave wExample"   a real choir, one note per semitone C4..C5
  763914  ShangusBurger  "CRWDSing_Uh Vowel Sung Near F 02" (Shane Vincent, GameSoundCon 2024): a crowd sings "uh" on F3
  315942  bevibeldesign  "high note"                    a woman holds a high G with vibrato
  315856  bevibeldesign  "Female singing an E"          the same singer holds an E5 (loopable)
Output: $PALE_SAMPLES/voices/bank/<voice>_<midi*100>.wav, read by palesampler.py:
  choir      the choir notes, slowed x3 (long notes without short loops), level evened out; two zones above C5
  choir_men  the same notes an octave down with the formants left to drop (deeper voices)
  men        the crowd on F3 moved to five pitches with formants kept
  solo       the solo voice: the G and the E, the E moved down in steps of two semitones with formants kept
Nothing here imitates a named singer or choir; pitch/time changes use Rubber Band (GPL tool, not shipped).
Usage: python3 build_voices.py   (needs ffmpeg + rubberband-cli; ~1 min)
"""
import os, subprocess, sys
import numpy as np
import soundfile as sf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from palesampler import ROOT, SR, f0

SRC = os.path.join(ROOT, "voices")
OUT = os.path.join(SRC, "bank")
TMP = os.path.join(SRC, "tmp")
os.makedirs(OUT, exist_ok=True)
os.makedirs(TMP, exist_ok=True)


def read(i):
    x, sr = sf.read(os.path.join(SRC, "fs_%d.wav" % i), dtype="float32", always_2d=True)
    assert sr == SR
    return np.repeat(x, 2, axis=1) if x.shape[1] == 1 else x[:, :2]


def rms_env(x, win=0.2):
    n = int(win * SR)
    c = np.concatenate([[0.0], np.cumsum((x.astype(np.float64) ** 2).mean(axis=1))])
    i = np.arange(len(x))
    lo, hi = np.maximum(0, i - n // 2), np.minimum(len(x), i + n // 2)
    return np.sqrt((c[hi] - c[lo]) / np.maximum(1, hi - lo) + 1e-12)


def even(x, target=0.11, max_gain=8.0, fade=0.12):
    """Even out the loudness of a held note (so crossfade loops do not pump), soft fade at both ends."""
    g = np.minimum(max_gain, target / rms_env(x, 0.3))
    y = x * g[:, None].astype(np.float32)
    n = int(fade * SR)
    y[:n] *= np.linspace(0, 1, n, dtype=np.float32)[:, None]
    y[-n:] *= np.linspace(1, 0, n, dtype=np.float32)[:, None]
    return y


def midi_of(x):
    m = x.mean(axis=1)
    vals = []
    for a in range(int(0.25 * len(m)), int(0.8 * len(m)), int(0.1 * SR)):
        f, c = f0(m[a:a + int(0.12 * SR)], lo=70, hi=1200)
        if c > 0.5:
            vals.append(69 + 12 * np.log2(f / 440.0))
    return float(np.median(vals))


def rb(x, name, stretch=1.0, semis=0.0, formant=False):
    a, b = os.path.join(TMP, name + "_in.wav"), os.path.join(TMP, name + "_out.wav")
    sf.write(a, x, SR)
    cmd = ["rubberband", "-q", "--fine", "-t", str(stretch), "-p", str(semis)] + (["-F"] if formant else []) + [a, b]
    subprocess.run(cmd, check=True)
    y, _ = sf.read(b, dtype="float32", always_2d=True)
    return y


def save(voice, midi, x):
    pk = np.abs(x).max()
    if pk > 0.95:
        x = x * (0.95 / pk)
    sf.write(os.path.join(OUT, "%s_%d.wav" % (voice, int(round(midi * 100)))), x, SR, subtype="PCM_16")
    print("  %s %.2f  %.1f s" % (voice, midi, len(x) / SR))


# --- choir: split the octave file into its 12 notes (silence between them is not complete: use the level dips)
x = read(534114)
env = rms_env(x, 0.08)
half = np.nonzero(env[: int(34 * SR)] > 0.02)[0]
# note starts: a rise through the threshold after a dip
loud = env > 0.035
edges = np.nonzero(loud[1:] & ~loud[:-1])[0]
starts = [e for e in edges if e < 33.5 * SR]
starts = [s for i, s in enumerate(starts) if i == 0 or s - starts[i - 1] > 1.5 * SR]
print("choir notes found:", len(starts))
for i, s in enumerate(starts):
    e = starts[i + 1] if i + 1 < len(starts) else s + int(2.75 * SR)
    note = x[max(0, s - int(0.05 * SR)): e - int(0.12 * SR)]
    if len(note) < 1.5 * SR:
        continue
    m = midi_of(note)
    if not (59.5 < m < 72.6):
        continue
    save("choir", m, even(rb(note, "ch", stretch=3.0)))
    save("choir_men", m - 12, even(rb(note, "chm", stretch=3.0, semis=-12)))
    if m > 71.5:
        for up in (3, 6):
            save("choir", m + up, even(rb(note, "chu", stretch=3.0, semis=up, formant=True)))

# --- men: the crowd holding "uh" on F3
x = read(763914)
body = x[int(1.6 * SR): int(7.0 * SR)]
m0 = midi_of(body)
for sh in (-6, -3, 0, 3, 6):
    y = rb(body, "men", stretch=1.6, semis=sh, formant=True) if sh else rb(body, "men", stretch=1.6)
    save("men", m0 + sh, even(y, target=0.1))

# --- solo voice: two held notes of the same singer (Music B, art loop 7): the high G with natural vibrato and a
# loopable E5. Every solo pitch from C5 up is now at most 4 semitones from a real sung note (was up to 14).
rm_old = [f for f in os.listdir(OUT) if f.startswith("solo_")]
for f in rm_old:
    os.remove(os.path.join(OUT, f))
x = read(315942)
body = x[int(0.22 * SR): int(11.3 * SR)]
m0 = midi_of(body)
save("solo", m0, even(body, target=0.12, max_gain=3.0, fade=0.03))
save("solo", m0 - 1.5, even(rb(body, "solo", semis=-1.5, formant=True), target=0.12, max_gain=3.0, fade=0.03))
x = read(315856)
e0 = midi_of(x)
# the E is 2.4 s and steady ("no attack, loopable"): slowed x4 like the choir notes, so long notes need no short loop
for sh in (0, -2, -4, -6, -8, -10, -12):
    y = rb(x, "soloE", stretch=4.0, semis=sh, formant=True) if sh else rb(x, "soloE", stretch=4.0)
    save("solo", e0 + sh, even(y, target=0.12, max_gain=3.0, fade=0.05))
