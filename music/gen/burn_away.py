"""burn_away: a Pale-born burning out like paper (art loop 15, side b). Our own synthesis, no samples, no model.

  python3 -I burn_away.py <out.ogg> [seed] [target_lufs_m]

Three layers of filtered noise over ~0.85 s:
  - a soft low-mid "fwump" as the paper catches (200-900 Hz, 12 ms attack, 0.22 s decay);
  - the burn: a 1.4-6 kHz hiss that swells to 0.16 s and dies away, with a slow random flutter (the flame);
  - crackles: ~28 short grains (3-7 ms, Hann-windowed so they are crackles, not digital clicks) of 2-7 kHz noise,
    dense at first and thinning out.
Then build_hits' saturation + look-ahead limiter to a momentary-max target at <= -2 dBTP after Vorbis.
"""
import sys
import numpy as np
from scipy.signal import butter, sosfilt

sys.path.insert(0, __file__.rsplit('/', 1)[0])
import build_hits as bh  # noqa: E402

SR = 44100
DUR = 0.85


def band(n, lo, hi, rng):
    sos = butter(2, [lo, hi], btype='band', fs=SR, output='sos')
    return sosfilt(sos, rng.standard_normal(n))


def make(seed=7):
    rng = np.random.default_rng(seed)
    n = int(DUR * SR)
    t = np.arange(n) / SR
    # fwump
    env = np.minimum(t / 0.012, 1.0) * np.exp(-np.maximum(t - 0.012, 0) / 0.22)
    fw = band(n, 200, 900, rng) * env
    fw /= np.max(np.abs(fw)) + 1e-12
    # burn hiss with flutter
    sw = np.where(t < 0.16, (t / 0.16) ** 1.5, np.exp(-(t - 0.16) / 0.20))
    fl = np.interp(t, np.linspace(0, DUR, 14), 0.6 + 0.4 * rng.random(14))
    hs = band(n, 1400, 6000, rng) * sw * fl
    hs /= np.max(np.abs(hs)) + 1e-12
    # crackles
    cr = np.zeros(n)
    times = np.sort(rng.exponential(0.18, 40))
    times = times[(times > 0.02) & (times < DUR - 0.05)][:28]
    for k, tc in enumerate(times):
        L = int(rng.uniform(0.003, 0.007) * SR)
        g = band(L + 256, 2000, 7000, rng)[256:] * np.hanning(L)
        g /= np.max(np.abs(g)) + 1e-12
        i = int(tc * SR)
        a = rng.uniform(0.35, 1.0) * np.exp(-tc / 0.45)
        cr[i:i + L] += a * g[: n - i]
    y = 0.9 * fw + 0.55 * hs + 0.5 * cr
    y = sosfilt(butter(2, 80, btype='high', fs=SR, output='sos'), y)
    fo = int(0.06 * SR)
    y[-fo:] *= np.cos(np.linspace(0, np.pi / 2, fo)) ** 2
    y[: int(0.002 * SR)] *= np.linspace(0, 1, int(0.002 * SR))
    return y / (np.max(np.abs(y)) + 1e-12) * 0.5


def main():
    out = sys.argv[1]
    seed = int(sys.argv[2]) if len(sys.argv) > 2 else 7
    target = float(sys.argv[3]) if len(sys.argv) > 3 else -15.0
    y, m, gr = bh.level(make(seed), target, 1.4)
    bh.encode(y, out)
    tp = bh.true_peak_db(bh.decode(out))
    for _ in range(3):  # Vorbis can push the true peak up: trim until the decoded file is <= -2.1 dBTP
        if tp <= -2.1:
            break
        y = y * 10 ** ((-2.25 - tp) / 20)
        bh.encode(y, out)
        tp = bh.true_peak_db(bh.decode(out))
    print({'file': out, 'seed': seed, 'm_max': round(bh.mom_max(bh.decode(out)), 2), 'limiter_gr_db': gr,
           'tp_after_vorbis_db': round(tp, 2)})

if __name__ == '__main__':
    main()
