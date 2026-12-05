"""build_tell: the enemy wind-up "tell" sounds (art loop 21, side a; spec 21 A1 = MEVAL 20 sound package).
Our own synthesis: no samples, no model, no licence beyond this project.

  python3 -I build_tell.py <out_dir> [target_m]   -> <out_dir>/tell_1.ogg, tell_2.ogg, tell_3.ogg + one JSON line each

A tell is a soft rising "inhale" of chalk and glass, played by Sfx on the rising edge of an enemy's telegraph (the
pink flash), so a player who is looking at another enemy hears the attack coming:
  - glass: four inharmonic partials (a small glass/bell set, ratios ~1 : 1.5 : 2.1 : 2.8) that glide UP over the take
    (+6..9 %) with a slight shimmer (amplitude flutter 17-23 Hz), so the sound leans forward like a breath drawn in;
  - chalk breath: band noise 1.5-6 kHz whose weight moves from the 1.5-3 kHz band to the 3-6 kHz band (brightens as
    it rises);
  - shape: sin^2 rise over RISE (85-110 ms, no hard attack: the measured 10-90 % attack lands >= 40 ms), a slow
    swell to the peak, then a cos^2 release over the last ~35 % (no click at the end);
  - everything high-passed at 1.3 kHz and low-passed at 6.5 kHz (the spec's 1.5-6 kHz band, with gentle slopes).
Three takes that differ in partial set, glide, breath share and length (0.30 / 0.34 / 0.37 s), so a group of tells
is not one sample repeated. Sfx plays them at pitch 1.12 (hare), 0.92 (smudge), 0.80 +2 dB (the Cantor).
Level: build_hits.level() to a momentary-max target (default -15.5 LUFS: between step_grass -21.6 and hit_pale
-14.5 at file level), then Vorbis q3 mono 44.1 kHz, trimmed until the decoded true peak is <= -3.2 dBTP.
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, __file__.rsplit('/', 1)[0])
import build_hits as bh  # noqa: E402
import stage_sfx as ss  # noqa: E402

SR = bh.SR

# take -> (length s, rise s, base Hz, partial ratios, partial gains, glide, breath dB vs glass, flutter Hz, seed)
TAKES = {
    1: (0.30, 0.085, 1900.0, (1.0, 1.52, 2.11, 2.76), (1.0, 0.55, 0.35, 0.2), 0.07, -5.0, 19.0, 101),
    2: (0.34, 0.100, 1700.0, (1.0, 1.47, 2.23, 2.91), (1.0, 0.6, 0.3, 0.22), 0.09, -1.5, 17.0, 202),
    3: (0.37, 0.110, 1780.0, (1.0, 1.56, 2.04, 2.68), (1.0, 0.5, 0.4, 0.18), 0.06, -3.0, 23.0, 303),
}
# art22a A2.2 (spec 22 A2 = MEVAL 21 §5.2): take 3's base 2050 -> 1780 Hz (glide +6 % ends ~1.89 kHz), so its glass
# fundamental sits in the free 1.5-2 kHz slot with takes 1-2 (bands.py 1.5-2 kHz share was 1.7 %); its own partial
# ratios, glide, breath and length stay, so the three takes still differ.


def envelope(n, rise, rel_frac=0.35):
    t = np.arange(n) / SR
    dur = n / SR
    r = np.clip(t / rise, 0, 1)
    env = np.sin(0.5 * np.pi * r) ** 2 * 0.93
    # slow swell from 0.93 to 1.0 between the end of the rise and the start of the release
    rel0 = dur * (1 - rel_frac)
    sw = np.clip((t - rise) / max(1e-3, rel0 - rise), 0, 1)
    env = np.where(t > rise, 0.93 + 0.07 * np.sin(0.5 * np.pi * sw), env)
    rel = np.clip((t - rel0) / (dur - rel0), 0, 1)
    return env * np.cos(0.5 * np.pi * rel) ** 2


def make_tell(take):
    dur, rise, f0, ratios, gains, glide, breath_db, flut, seed = TAKES[take]
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    g = 1.0 + glide * (t / dur) ** 1.4                 # pitch leans up over the take
    glass = np.zeros(n)
    for k, (rt, gn) in enumerate(zip(ratios, gains)):
        det = 1.0 + rng.uniform(-0.004, 0.004)
        ph = 2 * np.pi * np.cumsum(f0 * rt * det * g) / SR + rng.uniform(0, 2 * np.pi)
        glass += gn * np.sin(ph)
    glass *= 1.0 + 0.16 * np.sin(2 * np.pi * flut * t + rng.uniform(0, 6.28))
    glass /= np.max(np.abs(glass)) + 1e-12
    lo = ss.band(n, 1500, 3000, rng)
    hi = ss.band(n, 3000, 6000, rng)
    w = (t / dur) ** 0.8                                  # breath brightens as it rises
    br = (1 - w) * lo / (np.std(lo) + 1e-12) + w * hi / (np.std(hi) + 1e-12)
    br /= np.max(np.abs(br)) + 1e-12
    y = glass + br * 10 ** (breath_db / 20)
    y = ss.lowp(ss.highp(y, 1300, 2), 6500, 2)
    y = y * envelope(n, rise)
    return ss.fade(y, 0.002, 0.01)


def main():
    od = sys.argv[1]
    target = float(sys.argv[2]) if len(sys.argv) > 2 else -15.5
    os.makedirs(od, exist_ok=True)
    for k in (1, 2, 3):
        y, m, gr = bh.level(make_tell(k), target, 0.0)
        out = f'{od}/tell_{k}.ogg'
        d, tp, pk = ss.finish(y, out, 3)
        print(json.dumps({'file': out, 'dur_s': round(len(d) / SR, 3), 'bytes': os.path.getsize(out),
                          'm_max': round(bh.mom_max(d), 2), 'limiter_gr_db': gr, 'tp_db': round(tp, 2),
                          'peak_dbfs': round(pk, 2)}))


if __name__ == '__main__':
    main()
