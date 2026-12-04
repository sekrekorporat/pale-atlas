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
"""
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


if __name__ == '__main__':
    out, kind, seed = sys.argv[1], sys.argv[2], int(sys.argv[3])
    y = make(kind, seed)
    # 0.1 s of silence before, like a take, so build_sfx.py finds the event the same way
    sf.write(out, np.concatenate([np.zeros(int(0.1 * SR), np.float32), y]), SR, subtype='FLOAT')
    print(out, kind, seed, f'{len(y) / SR:.2f} s')
