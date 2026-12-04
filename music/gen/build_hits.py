#!/usr/bin/env python3
"""Layered impact sounds from real recordings (art loop 15, side b, spec 15 PARALLEL B step 1).

MUSIC EVALUATOR 14 (iter_14/music_eval.md 2b-2c): round 14's hit_pale / hurt_teo were sub-bass blips (90-98 % of the
energy below 250 Hz) that sat 11-24 LU under the combat music and vanished on laptop/phone speakers. Fix: keep the low
thump as the BODY layer and put a short mid/high TRANSIENT from a real recording on top (Gravity Sound, CC BY 4.0,
Wikimedia Commons; titles + URLs in CREDITS.md), then a peak limiter so the short sound can be loud without clipping.

  build_hits.py build <src_dir> <out_dir> [ids...]   build every variant in VARIANTS (or the named ids) -> out_dir/*.ogg
  build_hits.py list                                  print the recipe table

Sources (outside git, /work/pale-atlas-assets-src/sfx_gravity): r14_hit_pale.ogg + r14_hurt_teo.ogg (round 14's own
SAO thumps), ref_Hit_1.wav, ref_Hit_2.wav, cand_Hit_3.wav, ref_Punch_Flesh.mp3 (Gravity Sound, CC BY 4.0).
Each layer: (file, start_s, length_s, offset_ms, gain_db, highpass_hz, lowpass_hz). Layers are summed, faded
(2 ms in, FADE_OUT out), high-passed at 35 Hz, levelled so the momentary max (400 ms, file + silence) hits the target,
then a 4x-oversampled look-ahead peak limiter holds the true peak <= CEIL dBTP (after Vorbis it measures <= -2 dBTP).
Encoding: Ogg Vorbis q5, mono, 44.1 kHz. No voice or grunt material (no singer/actor recordings).
"""
import json
import os
import subprocess
import sys
import tempfile

import numpy as np
import soundfile as sf
from scipy import signal

SR = 44100
CEIL = -2.6          # dBTP before encoding (Vorbis adds up to ~0.5 dB)
FADE_OUT = 0.030

# id -> dict(target M max LUFS (file level), layers)
# layer = (file, start_s, length_s, offset_ms, gain_db, hp_hz, lp_hz)
VARIANTS = {
    # hit_pale: chalk/paper Pale-born struck by the blade. Body = round 14 thump, transient = Hit 1 / Hit 3 (bright,
    # 3.9-4.6 kHz), the other Hit as a quieter flam <= 45 ms later, and a dry "chalk dust" puff (own synthesis:
    # band-passed noise, 70-90 ms decay) so the hit fills the ear for ~0.25 s. No Stab Damage tail (it reads
    # wet/fleshy; the Pale-born are chalk and paper, spec 15 B1). Dust layer = ('dust:<seed>', tau_s, length_s, ...).
    'hit_pale_1': dict(target=-12.0, drive=1.6, layers=[
        ('r14_hit_pale.ogg', 0.0, 0.15, 0, 0.0, 0, 0),
        ('ref_Hit_1.wav', 0.0, 0.125, 0, 0.0, 300, 0),
        ('cand_Hit_3.wav', 0.0, 0.125, 40, -6.0, 600, 9000),
        ('dust:11', 0.08, 0.30, 20, -15.0, 1500, 6500),
    ]),
    'hit_pale_2': dict(target=-12.0, drive=1.8, layers=[
        ('r14_hit_pale.ogg', 0.0, 0.15, 8, -1.5, 0, 0),
        ('cand_Hit_3.wav', 0.0, 0.125, 0, 0.0, 400, 0),
        ('ref_Hit_1.wav', 0.0, 0.125, 45, -7.0, 800, 8000),
        ('dust:12', 0.07, 0.28, 30, -16.0, 1800, 7000),
    ]),
    'hit_pale_3': dict(target=-11.5, drive=1.8, layers=[
        ('r14_hit_pale.ogg', 0.0, 0.15, 15, 1.0, 0, 0),
        ('ref_Hit_1.wav', 0.0, 0.125, 0, -1.0, 300, 0),
        ('cand_Hit_3.wav', 0.0, 0.125, 25, -4.0, 500, 0),
        ('dust:13', 0.09, 0.32, 15, -14.0, 1300, 6000),
    ]),
    # hurt_teo: Teo is struck. Punch Flesh (body, trimmed to <= 0.35 s) + Hit 2 (1.8 kHz knock, high-passed so its
    # mids carry on small speakers) + a soft cloth puff (own synthesis, 0.8-3.5 kHz).
    'hurt_teo_1': dict(target=-12.0, drive=2.0, layers=[
        ('ref_Punch_Flesh.mp3', 0.055, 0.30, 0, -4.0, 60, 0),
        ('ref_Hit_2.wav', 0.0, 0.125, 0, 2.0, 450, 0),
        ('ref_Hit_2.wav', 0.0, 0.125, 35, -4.0, 900, 6000),
        ('dust:21', 0.07, 0.28, 10, -11.0, 800, 3500),
    ]),
    'hurt_teo_2': dict(target=-12.0, drive=2.0, layers=[
        ('ref_Punch_Flesh.mp3', 0.055, 0.26, 10, -5.0, 60, 0),
        ('ref_Hit_2.wav', 0.0, 0.125, 0, 2.5, 500, 0),
        ('cand_Hit_3.wav', 0.0, 0.10, 4, -6.0, 1200, 7000),
        ('dust:22', 0.07, 0.26, 12, -12.0, 900, 3800),
    ]),
    'hurt_teo_3': dict(target=-11.5, drive=2.0, layers=[
        ('ref_Punch_Flesh.mp3', 0.055, 0.34, 0, -3.0, 60, 0),
        ('ref_Hit_2.wav', 0.0, 0.125, 15, 1.5, 400, 0),
        ('ref_Hit_2.wav', 0.0, 0.125, 45, -5.0, 1000, 6000),
        ('dust:23', 0.08, 0.32, 20, -11.0, 700, 3200),
    ]),
}


