"""PALE ATLAS sample renderer (art loop iteration 6, "Music A — sound").

Replaces FluidSynth + the FluidR3 GM soundfont. Plays the cue data of palelib.Song with real recordings:
  * orchestra: Versilian Studios Chamber Orchestra 2 Community Edition (VSCO 2 CE, CC0), read straight from the
    library's note-named WAV files (no soundfont in between);
  * choir + solo voice: built by music/src/build_voices.py from CC0 recordings of real people singing
    (see CREDITS.md), never a GM "choir aahs" patch.
The raw libraries are NOT in git: $PALE_SAMPLES (default /work/pale-atlas-assets-src/music) must hold
`vsco2/` (github.com/sgossner/VSCO-2-CE) and `voices/bank/` (build_voices.py).

A small numpy sampler: nearest recorded note -> resampled to pitch, velocity layers, round robins, attack / release
envelopes, crossfade loops for notes longer than the recording, humanised timing + velocity, orchestral seating
(pan) and one shared hall reverb (our own synthesised impulse response).
"""
import glob, json, os, re, random
import numpy as np
import soundfile as sf
from scipy.signal import fftconvolve, butter, lfilter, resample_poly

SR = 44100
ROOT = os.environ.get("PALE_SAMPLES", "/work/pale-atlas-assets-src/music")
V = os.path.join(ROOT, "vsco2")
VOX = os.path.join(ROOT, "voices", "bank")
CACHE = os.path.join(ROOT, "bank_cache.json")
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
DYN = {"ppp": 0, "pp": 1, "p": 2, "mp": 3, "mf": 4, "f": 5, "ff": 6, "fff": 7}

# name -> (folder under vsco2, kind, attack s, release s, gain dB, pan -1..1, reverb send 0..1)
# kind: "sus" = held (looped if the note outlasts the recording), "shot" = rings out by itself, "damp" = rings but
# is damped a little after the note ends (piano, harp).
INSTR = {
    "violins":   ("Strings/Violin Section/susVib", "sus", .09, .32, 0, -.45, .34),
    "violins_trem": ("Strings/Violin Section/Trem", "sus", .06, .28, -1, -.45, .34),
    "violins_spic": ("Strings/Violin Section/Spic", "shot", 0, .2, 0, -.45, .3),
    "violins_pizz": ("Strings/Violin Section/Pizz", "shot", 0, .2, 2, -.45, .3),
    "violas":    ("Strings/Viola Section/susvib", "sus", .1, .34, 0, .15, .34),
    "violas_spic": ("Strings/Viola Section/spic", "shot", 0, .2, 0, .15, .3),
    "celli":     ("Strings/Cello Section/susvib", "sus", .1, .36, 4, .42, .32),
    "celli_spic": ("Strings/Cello Section/spic", "shot", 0, .2, 1, .42, .3),
    "celli_pizz": ("Strings/Cello Section/pizzT", "shot", 0, .2, 3, .42, .3),
    "basses":    ("Strings/Solo Contrabass/SusVib", "sus", .1, .36, 1, .55, .28),
    "basses_pizz": ("Strings/Solo Contrabass/Pizz", "shot", 0, .25, 3, .55, .26),
    "solo_violin": ("Strings/Solo Violin/Arco Vib", "sus", .07, .25, -1, -.25, .36),
    "harp":      ("Strings/Harp", "damp", 0, .9, 3, -.6, .34),
    "horns":     ("Brass/F Horn/sus", "sus", .07, .3, 1, -.2, .42),
    "trumpet":   ("Brass/Trumpet/sus", "sus", .05, .22, -3, .2, .4),
    "trombones": ("Brass/Tenor Trombone/sus", "sus", .07, .28, 0, .35, .4),
    "tuba":      ("Brass/Tuba/sus", "sus", .08, .3, 1, .3, .36),
    "flute":     ("Woodwinds/Flute/susvib", "sus", .06, .22, 0, -.15, .4),
    "oboe":      ("Woodwinds/Oboe/Sus", "sus", .05, .2, -2, .05, .38),
    "clarinet":  ("Woodwinds/Clarinet/susLong", "sus", .06, .22, -1, .1, .38),
    "bassoon":   ("Woodwinds/Bassoon/sus", "sus", .06, .24, 0, .2, .36),
    "glock":     ("Percussion/Glock", "shot", 0, .6, -6, -.3, .4),
    "piano":     ("Keys/Upright Piano", "damp", 0, .35, 0, 0, .3),
}
# built voices (voices/bank/<name>_<midi*100>.wav, the root pitch is in the file name)
VOICES = {  # name -> (kind, attack, release, gain dB, pan, send)
    "choir":     ("sus", .16, .55, 0, 0, .5),
    "choir_men": ("sus", .18, .6, 0, 0, .5),
    "men":       ("sus", .18, .6, 0, .1, .5),
    "solo":      ("sus", .08, .4, 0, -.05, .46),
}
# GM program -> instrument (the cue files were written against General MIDI program numbers)
GM = {0: "piano", 8: "glock", 9: "glock", 10: "glock", 14: "bells", 24: "harp", 32: "basses_pizz", 40: "solo_violin",
      42: "celli", 43: "basses", 44: "strings_trem", 45: "strings_pizz", 47: "timpani", 48: "strings", 49: "strings",
      52: "choir", 53: "choir", 73: "flute", 74: "flute", 89: "strings_soft", 116: "bassdrum", 122: "wind"}
