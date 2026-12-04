#!/usr/bin/env python3
"""Round-13 gates for the shimmer v2 and Belfry takes (MEVAL 12 package items 3 and 4), analysis only.

  gate_amb13.py shimmer <out.json> take.wav [...]
      one onset (a > 10 dB jump over the previous 200 ms) and it is in the first 0.3 s; decay from the peak to the
      level at 4.5-5.0 s >= 20 dB; strongest partial 150-1400 Hz and the shift (cents) to the nearest E (E4 = 329.63 Hz
      or an octave of it, so the bowl keeps its register)
  gate_amb13.py belfry <out.json> take.wav [...]
      bell = TONAL: >= 60 % of the 0.5 s windows of the first 10 s hold a tonal peak (>= 12 dB over the local median,
      100 Hz-4 kHz; 12 of 20 windows). Round 15 fix (MEVAL 14 2e, spec 15 B4a): the old test (an onset with a > 10 dB
      jump below 1 kHz vs the previous 200 ms) fired on ordinary gusts: real wind 14-16 "strikes", our accepted Downs
      bed 33, so 0 of 12 Belfry takes could pass. The onsets are still reported (bell_onsets_s) but no longer decide.
      Validated on music_ref/eval14/gatecal: passes real wind x2, our Downs + hub beds, brown noise; fails a real
      church bell (17/20) and bells + birds (20/20). distinct_pitches (> 4 % apart) is reported with it.
      Also clicks/min (build_amb detector) <= 5 and energy >= 6 kHz after the belfry EQ (BED_EQ['belfry']) <= 1.0 %.
  CLAP amb_p2 comes from /work/pale-atlas-ops/music_ref/clapjs/clap_amb.mjs (48 kHz mono f32) and is merged by hand.
"""
import json
import os
import sys

import numpy as np
import soundfile as sf
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_amb import BED_EQ, SR, apply_eq, clicks_per_min, trim_take  # noqa: E402


BELL_TONAL = 0.6  # share of tonal 0.5 s windows that makes a take a bell (12 of 20)


def load(p):
    x, sr = sf.read(p, always_2d=True, dtype='float64')
    assert sr == SR
    return x


def fdb(m, fr=0.02):
    n = int(fr * SR)
    k = len(m) // n
    return 20 * np.log10(np.sqrt((m[:k * n].reshape(k, n) ** 2).mean(1)) + 1e-12)


def onsets(m, fr=0.02, jump=10.0, look=0.2, skip=0.0):
    db = fdb(m, fr)
    w = int(look / fr)
    out = []
    for i in range(1, len(db)):
        lo = db[max(0, i - w):i].min()
        if db[i] - lo > jump and db[i] > db.max() - 40 and i * fr >= skip:
            if not out or i * fr - out[-1] > 0.25:
                out.append(round(i * fr, 2))
    return out


def shimmer(p):
    x = load(p)
    m = x.mean(1)
    db = fdb(m, 0.05)
    pk = int(np.argmax(db))
    on = onsets(m)
    end = db[int(4.5 / 0.05):int(5.0 / 0.05)]
    decay = float(db[pk] - (end.mean() if len(end) else -120))
    a = pk * 0.05
    seg = m[int(a * SR):int((a + 1.5) * SR)]
    f, P = signal.welch(seg, SR, nperseg=16384)
    b = (f > 150) & (f < 1400)
    f0 = float(f[b][np.argmax(P[b])])
    target = 329.63 * 2 ** round(np.log2(f0 / 329.63))
    cents = 1200 * np.log2(target / f0)
    r = {'file': os.path.basename(p), 'onsets_s': on, 'peak_s': round(a, 2), 'decay_to_5s_db': round(decay, 1),
         'partial_hz': round(f0, 1), 'to_E_hz': round(target, 2), 'shift_cents': round(float(cents))}
    r['pass_shape'] = bool(len(on) == 1 and on[0] <= 0.3 and decay >= 20 and abs(cents) <= 500)
    return r


def melody(m):
    m = m[:int(10.0 * SR)]
    w = int(0.5 * SR)
    pit = []
    for i in range(len(m) // w):
        f, P = signal.welch(m[i * w:(i + 1) * w], SR, nperseg=8192)
        b = (f > 100) & (f < 4000)
        d = 10 * np.log10(P[b] + 1e-18)
        pr = d - signal.medfilt(d, 41)
        j = int(np.argmax(pr))
        pit.append(float(f[b][j]) if pr[j] >= 12 else 0.0)
    distinct = []
    for q in [q for q in pit if q > 0]:
        if all(abs(q - d) / d > 0.04 for d in distinct):
            distinct.append(q)
    return sum(q > 0 for q in pit), len(pit), [round(d) for d in distinct]


def hi6k(x):
    m = x.mean(1)
    f, P = signal.welch(m, SR, nperseg=8192)
    return float(P[f >= 6000].sum() / (P.sum() + 1e-18))


def belfry(p):
    x = load(p)
    m = x.mean(1)
    lp = signal.sosfiltfilt(signal.butter(4, 1000, 'lp', fs=SR, output='sos'), m)
    strikes = onsets(lp, skip=0.3)
    tw, nw, distinct = melody(m)
    y = apply_eq(trim_take(x), BED_EQ['belfry'])
    r = {'file': os.path.basename(p), 'bell_onsets_s': strikes, 'tonal_windows': f'{tw}/{nw}', 'distinct_pitches':
         distinct, 'clicks_per_min': round(clicks_per_min(x), 1), 'hi6k_after_eq_pct': round(100 * hi6k(y), 2),
         'len_trim_s': round(len(trim_take(x)) / SR, 2)}
    r['bell'] = bool(tw >= BELL_TONAL * nw)
    r['pass_shape'] = bool(not r['bell'] and r['clicks_per_min'] <= 5 and r['hi6k_after_eq_pct'] <= 1.0)
    return r


def main():
    kind, out = sys.argv[1], sys.argv[2]
    res = [(shimmer if kind == 'shimmer' else belfry)(p) for p in sys.argv[3:]]
    for r in res:
        print(json.dumps(r))
    json.dump(res, open(out, 'w'), indent=1)


if __name__ == '__main__':
    main()
