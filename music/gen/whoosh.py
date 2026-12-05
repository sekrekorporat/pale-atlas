#!/usr/bin/env python3
"""Procedural sword swishes (art loop 14, side b): our own sound, made in code, no samples.

Why: every Stable Audio Open Small swing take of rounds 13-14 (seeds 301-307) came out as a sub-bass thump (more than
90 % of its energy below 320 Hz, nothing above 640 Hz), which is not a blade through air. A swish is broadband noise
whose band sweeps up and back down while the blade passes the ear; that is what this builds.

  whoosh.py <out.wav> <kind> <seed>      kind = light | heavy | roll   -> 44.1 kHz mono float WAV (then build_sfx.py build)

roll (Teo's dodge roll, a coat brushing the ground): a wide, flat, low sweep plus a grainy rustle (the amplitude is
modulated by low-passed noise, 6-40 Hz), so it reads as cloth, not as a blade.

Method: white noise -> STFT -> each frame multiplied by a log-frequency Gaussian band centred on fc(t) (a rise-peak-fall
sweep) -> ISTFT -> amplitude envelope (fast rise, longer tail) -> a little air above the band (a 2nd, wider, quieter
band one octave up). No oscillators, nothing tonal: build_sfx.py's gate checks it like any take.

Round 18 (art18b, MEVAL 17 sound package step 1): `layer` mode puts an airy edge on top of today's synthesised swing:
  whoosh.py layer <body.ogg> <swish> <out.wav> <cut_a> <cut_b> <varispeed> <hi4k_target>
The layer = "Sword 10 (Gravity Sound)", CC BY 4.0 (Wikimedia Commons; raw file kept in
/work/pale-atlas-assets-src/sfx_gravity/ref_Sword_10.mp3, not in git) cut cut_a..cut_b s, high-passed 2.5 kHz (4th
order), 5 ms in / 80 ms out, varispeed, peak-aligned to the body's envelope peak, mixed at the first gain (-24..+12 dB,
0.5 dB steps) that brings the >= 4 kHz energy share to hi4k_target, then the sum re-levelled to the body's momentary
max (K-weighted, 400 ms) and limited to <= -3 dBFS. Same method as music_ref/eval17/swing_try.py (MEVAL 17's prototype).
Takes of round 18: light_1 0.18-0.50 x1.00 0.50 · light_2 0.18-0.50 x1.07 0.50 · light_3 (body light_1) x0.93 0.50 ·
heavy 0.18-0.62 x0.85 0.45; encode: ffmpeg -ac 1 -ar 44100 -c:a libvorbis -q:a 5.
"""
import subprocess
import sys

import numpy as np
import soundfile as sf
from scipy import signal

SR = 44100
KINDS = {
    # length s, sweep start/peak/end Hz, band width (octaves, sigma), peak time (share of length), air level
    'light': dict(dur=0.34, f0=600.0, f1=2300.0, f2=900.0, width=0.62, tpk=0.42, air=0.35, body=0.0),
    'heavy': dict(dur=0.58, f0=280.0, f1=1500.0, f2=420.0, width=0.65, tpk=0.47, air=0.25, body=0.45),
    'roll': dict(dur=0.46, f0=450.0, f1=1000.0, f2=520.0, width=1.0, tpk=0.30, air=0.55, body=0.30, grain=0.75),
}


def sweep(n_frames, k):
    u = np.linspace(0.0, 1.0, n_frames)
    lo, hi, end = np.log2(k['f0']), np.log2(k['f1']), np.log2(k['f2'])
    up = u < k['tpk']
    s = np.empty(n_frames)
    a = u[up] / k['tpk']
    s[up] = lo + (hi - lo) * np.sin(a * np.pi / 2)
    b = (u[~up] - k['tpk']) / (1 - k['tpk'])
    s[~up] = hi + (end - hi) * (1 - np.cos(b * np.pi / 2))
    return 2.0 ** s