# GM drum note -> (file glob under vsco2, gain dB)
DRUMS = {
    35: ("VSCO 1 Percussion/drums/bass/bdrum_muted_*_[0-9].wav", 2), 36: ("VSCO 1 Percussion/drums/bass/bdrum_muted_*_[0-9].wav", 2),
    37: ("VSCO 1 Percussion/drums/snare/drum1/snare1_click*.wav", -4),
    38: ("VSCO 1 Percussion/drums/snare/drum1/snare1_[fmp]*_[0-9].wav", -3), 40: ("VSCO 1 Percussion/drums/snare/drum1/snare1_[fmp]*_[0-9].wav", -3),
    41: ("VSCO 1 Percussion/drums/tenor/tenor_lower/tenor_*.wav", 0), 43: ("VSCO 1 Percussion/drums/tenor/tenor_lower/tenor_*.wav", 0),
    45: ("VSCO 1 Percussion/drums/tenor/tenor_lower/tenor_*.wav", 0), 47: ("VSCO 1 Percussion/drums/tenor/tenor_higher/*.wav", 0),
    48: ("VSCO 1 Percussion/drums/tenor/tenor_higher/*.wav", 0), 50: ("VSCO 1 Percussion/drums/tenor/tenor_higher/*.wav", 0),
    42: ("VSCO 1 Percussion/varWood/maraca[1-5].wav", -10), 44: ("VSCO 1 Percussion/varWood/maraca[1-5].wav", -10),
    46: ("VSCO 1 Percussion/varWood/maraca[1-5].wav", -8),
    49: ("VSCO 1 Percussion/varMetal/Cymbals/susp/susp_hit_*.wav", -6), 57: ("VSCO 1 Percussion/varMetal/Cymbals/susp/susp_hit_*.wav", -6),
    51: ("Percussion/temp/Triangle3-Hit_*.wav", -10), 54: ("Miscellania Raw/Misc 2/tamb3_[1-6].wav", -8),
    "bassdrum": ("VSCO 1 Percussion/drums/bass/bdrum_[mpf]*_[0-9].wav", 3),
    "timpani": ("Percussion/Timpani/Timpani*_Hit_*.wav", 2),
}

_wav = {}
_bank = None


def load(path):
    """-> float32 stereo [n, 2] at SR, leading silence trimmed."""
    if path in _wav:
        return _wav[path]
    x, sr = sf.read(path, dtype="float32", always_2d=True)
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    x = x[:int(16 * sr), :2]
    if sr != SR:
        x = resample_poly(x, SR, sr, axis=0).astype(np.float32)
    pk = float(np.abs(x).max()) or 1.0
    idx = np.nonzero(np.abs(x).max(axis=1) > pk * 0.012)[0]
    if len(idx):
        x = x[max(0, idx[0] - 64):]
    _wav[path] = x
    return x


