#!/usr/bin/env python3
"""Hub life layer for Thistlecombe (art loop 20, side a; spec 20 A1 step 3 = MUSIC EVALUATOR 19 package).

One quiet extra layer under the hub bed (amb_hub_a/b): distant voices you cannot make out + a hammer now and then.
Real field recordings only (outside git, /work/pale-atlas-assets-src/amb_hub_life, SOURCES.txt there):
  - "Restaurant ambience" by stephan (PDSounds record 274), Public domain,
    https://commons.wikimedia.org/wiki/File:Restaurant_ambience.ogg  -> the murmur
  - "Hammer and nails (Antti Luode)" by Antti Luode, CC BY 3.0,
    https://commons.wikimedia.org/wiki/File:Hammer_and_nails_(Antti_Luode).mp3  -> three short knock groups

  build_hub_life.py build <out.ogg>     -> the loop (mono, 22.05 kHz Vorbis), one JSON line of numbers
  build_hub_life.py measure <file.ogg>  -> LUFS-I, TP, seam step, share above 1 kHz, loop length

Steps: murmur = mono sum of 12.0-50.0 s, band 150-750 Hz (4th-order Butterworth, both ways: the words go, the hum of
people stays), a slow level rider (1.5 s RMS, half way to the median) so no single voice pops out, then the last
LOOP_XF s crossfaded (equal power) into the start = an exact LOOP_S-second loop. Knocks = three groups of the hammer
recording, band 200-1800 Hz with a short room tail (distance), placed at KNOCKS seconds, KNOCK_DB over the murmur's
momentary max. The sum is levelled to TARGET LUFS-I (the bed convention, -28) with TP <= -3 dBTP; the director plays
it LIFE_DB under (scripts/audio/ambience_director.gd LIFE / LIFE_DB). The ruler here reads the 22.05 kHz mono build ~2 dB
hotter than ffmpeg ebur128 (-30.1 LUFS-I mono, -27.1 as Godot plays a mono stream on both sides); the placement under
the bed was set with ffmpeg ebur128 (iter_20/side_a_work/hub_life_check.py).
"""
import json
import os
import re
import subprocess
import sys
import tempfile

import numpy as np
import soundfile as sf
from scipy import signal

SR = 22050
SRC = '/work/pale-atlas-assets-src/amb_hub_life'
MURMUR = (SRC + '/Restaurant_ambience.ogg', 12.0)
HAMMER = SRC + '/Hammer_and_nails_Antti_Luode.mp3'
LOOP_S = 36.0
LOOP_XF = 2.0
BAND = (150.0, 750.0)
KNOCK_GROUPS = [(2.70, 3.45), (8.30, 9.15), (16.65, 17.40)]   # s in the hammer recording (3, 4, 3 knocks)
KNOCKS = [6.5, 19.0, 29.5]                                     # s in the loop
KNOCK_DB = [2.0, 0.0, -2.0]                                    # momentary max over the murmur's
TARGET = -28.0
TP_MAX = -3.0
OGG = ['-ar', str(SR), '-ac', '1', '-c:a', 'libvorbis', '-q:a', '1', '-map_metadata', '-1', '-fflags', '+bitexact',
       '-flags:a', '+bitexact']


def dec(path, t0=None, dur=None):
    cmd = ['ffmpeg', '-v', 'error'] + (['-ss', str(t0)] if t0 is not None else []) + (['-t', str(dur)] if dur else [])
    cmd += ['-i', path, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-']
    return np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, np.float32).astype(np.float64)


