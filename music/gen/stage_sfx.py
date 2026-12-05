"""stage_sfx: three stage sounds for round 16 (art loop 16, side b). Our own synthesis, no samples, no model.

  python3 -I stage_sfx.py <out_dir>      -> <out_dir>/area.ogg, rumble.ogg, unravel.ogg + one JSON line each

area    (1.1 s)  one soft two-note chime for the area card: two struck notes 0.2 s apart (A5 then E6), each a
                 small additive bell (partials 1, 2.0, 3.0, 4.07 with faster decay up the series, 12 ms sin^2 attack),
                 a touch of 2.2 kHz air; peak-normalised so the decoded file sits at <= -9.5 dBFS (no limiter).
rumble  (0.8 s)  low stone for the deck collapse: 25-180 Hz noise swelling in 60 ms and dying away, with a slow
                 grinding flutter, five stone knocks (90-260 Hz, 40-90 ms decays) and a little gravel (1-3 kHz
                 grains); build_hits' saturation + limiter to a momentary-max target.
unravel (2.5 s)  paper and thread pulling apart, rising, for the Cantor's end: a paper-fibre layer of short
                 band-noise grains whose density and centre frequency rise over the clip (0.9 -> 4.5 kHz), a
                 soft tearing hiss under it, and thread snaps (short Karplus-Strong plucks, pitch rising
                 300 -> 1400 Hz); low-passed at 9 kHz, limiter to a momentary-max target, 0.25 s fade, Vorbis q2
                 at 22.05 kHz (44.1 kHz q3 was 27 KB, q1 23 KB; the budget is 20 KB).
rumble v2 (art loop 17, side b; spec 17 B3 step 2 = MUSIC EVALUATOR 16 package, prototype eval16/rumble_try.py row
                 debris 0 / trim 0): the synthesised rumble above, levelled as before, plus a DEBRIS layer at +0.05 s,
                 0 dB: "Dropping rocks on ground (Gravity Sound).wav", CC BY 4.0, Wikimedia Commons
                 (https://commons.wikimedia.org/wiki/File:Dropping_rocks_on_ground_(Gravity_Sound).wav, copy outside git in
                 /work/pale-atlas-assets-src/sfx_gravity), cut 0.12-0.82 s, high-passed 300 Hz (4th order), 3 ms in /
                 150 ms out, peak -3.5 dBFS. The round-16 rumble was 83 % sub-250 Hz and lost -9.1 LU on laptop speakers
                 under boss_full; the debris layer carries it there. File ceiling for rumble: decoded peak <= -2 dBFS.
orb_fire_1..3 (0.18 s, art17b B3.4) a shot leaving the hand: a soft glassy pulse (sine pair 900 / 1350 Hz, +-5 % per
                 take, 4 ms attack, 120 ms exponential decay) with a 2-6 kHz noise breath 12 dB under it; momentary max
                 -23.5 LUFS (Sfx plays it once per volley). Spec 17 named -30 LUFS, but on its own ruler that sat
                 -10.7 LU under boss_full on laptop speakers; the acceptance (-6..-2 LU) wins: -4.1 LU at -23.5.
orb_pop_1..2  (0.12 s, art17b B3.4) a shot cut by the sword: a 3-9 kHz noise crack + a 1.8 kHz ping, 2 ms attack;
                 momentary max -17.8 target (-18.8 / -19.4 after the -3.2 dBTP trim): +0.6 / +0.1 LU over boss_full
                 on laptop speakers (spec 17: >= 0; -22 gave -2.6).
  python3 -I stage_sfx.py <out_dir> rumble   -> only that file (names: area, rumble, unravel, orb_fire_1..3, orb_pop_1..4)
Each file is Vorbis mono (44.1 kHz; unravel 22.05 kHz); the script trims until the decoded true peak is <= -3.2 dBTP.
"""
import json
import os
import subprocess
import sys
import tempfile

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

sys.path.insert(0, __file__.rsplit('/', 1)[0])
import build_hits as bh  # noqa: E402

SR = bh.SR
TP_MAX = -3.2


def band(n, lo, hi, rng, order=2):
    sos = butter(order, [lo, hi], btype='band', fs=SR, output='sos')
    return sosfilt(sos, rng.standard_normal(n))


def lowp(y, f, order=2):
    return sosfilt(butter(order, f, btype='low', fs=SR, output='sos'), y)


def highp(y, f, order=2):
    return sosfilt(butter(order, f, btype='high', fs=SR, output='sos'), y)