def decode(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def filt(x, hp, lp):
    if hp:
        b, a = signal.butter(2, hp / (SR / 2), 'highpass')
        x = signal.lfilter(b, a, x)
    if lp:
        b, a = signal.butter(2, lp / (SR / 2), 'lowpass')
        x = signal.lfilter(b, a, x)
    return x


def dust(ln, seed, hp=1500, lp=6500, tau=0.07):
    """Own synthesis: a dry puff of chalk dust = band-passed noise with a fast exponential decay (no grains/clicks)."""
    rng = np.random.default_rng(seed)
    n = int(ln * SR)
    x = filt(rng.standard_normal(n), hp, lp)
    t = np.arange(n) / SR
    env = np.exp(-t / tau) * np.minimum(1.0, t / 0.004)
    return x * env / (np.max(np.abs(x)) + 1e-12)


def layer(src, f, t0, ln, off_ms, g_db, hp, lp):
    if f.startswith('dust:'):
        y = dust(ln, int(f.split(':')[1]), hp or 1500, lp or 6500, t0 or 0.07) * 10 ** (g_db / 20)
        return np.concatenate([np.zeros(int(off_ms / 1000 * SR)), y])
    x = decode(os.path.join(src, f))
    s0 = int(t0 * SR)
    y = x[s0:s0 + int(ln * SR)].copy()
    fo = min(len(y) // 3, int(0.02 * SR))
    y[-fo:] *= np.linspace(1, 0, fo)
    y = filt(y, hp, lp) * 10 ** (g_db / 20)
    return np.concatenate([np.zeros(int(off_ms / 1000 * SR)), y])


def mix(src, layers):
    parts = [layer(src, *L) for L in layers]
    n = max(len(p) for p in parts)
    y = np.zeros(n)
    for p in parts:
        y[:len(p)] += p
    y = filt(y, 35, 0)
    fi = int(0.002 * SR)
    y[:fi] *= np.linspace(0, 1, fi)
    fo = int(FADE_OUT * SR)
    y[-fo:] *= np.linspace(1, 0, fo)
    return y


def true_peak_db(y):
    u = signal.resample_poly(y, 4, 1)
    return 20 * np.log10(np.max(np.abs(u)) + 1e-12)


def limit(y, ceil_db=CEIL, look_ms=1.5, rel_ms=25.0):
    """Look-ahead peak limiter on the 4x-oversampled envelope (gain only goes down instantly ahead of a peak and
    recovers exponentially); returns (y, max gain reduction dB)."""
    c = 10 ** (ceil_db / 20)
    u = np.abs(signal.resample_poly(y, 4, 1))
    env = u.reshape(-1, 4).max(1) if len(u) % 4 == 0 else np.pad(u, (0, 4 - len(u) % 4)).reshape(-1, 4).max(1)
    env = env[:len(y)]
    need = np.minimum(1.0, c / np.maximum(env, 1e-12))
    la = max(1, int(look_ms / 1000 * SR))
    # look-ahead: the gain at i must already be <= the need of the next la samples
    nd = np.concatenate([need, np.ones(la)])
    mn = np.minimum.reduce([nd[k:k + len(need)] for k in range(la + 1)])
    g = np.empty_like(mn)
    r = np.exp(-1.0 / (rel_ms / 1000 * SR))
    cur = 1.0
    for i, v in enumerate(mn):
        cur = v if v < cur else min(v, 1 - (1 - cur) * r)
        g[i] = cur
    out = y * g
    # safety: any overshoot left from the release smoothing
    tp = true_peak_db(out)
    if tp > ceil_db:
        out *= 10 ** ((ceil_db - tp) / 20)
    return out, float(-20 * np.log10(g.min()))


def mom_max(y):
    """EBU momentary max of a mono file + 3 s silence, via ffmpeg (same ruler as build_sfx.py measure)."""
    import re
    with tempfile.TemporaryDirectory() as td:
        p = f'{td}/m.wav'
        sf.write(p, np.concatenate([y, np.zeros(3 * SR)]), SR, subtype='FLOAT')
        e = subprocess.run(['ffmpeg', '-nostats', '-i', p, '-af', 'ebur128=peak=true', '-f', 'null', '-'],
                           capture_output=True, text=True).stderr
    body = e[:e.rfind('Summary:')]
    mv = [float(v) for v in re.findall(r' M:\s*(-?[\d.]+)', body) if float(v) > -120]
    return max(mv) if mv else -99.0


def soft(y, drive):
    """Gentle tanh saturation on the peak-normalised signal (lowers the crest factor before the limiter; adds a
    little grit, which suits chalk). drive 0 = off."""
    if drive <= 0:
        return y
    pk = np.max(np.abs(y)) + 1e-12
    return np.tanh(drive * y / pk) / np.tanh(drive) * pk


def level(y, target, drive=0.0):
    """Gain into the limiter until the momentary max reaches target (or the limiter takes > 10 dB)."""
    y = soft(y, drive)
    g = target - mom_max(y)
    for _ in range(6):
        z, gr = limit(y * 10 ** (g / 20))
        m = mom_max(z)
        if abs(m - target) < 0.3 or gr > 10.0:
            break
        g += target - m
    return z, round(m, 2), round(gr, 2)


def encode(y, out):
    with tempfile.TemporaryDirectory() as td:
        w = f'{td}/x.wav'
        sf.write(w, np.clip(y, -1, 1), SR, subtype='PCM_24')
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', w, '-ac', '1', '-ar', str(SR), '-c:a', 'libvorbis',
                        '-q:a', '5', out], check=True)


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'list'
    if cmd == 'list':
        print(json.dumps(VARIANTS, indent=1))
        return
    src, out_dir = sys.argv[2], sys.argv[3]
    ids = sys.argv[4:] or list(VARIANTS)
    os.makedirs(out_dir, exist_ok=True)
    for vid in ids:
        v = VARIANTS[vid]
        y = mix(src, v['layers'])
        z, m, gr = level(y, v['target'], v.get('drive', 0.0))
        o = os.path.join(out_dir, vid + '.ogg')
        encode(z, o)
        tp = true_peak_db(decode(o))
        for _ in range(3):  # Vorbis can push the true peak up: trim until the decoded file is <= -2.1 dBTP
            if tp <= -2.1:
                break
            z = z * 10 ** ((-2.25 - tp) / 20)
            encode(z, o)
            tp = true_peak_db(decode(o))
        m = round(mom_max(decode(o)), 2)
        print(json.dumps({'id': vid, 's': round(len(z) / SR, 3), 'M_max_pre': m, 'limiter_gr_db': gr,
                          'tp_after_vorbis_db': round(tp, 2), 'kb': round(os.path.getsize(o) / 1024, 1)}), flush=True)


if __name__ == '__main__':
    main()