def kw(x):
    """K-weighting (ITU-R BS.1770) designed at SR."""
    f0, g, q = 1681.974450955533, 3.999843853973347, 0.7071752369554196
    k = np.tan(np.pi * f0 / SR)
    vh, vb = 10 ** (g / 20), 10 ** (g / 20) ** 0.4996667741545416
    a0 = 1 + k / q + k * k
    b1 = [(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0]
    a1 = [1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
    f0, q = 38.13547087602444, 0.5003270373238773
    k = np.tan(np.pi * f0 / SR)
    a2 = [1, 2 * (k * k - 1) / (1 + k / q + k * k), (1 - k / q + k * k) / (1 + k / q + k * k)]
    return signal.lfilter([1, -2, 1], a2, signal.lfilter(b1, a1, x))


def mom(x):
    """momentary loudness track (400 ms, 100 ms hop), LUFS"""
    z = kw(x)
    w, h = int(0.4 * SR), int(0.1 * SR)
    c = np.concatenate([[0], np.cumsum(z ** 2)])
    return np.array([-0.691 + 10 * np.log10((c[i + w] - c[i]) / w + 1e-20) for i in range(0, len(z) - w + 1, h)])


def lufs_i(x):
    m = mom(x)
    m = m[m > -70]
    rel = -0.691 + 10 * np.log10(np.mean(10 ** ((m + 0.691) / 10))) - 10
    m = m[m > rel]
    return float(-0.691 + 10 * np.log10(np.mean(10 ** ((m + 0.691) / 10))))


def tp_db(x):
    return float(20 * np.log10(np.max(np.abs(signal.resample_poly(x, 4, 1))) + 1e-12))


def band(x, lo, hi, order=4):
    b, a = signal.butter(order, [lo / (SR / 2), hi / (SR / 2)], 'band')
    return signal.filtfilt(b, a, x)


def build(out):
    n, f = int(LOOP_S * SR), int(LOOP_XF * SR)
    m = dec(MURMUR[0], MURMUR[1] - 1.0, LOOP_S + LOOP_XF + 2.0)  # 1 s of filter run-in each side
    m = band(m, *BAND)[SR:SR + n + f]
    # slow level rider: half way (in dB) to the median of a 1.5 s RMS
    w = int(1.5 * SR)
    rms = np.sqrt(np.convolve(m ** 2, np.ones(w) / w, 'same')) + 1e-9
    med = np.median(rms)
    m = m * (med / rms) ** 0.5
    # exact loop: the last LOOP_XF s crossfaded (equal power) into the start
    t = np.linspace(0, np.pi / 2, f)
    y = m[:n].copy()
    y[:f] = m[:f] * np.sin(t) + m[n:n + f] * np.cos(t)
    m_max = float(np.max(mom(np.concatenate([y, y[:int(0.4 * SR)]]))))
    # knocks: band 200-1800 Hz + short room tail, placed with wrap-around
    h = dec(HAMMER)
    rng = np.random.default_rng(20)
    tail = rng.standard_normal(int(0.28 * SR)) * np.exp(-np.linspace(0, 7, int(0.28 * SR)))
    tail = band(tail, 300, 2500, 2)
    tail /= np.sqrt(np.sum(tail ** 2))
    knocks = []
    for (a, b), at, kdb in zip(KNOCK_GROUPS, KNOCKS, KNOCK_DB):
        k = band(h[int((a - 0.3) * SR):int((b + 0.3) * SR)], 200, 1800)[int(0.3 * SR):int(0.3 * SR) + int((b - a) * SR)]
        fo = int(0.06 * SR)
        k[-fo:] *= np.linspace(1, 0, fo) ** 2
        k = k + signal.fftconvolve(k, tail)[:len(k)] * 10 ** (-10 / 20)
        k *= 10 ** ((m_max + kdb - float(np.max(mom(np.concatenate([k, np.zeros(int(0.4 * SR))]))))) / 20)
        i0 = int(at * SR)
        idx = (np.arange(len(k)) + i0) % n
        y[idx] += k
        knocks.append({'src_s': [a, b], 'at_s': at, 'over_murmur_db': kdb})
    # level to TARGET LUFS-I with TP <= TP_MAX (gain only; the knocks are short, a plain gain is enough)
    g = TARGET - lufs_i(np.concatenate([y, y]))
    y *= 10 ** (g / 20)
    tp = tp_db(y)
    if tp > TP_MAX:
        y *= 10 ** ((TP_MAX - 0.2 - tp) / 20)
    with tempfile.TemporaryDirectory() as td:
        wv = f'{td}/y.wav'
        sf.write(wv, y.astype(np.float32), SR, subtype='FLOAT')
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', wv] + OGG + [out], check=True)
    r = measure(out)
    r.update({'knocks': knocks, 'murmur_src_s': [MURMUR[1], MURMUR[1] + LOOP_S + LOOP_XF], 'band_hz': BAND})
    print(json.dumps(r), flush=True)


def measure(path):
    y = dec(path)
    loop2 = np.concatenate([y, y])
    seam = abs(float(y[0] - y[-1]))
    X = np.abs(np.fft.rfft(y)) ** 2
    fr = np.fft.rfftfreq(len(y), 1 / SR)
    st = np.max(np.abs(np.diff(y)))  # largest sample step anywhere, for comparison with the seam
    return {'file': os.path.basename(path), 's': round(len(y) / SR, 3), 'lufs_i': round(lufs_i(loop2), 2),
            'tp_dbtp': round(tp_db(y), 2), 'seam_step_dbfs': round(20 * np.log10(seam + 1e-12), 1),
            'max_step_dbfs': round(float(20 * np.log10(st + 1e-12)), 1),
            'share_above_1k': round(float(X[fr > 1000].sum() / X.sum()), 4),
            'share_above_2k': round(float(X[fr > 2000].sum() / X.sum()), 5), 'bytes': os.path.getsize(path)}


if __name__ == '__main__':
    if sys.argv[1] == 'build':
        build(sys.argv[2])
    elif sys.argv[1] == 'measure':
        for p in sys.argv[2:]:
            print(json.dumps(measure(p)))