def make(kind, seed):
    k = KINDS[kind]
    rng = np.random.default_rng(seed)
    n = int((k['dur'] + 0.15) * SR)
    x = rng.standard_normal(n)
    nper = 512
    f, t, Z = signal.stft(x, SR, nperseg=nper, noverlap=nper - 128)
    fc = sweep(Z.shape[1], k)
    lf = np.log2(np.maximum(f, 20.0))[:, None]
    band = np.exp(-0.5 * ((lf - np.log2(fc)[None, :]) / k['width']) ** 2)
    air = k['air'] * np.exp(-0.5 * ((lf - np.log2(fc * 2.2)[None, :]) / (k['width'] * 1.4)) ** 2)
    body = k['body'] * np.exp(-0.5 * ((lf - np.log2(fc * 0.45)[None, :]) / 0.8) ** 2)
    _, y = signal.istft(Z * (band + air + body), SR, nperseg=nper, noverlap=nper - 128)
    y = y[:n]
    if k.get('grain'):  # cloth rustle: amplitude follows band-limited noise (6-40 Hz)
        g = signal.sosfiltfilt(signal.butter(2, [6.0, 40.0], 'bandpass', fs=SR, output='sos'), rng.standard_normal(n))
        y = y * np.clip(1.0 + k['grain'] * g / max(np.abs(g).max(), 1e-9), 0.1, None)
    # envelope: rise to the peak (blade nearest the ear), then a longer fall; 3 ms fade-in, clean tail
    m = int(k['dur'] * SR)
    u = np.linspace(0.0, 1.0, m)
    env = np.where(u < k['tpk'], np.sin(np.clip(u / k['tpk'], 0, 1) * np.pi / 2) ** 2.2,
                   np.cos(np.clip((u - k['tpk']) / (1 - k['tpk']), 0, 1) * np.pi / 2) ** 1.6)
    out = np.zeros(n)
    out[:m] = y[:m] * env
    out[: int(0.003 * SR)] *= np.linspace(0, 1, int(0.003 * SR))
    out /= max(np.abs(out).max(), 1e-9) * 1.25
    return out.astype(np.float32)


LSR = 48000  # the layer mix runs at 48 kHz (the K-weighting coefficients below are the 48 kHz ones)


def _load48(p):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', p, '-ac', '1', '-ar', str(LSR), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def _kw(x):  # ITU-R BS.1770 K-weighting pre-filter, 48 kHz
    b1 = [1.53512485958697, -2.69169618940638, 1.19839281085285]
    a1 = [1.0, -1.69065929318241, 0.73248077421585]
    b2 = [1.0, -2.0, 1.0]
    a2 = [1.0, -1.99004745483398, 0.99007225036621]
    return signal.lfilter(b2, a2, signal.lfilter(b1, a1, x))


def _mom_max(y):
    z = _kw(y)
    w, h = int(0.4 * LSR), int(0.1 * LSR)
    zp = np.concatenate([z, np.zeros(w)])
    return max(-0.691 + 10 * np.log10(np.mean(zp[i:i + w] ** 2) + 1e-12) for i in range(0, max(1, len(z)), h))


def _env_peak(x):
    hop = int(0.005 * LSR)
    e = [np.sqrt(np.mean(x[i:i + hop] ** 2)) for i in range(0, len(x) - hop, hop)]
    return int(np.argmax(e)) * hop


def _hi4k(x):
    X = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1 / LSR)
    return float(X[f > 4000].sum() / X.sum())


def layer(body_path, swish_path, a, b, ps, target):
    base = _load48(body_path)
    sw = _load48(swish_path)
    y = sw[int(a * LSR):int(b * LSR)].copy()
    y = signal.sosfilt(signal.butter(4, 2500, 'highpass', fs=LSR, output='sos'), y)
    fi, fo = int(0.005 * LSR), int(0.08 * LSR)
    y[:fi] *= np.linspace(0, 1, fi)
    y[-fo:] *= np.linspace(1, 0, fo)
    L = signal.resample_poly(y, int(round(1000 / ps)), 1000)
    m0 = _mom_max(base)
    off = max(0, _env_peak(base) - _env_peak(L))
    out, gdb = None, 12.0
    for g in np.arange(-24, 12.1, 0.5):
        mix = np.zeros(max(len(base), off + len(L)))
        mix[:len(base)] += base
        mix[off:off + len(L)] += L * 10 ** (g / 20)
        out, gdb = mix, float(g)
        if _hi4k(mix) >= target:
            break
    out = out * 10 ** ((m0 - _mom_max(out)) / 20)
    lim = 10 ** (-3 / 20)
    pk = np.max(np.abs(out))
    if pk > lim:
        out = out * lim / pk
    return out.astype(np.float32), gdb


if __name__ == '__main__':
    if sys.argv[1] == 'layer':
        body, swish, out = sys.argv[2], sys.argv[3], sys.argv[4]
        y, gdb = layer(body, swish, float(sys.argv[5]), float(sys.argv[6]), float(sys.argv[7]), float(sys.argv[8]))
        sf.write(out, y, LSR, subtype='FLOAT')
        print(out, 'layer gain', gdb, 'dB', f'{len(y) / LSR:.2f} s')
        sys.exit(0)
    out, kind, seed = sys.argv[1], sys.argv[2], int(sys.argv[3])
    y = make(kind, seed)
    # 0.1 s of silence before, like a take, so build_sfx.py finds the event the same way
    sf.write(out, np.concatenate([np.zeros(int(0.1 * SR), np.float32), y]), SR, subtype='FLOAT')
    print(out, kind, seed, f'{len(y) / SR:.2f} s')