def fade(y, fi, fo):
    a, b = int(fi * SR), int(fo * SR)
    if a:
        y[:a] *= np.linspace(0, 1, a)
    if b:
        y[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return y


def chime_note(f0, n, rng):
    t = np.arange(n) / SR
    y = np.zeros(n)
    for k, (r, a, tau) in enumerate([(1.0, 1.0, 0.55), (2.0, 0.42, 0.30), (3.0, 0.20, 0.17), (4.07, 0.12, 0.09)]):
        y += a * np.exp(-t / tau) * np.sin(2 * np.pi * f0 * r * t)
    att = int(0.012 * SR)   # soft mallet: a 4 ms ramp left a broadband click in the spectrogram
    y[:att] *= np.sin(np.linspace(0, np.pi / 2, att)) ** 2
    return y


def make_area(seed=3):
    rng = np.random.default_rng(seed)
    n = int(1.1 * SR)
    y = np.zeros(n)
    y += 0.8 * chime_note(880.0, n, rng)
    s = int(0.2 * SR)
    y[s:] += 0.75 * chime_note(1318.5, n - s, rng)
    air = band(n, 1800, 2600, rng) * np.exp(-np.arange(n) / SR / 0.12)
    y += 0.02 * air / (np.max(np.abs(air)) + 1e-12)
    y = highp(y, 200)
    return fade(y, 0.0, 0.15)


def make_rumble(seed=5):
    rng = np.random.default_rng(seed)
    n = int(0.8 * SR)
    t = np.arange(n) / SR
    env = np.minimum(1, t / 0.06) * np.exp(-np.maximum(0, t - 0.06) / 0.28)
    flutter = 0.7 + 0.3 * lowp(rng.standard_normal(n), 14)
    flutter /= np.max(np.abs(flutter)) + 1e-12
    body = band(n, 25, 180, rng) * env * (0.6 + 0.4 * flutter)
    body /= np.max(np.abs(body)) + 1e-12
    knocks = np.zeros(n)
    for tc, f, tau, a in [(0.0, 120, 0.09, 1.0), (0.09, 90, 0.07, 0.8), (0.21, 200, 0.05, 0.6),
                          (0.34, 150, 0.06, 0.55), (0.48, 260, 0.04, 0.35)]:
        i = int(tc * SR)
        L = n - i
        tt = np.arange(L) / SR
        k = np.sin(2 * np.pi * f * tt * (1 - 0.15 * tt)) * np.exp(-tt / tau)
        k += 0.5 * band(L, f, 3 * f, rng) / 3.0 * np.exp(-tt / (tau * 0.5))
        knocks[i:] += a * k
    knocks /= np.max(np.abs(knocks)) + 1e-12
    gravel = np.zeros(n)
    for tc in np.sort(rng.uniform(0.03, 0.6, 18)):
        L = int(rng.uniform(0.004, 0.01) * SR)
        g = band(L + 256, 1000, 3000, rng)[256:] * np.hanning(L)
        g /= np.max(np.abs(g)) + 1e-12
        i = int(tc * SR)
        gravel[i:i + L] += rng.uniform(0.2, 0.6) * np.exp(-tc / 0.3) * g[: n - i]
    y = 1.0 * body + 0.8 * knocks + 0.12 * gravel
    y = highp(y, 22)
    return fade(y, 0.002, 0.12)


def ks_pluck(f, L, rng, decay=0.996):
    p = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, p)
    out = np.empty(L)
    for i in range(L):
        v = buf[i % p]
        out[i] = v
        buf[i % p] = decay * 0.5 * (v + buf[(i + 1) % p])
    return out