def f0(x, lo=24.0, hi=2200.0):
    x = x - x.mean()
    n = len(x)
    X = np.fft.rfft(x * np.hanning(n), 2 * n)
    ac = np.fft.irfft(np.abs(X) ** 2)[:n]
    ac /= ac[0] + 1e-12
    a, b = int(SR / hi), min(n - 2, int(SR / lo))
    k = a + int(np.argmax(ac[a:b]))
    thr = 0.88 * ac[k]
    for j in range(a + 1, b - 1):
        if ac[j] > thr and ac[j] >= ac[j - 1] and ac[j] >= ac[j + 1]:
            k = j
            break
    # parabolic refinement
    y0, y1, y2 = ac[k - 1], ac[k], ac[k + 1]
    d = (y0 - y2) / (2 * (y0 - 2 * y1 + y2) + 1e-12)
    return SR / (k + d), float(ac[k])


def detect_midi(path, at=0.35, win=0.25):
    x = load(path).mean(axis=1)
    a = int(min(at * SR, max(0, len(x) - win * SR - 1)))
    f, c = f0(x[a:a + int(win * SR)])
    return 69 + 12 * np.log2(f / 440.0), c


def _name_midi(fn):
    m = re.search(r"(?:^|_)([A-G])(#?)(-?\d)(?=_|\.)", fn)
    if not m:
        return None
    return 12 * (int(m.group(3)) + 1) + NOTE[m.group(1)] + (1 if m.group(2) else 0)


def _layer(fn):
    m = re.search(r"_v(\d)", fn)
    if m:
        return int(m.group(1))
    m = re.search(r"dyn(\d)", fn)
    if m:
        return int(m.group(1))
    m = re.search(r"_(ppp|pp|p|mp|mf|f|ff|fff)(?=_|\.)", fn)
    return DYN[m.group(1)] if m else 1


def _norm(bank, name):
    """Recording levels differ a lot between folders: scale each instrument so the median peak of its loudest
    layer is 0.5 (the layers below keep their natural, softer level)."""
    zs = bank[name]
    if not zs:
        return
    top = max(z["layer"] for z in zs)
    pk = []
    for z in zs:
        if z["layer"] == top:
            x, _sr = sf.read(z["file"], dtype="float32", always_2d=True, frames=SR * 3)
            pk.append(float(np.abs(x).max()))
    k = 0.5 / (float(np.median(pk)) or 1.0)
    for z in zs:
        z["norm"] = round(k, 4)