def make_unravel(seed=11):
    rng = np.random.default_rng(seed)
    dur = 2.5
    n = int(dur * SR)
    t = np.arange(n) / SR
    rise = (t / dur) ** 1.5
    # paper fibres: grains whose rate and centre rise
    fib = np.zeros(n)
    tc = 0.02
    while tc < dur - 0.06:
        u = tc / dur
        rate = 18 + 160 * u ** 1.6             # grains per second
        fc = 900 + 3600 * u
        L = int(rng.uniform(0.003, 0.009) * SR)
        g = band(L + 256, fc * 0.6, min(fc * 1.6, 16000), rng)[256:] * np.hanning(L)
        g /= np.max(np.abs(g)) + 1e-12
        i = int(tc * SR)
        fib[i:i + L] += rng.uniform(0.3, 1.0) * (0.35 + 0.65 * u) * g[: n - i]
        tc += rng.exponential(1.0 / rate)
    fib /= np.max(np.abs(fib)) + 1e-12
    # tearing hiss: band noise, centre rising, amplitude flutter
    hiss = np.zeros(n)
    seg = int(0.05 * SR)
    for i in range(0, n, seg):
        u = i / n
        lo, hi = 700 + 2500 * u, 2500 + 6000 * u
        hiss[i:i + seg] = band(seg + 512, lo, hi, rng)[512:][: n - i]
    fl = 0.5 + 0.5 * np.abs(lowp(rng.standard_normal(n), 30))
    fl /= np.max(fl) + 1e-12
    hiss = hiss * fl * (0.15 + 0.85 * rise)
    hiss /= np.max(np.abs(hiss)) + 1e-12
    # thread snaps
    snaps = np.zeros(n)
    times = [0.18, 0.47, 0.71, 0.92, 1.1, 1.26, 1.41, 1.55, 1.68, 1.8, 1.93, 2.05, 2.2]
    for k, tc in enumerate(times):
        u = tc / dur
        f = 300 * (1400 / 300) ** u * rng.uniform(0.94, 1.06)
        L = int(0.22 * SR)
        s = ks_pluck(f, L, rng, decay=0.993) * np.exp(-np.arange(L) / SR / 0.06)
        s = highp(s, 250)
        s /= np.max(np.abs(s)) + 1e-12
        i = int(tc * SR)
        snaps[i:i + L] += rng.uniform(0.5, 0.9) * s[: n - i]
    y = 0.7 * fib + 0.55 * hiss + 0.4 * snaps
    y = lowp(highp(y, 300), 9000, 4)   # nothing above 9 kHz: keeps the file under 20 KB
    return fade(y, 0.01, 0.25)


# art18b (MEVAL 17 sound package step 2): three DIFFERENT glassy pulses instead of one pulse +-5 % (attack
# similarity 0.93 between the takes in round 17): partial pair per take, take 2 glides down 3 % in 60 ms, take 3
# breathes twice (+40 ms, -16 dB); same ~3 ms attack, ~100 ms decay to -20 dB, 0.18 s.
ORB_FIRE_PAIRS = {1: (900.0, 1.5), 2: (780.0, 1.68), 3: (1040.0, 1.33)}


def make_orb_fire(take, seed=21):
    rng = np.random.default_rng(seed + take)
    n = int(0.18 * SR)
    t = np.arange(n) / SR
    f0, ratio = ORB_FIRE_PAIRS[take]
    tau = 0.1 / np.log(10.0)  # -20 dB at 100 ms
    env = np.minimum(1, t / 0.003) * np.exp(-np.maximum(0, t - 0.003) / tau)
    glide = 1.0 - 0.03 * np.minimum(t / 0.06, 1.0) * (1.0 if take == 2 else 0.0)
    ph = 2 * np.pi * np.cumsum(f0 * glide) / SR
    y = np.sin(ph) + 0.6 * np.sin(ph * ratio + 0.7)
    y = y / (np.max(np.abs(y)) + 1e-12) * env
    br = band(n, 2000, 6000, rng)
    benv = np.minimum(1, t / 0.003) * np.exp(-t / 0.05)
    if take == 3:  # a second breath 40 ms later, 16 dB under the first
        t2 = np.maximum(0, t - 0.04)
        benv = benv + (t >= 0.04) * np.minimum(1, t2 / 0.003) * np.exp(-t2 / 0.05) * 10 ** (-16 / 20)
    br = br / (np.max(np.abs(br)) + 1e-12) * benv
    y = y + br * 10 ** (-12 / 20)
    return fade(y, 0.001, 0.03)


# takes 1-2 (round 17): crack 3-9 kHz, ping 1.8 kHz; takes 3-4 (art18b): crack 2.5-7 kHz, ping 1.5 / 2.1 kHz
ORB_POP = {1: (3000, 9000, 1800.0), 2: (3000, 9000, 1800.0), 3: (2500, 7000, 1500.0), 4: (2500, 7000, 2100.0)}


def make_orb_pop(take, seed=41):
    rng = np.random.default_rng(seed + take)
    n = int(0.12 * SR)
    t = np.arange(n) / SR
    att = np.minimum(1, t / 0.002)
    lo, hi, fp = ORB_POP[take]
    cr = band(n, lo, hi, rng)
    cr = cr / (np.max(np.abs(cr)) + 1e-12) * att * np.exp(-t / (0.018 + 0.006 * take))
    f = fp * (1.0 + rng.uniform(-0.04, 0.04))
    ping = np.sin(2 * np.pi * f * t) * att * np.exp(-t / 0.035)
    y = cr + 0.7 * ping
    return fade(y, 0.0005, 0.03)


DEBRIS_SRC = '/work/pale-atlas-assets-src/sfx_gravity/Dropping_rocks_on_ground.wav'


def debris_layer():
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', DEBRIS_SRC, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(np.float64)
    d = highp(x[int(0.12 * SR):int(0.82 * SR)], 300, order=4)
    f = np.ones(len(d))
    n, m = int(0.003 * SR), int(0.15 * SR)
    f[:n] = np.linspace(0, 1, n)
    f[-m:] = np.linspace(1, 0, m)
    d = d * f
    return d / (np.max(np.abs(d)) + 1e-12) * 10 ** (-3.5 / 20)


def add_debris(y, gain_db=0.0, at_s=0.05):
    d = debris_layer() * 10 ** (gain_db / 20)
    o = int(at_s * SR)
    z = np.zeros(max(len(y), o + len(d)))
    z[:len(y)] += y
    z[o:o + len(d)] += d
    return z


def enc(y, out, q, sr=SR):
    with tempfile.TemporaryDirectory() as td:
        w = f'{td}/x.wav'
        sf.write(w, np.clip(y, -1, 1), SR, subtype='PCM_24')
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', w, '-ac', '1', '-ar', str(sr), '-c:a', 'libvorbis',
                        '-q:a', str(q), out], check=True)


def finish(y, out, q, peak_max=None, sr=SR, tp_max=None):
    """Encode, then trim until the decoded true peak (and sample peak, if asked) are under their ceilings."""
    tp_max = TP_MAX if tp_max is None else tp_max
    for _ in range(4):
        enc(y, out, q, sr)
        d = bh.decode(out)
        tp = bh.true_peak_db(d)
        pk = 20 * np.log10(np.max(np.abs(d)) + 1e-12)
        over = max(tp - tp_max, (pk - peak_max) if peak_max is not None else -99)
        if over <= 0:
            break
        y = y * 10 ** (-(over + 0.15) / 20)
    return d, tp, pk


def main():
    od = sys.argv[1]
    os.makedirs(od, exist_ok=True)
    # area: no limiter, plain gain to -10 dBFS sample peak before encoding
    a = make_area()
    a = a / (np.max(np.abs(a)) + 1e-12) * 10 ** (-10.0 / 20)
    jobs = [('area', a, None, 4, -9.5, SR),
            ('rumble', make_rumble(), -14.0, 4, -2.0, SR),
            ('unravel', make_unravel(), -18.0, 2, None, 22050)]
    jobs += [(f'orb_fire_{k}', make_orb_fire(k), -23.5, 3, None, SR) for k in (1, 2, 3)]
    jobs += [(f'orb_pop_{k}', make_orb_pop(k), -17.8, 3, None, SR) for k in (1, 2, 3, 4)]
    only = set(sys.argv[2:])
    for name, y, target, q, pmax, sr in jobs:
        if only and name not in only:
            continue
        gr = 0.0
        if target is not None:
            y, _, gr = bh.level(y, target, 1.2)
        tpm = None
        if name == 'rumble':
            # round 16 encoded the levelled synthesis at TP <= -3.2 (decoded peak -3.37): keep that, then add the debris
            y = y * 10 ** ((-3.37 - 20 * np.log10(np.max(np.abs(y)) + 1e-12)) / 20) if 20 * np.log10(np.max(np.abs(y)) + 1e-12) > -3.37 else y
            y = add_debris(y)
            tpm = -1.5  # the file ceiling here is the sample peak (-2 dBFS, spec 17 B3.2); TP may sit 0.5 dB above it
        out = f'{od}/{name}.ogg'
        d, tp, pk = finish(y, out, q, pmax, sr, tpm)
        print(json.dumps({'file': out, 'dur_s': round(len(d) / SR, 3), 'bytes': os.path.getsize(out),
                          'm_max': round(bh.mom_max(d), 2), 'limiter_gr_db': gr, 'tp_db': round(tp, 2),
                          'peak_dbfs': round(pk, 2)}))


if __name__ == '__main__':
    main()