def build_bank():
    """Scan the library once: per instrument a list of zones {file, root (midi, float), layer}."""
    global _bank
    if _bank is not None:
        return _bank
    if os.path.exists(CACHE):
        _bank = json.load(open(CACHE))
        return _bank
    bank = {}
    for name, spec in INSTR.items():
        files = sorted(glob.glob(os.path.join(V, spec[0], "*.wav")))
        zones = []
        if name == "piano":
            for f in files:
                m = re.search(r"dyn(\d)_rr\d_(\d+)\.wav", f)
                if m:
                    zones.append({"file": f, "root": 21 + 2 * int(m.group(2)), "layer": int(m.group(1))})
        else:
            named = [(f, _name_midi(os.path.basename(f))) for f in files]
            named = [(f, k) for f, k in named if k is not None]
            # the library's folders do not agree on which octave "C3" is: measure it on a few mid-range files
            mid = sorted(named, key=lambda t: t[1])[len(named) // 3: len(named) // 3 + 7]
            offs = []
            for f, k in mid:
                d, c = detect_midi(f)
                if c > 0.5:
                    offs.append(d - k)
            off = 12 * int(round(float(np.median(offs)) / 12.0)) if offs else 0
            for f, k in named:
                zones.append({"file": f, "root": k + off, "layer": _layer(os.path.basename(f))})
        bank[name] = zones
        _norm(bank, name)
    for key, (pat, _g) in DRUMS.items():
        files = sorted(glob.glob(os.path.join(V, pat)))
        zs = []
        for f in files:
            x = load(f)
            z = {"file": f, "peak": float(np.abs(x).max())}
            if key == "timpani":
                r, c = detect_midi(f, at=0.12, win=0.3)
                if not np.isfinite(r) or c < 0.3 or not (36 <= r <= 62):
                    continue
                z["root"] = float(r)
            zs.append(z)
        top = max([z["peak"] for z in zs] or [1.0])
        for z in zs:
            z["norm"] = round(0.6 / top, 4)
        bank["drum_%s" % key] = sorted(zs, key=lambda z: z["peak"])
    for name in VOICES:
        zs = []
        for f in sorted(glob.glob(os.path.join(VOX, name + "_*.wav"))):
            if not re.fullmatch(re.escape(name) + r"_\d+\.wav", os.path.basename(f)):
                continue
            zs.append({"file": f, "root": int(re.search(r"_(\d+)\.wav$", f).group(1)) / 100.0, "layer": 1})
        bank[name] = zs
        _norm(bank, name)
    json.dump(bank, open(CACHE, "w"))
    _bank = bank
    return bank


def _pitched(x, ratio, need):
    """Resample x by `ratio` (>1 = higher) and return at most `need` output samples."""
    n_out = int(min(need, (len(x) - 1) / ratio))
    if n_out <= 0:
        return np.zeros((0, 2), np.float32)
    pos = np.arange(n_out, dtype=np.float64) * ratio
    i = pos.astype(np.int64)
    fr = (pos - i).astype(np.float32)[:, None]
    return x[i] * (1 - fr) + x[i + 1] * fr


def _looped(x, need, rng):
    """Extend a held recording to `need` samples: equal-power crossfade loops over its steady part."""
    n = len(x)
    if need <= n:
        return x
    a, b = int(n * 0.38), int(n * 0.9)
    xf = min(int(0.35 * SR), (b - a) // 3)
    out = [x[:b]]
    have = b
    t = np.linspace(0, np.pi / 2, xf, dtype=np.float32)[:, None]
    while have < need:
        seg = x[a + int(rng.uniform(0, 0.08) * (b - a)): b].copy()
        tail = out[-1]
        tail[-xf:] = tail[-xf:] * np.cos(t) + seg[:xf] * np.sin(t)
        out.append(seg[xf:])
        have += len(seg) - xf
    return np.concatenate(out)[:max(need, 1)]


def _pan(x, pan):
    if abs(pan) < 1e-3:
        return x
    a = (pan + 1) * np.pi / 4
    l, r = np.cos(a) * 1.4142, np.sin(a) * 1.4142
    y = x.copy()
    y[:, 0] *= l
    y[:, 1] *= r
    return y


def _zone(zones, pitch, vel, rr, span=6.5):
    roots = sorted({round(z["root"], 2) for z in zones})
    root = min(roots, key=lambda r: (abs(r - pitch), r))
    cand = [z for z in zones if abs(z["root"] - root) < 0.02]
    layers = sorted({z["layer"] for z in cand})
    lay = layers[min(len(layers) - 1, int(vel / 128.0 * len(layers)))]
    cand = [z for z in cand if z["layer"] == lay]
    return cand[rr % len(cand)], root


def resolve(inst, pitch):
    """Virtual instruments -> list of (real instrument, pitch offset, gain, extra options)."""
    if inst in ("strings", "strings_soft"):
        g = 0.8 if inst == "strings_soft" else 1.0
        if pitch >= 59:
            return [("violins", 0, g)]
        if pitch >= 48:
            return [("violas", 0, g)]
        if pitch >= 34:
            return [("celli", 0, g)]
        return [("basses", 0, g)]
    if inst == "strings_trem":
        return [("violins_trem", 0, 1.0)]
    if inst == "strings_pizz":
        return [("violins_pizz", 0, 1.0)] if pitch >= 57 else [("celli_pizz", 0, 1.0)]
    if inst == "strings_spic":
        return [("violins_spic", 0, 1.0)] if pitch >= 59 else ([("violas_spic", 0, 1.0)] if pitch >= 48 else [("celli_spic", 0, 1.0)])
    if inst == "bells":  # tubular-bell colour: the glockenspiel two octaves down + a soft octave above
        return [("glock", 24, 1.3), ("glock", 12, 0.5)]
    if inst == "choir":  # mixed choir: women's/mixed recording at pitch, men below middle C
        if pitch >= 60:
            return [("choir", 0, 1.0)]
        if pitch >= 55:
            return [("choir", 0, 0.75), ("choir_men", 0, 0.7), ("men", 0, 0.55)]
        return [("choir_men", 0, 0.9), ("men", 0, 0.8)]
    if inst == "choir_low":
        return [("choir_men", 0, 0.9), ("men", 0, 0.9)]
    return [(inst, 0, 1.0)]


def render_track(notes, inst, total, seed=1, gain_db=0.0, pan=None, send=None, humanise=0.012):
    """notes: (start_s, dur_s, midi pitch, velocity 1..127). -> (dry [total, 2], reverb send [total, 2])."""
    bank = build_bank()
    rng = random.Random(seed)
    dry = np.zeros((total, 2), np.float32)
    wet = np.zeros((total, 2), np.float32)
    rr = {}
    for (st, dur, pitch, vel) in notes:
        vel = max(1, min(127, vel))
        if inst == "wind":
            continue
        if inst == "drums" or inst in ("bassdrum", "timpani"):
            key = pitch if inst == "drums" else inst
            zs = bank.get("drum_%s" % key)
            if not zs:
                continue
            g_db = DRUMS[key][1]
            if inst == "timpani":
                near = sorted(zs, key=lambda z: abs(z["root"] - pitch))
                best = near[0]["root"]
                cand = sorted([z for z in zs if abs(z["root"] - best) < 0.6], key=lambda z: z["peak"])
                z = cand[min(len(cand) - 1, int(vel / 128.0 * len(cand)))]
                ratio = 2 ** ((pitch - z["root"]) / 12.0)
            else:
                i = min(len(zs) - 1, int((vel / 127.0) ** 0.8 * len(zs)))
                i = max(0, min(len(zs) - 1, i + rng.choice((-1, 0, 0, 1))))
                z = zs[i]
                ratio = 1.0
            x = load(z["file"])
            a = int(max(0.0, st + rng.uniform(-0.004, 0.004)) * SR)
            y = _pitched(x, ratio, total - a) if ratio != 1.0 else x[:max(0, total - a)]
            amp = (0.35 + 0.65 * (vel / 127.0)) * z.get("norm", 1.0) * 10 ** ((g_db + gain_db) / 20.0)
            y = _pan(y * amp, pan if pan is not None else (0.0 if inst == "drums" else -0.1))
            dry[a:a + len(y)] += y
            wet[a:a + len(y)] += y * (send if send is not None else 0.3)
            continue
        for real, p_off, g in resolve(inst, pitch):
            spec = INSTR.get(real) or (None,) + VOICES[real]
            kind, att, rel, g_db, ipan, isend = spec[1:]
            zones = bank[real]
            if not zones:
                continue
            k = (real, pitch)
            rr[k] = rr.get(k, -1) + 1
            z, root = _zone(zones, pitch + p_off, vel, rr[k])
            ratio = 2 ** ((pitch + p_off - root) / 12.0)
            ratio *= 2 ** (rng.uniform(-4, 4) / 1200.0)  # a few cents of drift per note
            x = load(z["file"])
            if real in VOICES and dur < 0.7:  # choir stabs: skip the soft start of the recording, quick attack
                x = x[int(0.3 * SR):]
                att, rel = 0.03, 0.22
            a = int(max(0.0, st + rng.uniform(-humanise, humanise)) * SR)
            n_hold = int(dur * SR)
            n_rel = int(rel * SR)
            if kind == "sus":
                src_need = int((n_hold + n_rel) * ratio) + 4
                y = _pitched(_looped(x, src_need, rng), ratio, min(n_hold + n_rel, total - a))
            elif kind == "damp":
                y = _pitched(x, ratio, min(n_hold + int(0.12 * SR) + n_rel, total - a))
            else:
                y = _pitched(x, ratio, total - a)
            if not len(y):
                continue
            y = y.copy()
            env = np.ones(len(y), np.float32)
            na = int(att * SR)
            if na > 1:
                na = min(na, len(y))
                env[:na] = np.linspace(0, 1, na) ** 1.5
            if kind in ("sus", "damp"):
                r0 = min(len(y), n_hold)
                if kind == "damp":  # let the string ring a little past the key
                    r0 = min(len(y), n_hold + int(0.12 * SR))
                nr = len(y) - r0
                if kind == "damp":
                    nr = min(nr, int(rel * SR))
                    y = y[:r0 + nr]
                    env = env[:r0 + nr]
                if nr > 0:
                    env[r0:r0 + nr] *= np.linspace(1, 0, nr, dtype=np.float32) ** 2
            amp = (0.2 + 0.8 * (vel / 127.0) ** 1.25) * g * z.get("norm", 1.0) * 10 ** ((g_db + gain_db) / 20.0)
            y = _pan(y * (env * amp)[:, None], ipan if pan is None else pan)
            dry[a:a + len(y)] += y
            wet[a:a + len(y)] += y * (isend if send is None else send)
    return dry, wet


def wind(total, seed=3, level=0.02):
    """Our own wind bed: band-passed noise with slow gusts (replaces the GM 'seashore' patch)."""
    rng = np.random.default_rng(seed)
    out = np.zeros((total, 2), np.float32)
    t = np.arange(total) / SR
    for ch in range(2):
        nz = rng.standard_normal(total).astype(np.float32)
        b, a = butter(2, [260 / (SR / 2), 1400 / (SR / 2)], btype="band")
        y = lfilter(b, a, nz)
        gust = 0.55 + 0.45 * np.sin(2 * np.pi * (0.07 + 0.01 * ch) * t + rng.uniform(0, 6)) * np.sin(2 * np.pi * 0.023 * t + ch)
        out[:, ch] = (y * gust * level).astype(np.float32)
    return out


_ir = None


def hall_ir(rt60=2.6, predelay=0.022, seed=11):
    """Synthesised concert-hall impulse response (ours): early taps + exponentially decaying noise whose high end
    dies faster than its low end, different in each ear for width."""
    global _ir
    if _ir is not None:
        return _ir
    rng = np.random.default_rng(seed)
    n = int((rt60 + 0.4) * SR)
    t = np.arange(n) / SR
    ir = np.zeros((n, 2), np.float32)
    for ch in range(2):
        nz = rng.standard_normal(n)
        lo = lfilter(*butter(2, 900 / (SR / 2)), nz) * np.exp(-6.91 * t / (rt60 * 1.15))
        mid = lfilter(*butter(2, [900 / (SR / 2), 4500 / (SR / 2)], btype="band"), nz) * np.exp(-6.91 * t / rt60)
        hi = lfilter(*butter(2, 4500 / (SR / 2), btype="high"), nz) * np.exp(-6.91 * t / (rt60 * 0.45))
        tail = (lo * 1.0 + mid * 0.9 + hi * 0.6) * np.minimum(1.0, t / 0.06)
        for k in range(7):  # early reflections
            d = int((0.011 + 0.013 * k + rng.uniform(0, 0.006)) * SR)
            tail[d] += rng.choice((-1, 1)) * 14.0 * (0.8 ** k)
        ir[:, ch] = tail
    pd = int(predelay * SR)
    ir = np.concatenate([np.zeros((pd, 2), np.float32), ir.astype(np.float32)])
    ir /= np.sqrt((ir ** 2).sum(axis=0)).max()
    _ir = ir
    return ir


def reverb(send, level=1.0):
    ir = hall_ir()
    out = np.stack([fftconvolve(send[:, c], ir[:, c])[:len(send)] for c in range(2)], axis=1)
    return (out * level).astype(np.float32)
