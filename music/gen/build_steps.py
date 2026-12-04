#!/usr/bin/env python3
"""Footstep variants as single cut steps (art loop 15, side b, spec 15 PARALLEL B step 3).

MUSIC EVALUATOR 14 (iter_14/music_eval.md 2b): step_grass_1 / _2 were 6.3 dB apart and Sfx alternated them, so Teo
limped loud-soft; step_stone never shipped (whole 2 s takes with three steps read as a "melody" to the gate). Here
every variant is ONE step (one onset), cut by hand-picked times, declicked, faded, high-passed and levelled to the
same short-term max (-30 LUFS, file + 3 s of silence, as build_sfx.py measure), TP <= -2 dBTP, Ogg q5 mono 44.1 kHz.

  build_steps.py build <out_dir> [ids...]     -> out_dir/<id>.ogg + one JSON line per file
  build_steps.py sim <dir> <id_prefix> [n]    Sfx.play() simulation (other variant than last time, +-LEVEL_VAR dB):
                                              median |level difference| of consecutive steps + alternating share

Sources (outside git): one SAO Small take from round 14 (loop/iter_14/side_b_work/takes, Stability AI Community
License), "Walking on grass (Gravity Sound).wav" and "Step Indoors (Gravity Sound).mp3" (CC BY 4.0, Wikimedia Commons;
CREDITS.md). Copies of the Gravity Sound files: /work/pale-atlas-assets-src/sfx_gravity.
"""
import json
import os
import subprocess
import sys
import tempfile

import numpy as np
import soundfile as sf
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_amb import declick, ebur  # noqa: E402
from build_hits import limit  # noqa: E402

SR = 44100
TARGET = -30.0
TAKES = '/work/pale-atlas-ops/loop/iter_14/side_b_work/takes'
SRC = '/work/pale-atlas-assets-src/sfx_gravity'
LEVEL_VAR = 1.5  # dB, = Sfx.LEVEL_VAR (steps only)

# id -> (file, start_s, end_s, highpass_hz, shelf_db_at_2k)
STEPS = {
    # grass: round 14's louder SAO step (take s327, already at -30 with no limiting) + three single steps cut from the
    # real "Walking on grass" recording. Round 14's quiet step (take s326, 6.3 dB under) is dropped: its 2 ms click
    # (peak 21 dB over its 50 ms RMS) needed ~9.5 dB of limiting to reach -30.
    'step_grass_1': (TAKES + '/step_grass_s327.wav', 0.0, 0.40, 60, 0.0),
    'step_grass_2': (SRC + '/ref_Walking_on_grass.wav', 13.74, 14.06, 80, 0.0),
    'step_grass_3': (SRC + '/ref_Walking_on_grass.wav', 12.15, 12.47, 80, 0.0),
    'step_grass_4': (SRC + '/ref_Walking_on_grass.wav', 30.38, 30.70, 80, 0.0),
    # stone (village cobbles, the Belfry, the boss deck): "Step Indoors" (one real heel-toe step at 0.14 s, 90 % of it
    # below 250 Hz as recorded: +6 dB shelf at 2 kHz, MEVAL 14 6.3), cut three ways. The SAO stone takes are 5-10 ms
    # clicks with no body (peak 13-18 dB over the 50 ms RMS; -30 would need 17-24 dB of limiting): not used.
    'step_stone_1': (SRC + '/cand_Step_Indoors.mp3', 0.125, 0.45, 70, 6.0),
    'step_stone_2': (SRC + '/cand_Step_Indoors.mp3', 0.125, 0.235, 90, 4.0),
    'step_stone_3': (SRC + '/cand_Step_Indoors.mp3', 0.135, 0.40, 130, 9.0),
}


def decode(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def cut(path, t0, t1, hp, shelf):
    x = decode(path)
    y = x[int(t0 * SR):int(t1 * SR)].copy()
    y = declick(np.stack([y, y], 1)).mean(1)
    if hp:
        b, a = signal.butter(2, hp / (SR / 2), 'highpass')
        y = signal.lfilter(b, a, y)
    if shelf:
        with tempfile.TemporaryDirectory() as td:
            a_, b_ = f'{td}/a.wav', f'{td}/b.wav'
            sf.write(a_, y, SR, subtype='FLOAT')
            subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', a_, '-af', f'highshelf=f=2000:g={shelf}',
                            '-c:a', 'pcm_f32le', b_], check=True)
            y = decode(b_)
    fi, fo = int(0.003 * SR), int(0.06 * SR)
    y[:fi] *= np.linspace(0, 1, fi)
    y[-fo:] *= np.linspace(1, 0, fo) ** 2
    return y


def meas(y):
    with tempfile.TemporaryDirectory() as td:
        p = f'{td}/m.wav'
        sf.write(p, np.concatenate([y, np.zeros(3 * SR)]), SR, subtype='FLOAT')
        return ebur(p)


def tp_db(y):
    return 20 * np.log10(np.max(np.abs(signal.resample_poly(y, 4, 1))) + 1e-12)


def encode(y, out):
    with tempfile.TemporaryDirectory() as td:
        w = f'{td}/x.wav'
        sf.write(w, np.clip(y, -1, 1), SR, subtype='PCM_24')
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', w, '-ac', '1', '-ar', str(SR), '-c:a', 'libvorbis',
                        '-q:a', '5', out], check=True)


def build(out_dir, ids):
    os.makedirs(out_dir, exist_ok=True)
    for sid in ids:
        y0 = cut(*STEPS[sid])
        g, gr = TARGET - meas(y0)['st_max'], 0.0
        for _ in range(5):  # gain into the look-ahead limiter (TP <= -2.6) until the short-term max is on target
            y, gr = limit(y0 * 10 ** (g / 20))
            m = meas(y)
            if abs(m['st_max'] - TARGET) < 0.25:
                break
            g += TARGET - m['st_max']
        o = os.path.join(out_dir, sid + '.ogg')
        encode(y, o)
        z = decode(o)
        m = meas(z)
        print(json.dumps({'id': sid, 'limiter_gr_db': round(gr, 1), 's': round(len(z) / SR, 3), 'st_max': m['st_max'], 'tp_dbtp': m['tp_dbtp'],
                          'rms_db': round(20 * np.log10(np.sqrt(np.mean(z ** 2)) + 1e-12), 1),
                          'kb': round(os.path.getsize(o) / 1024, 1)}), flush=True)


def sim(d, prefix, n=400, seed=1):
    """Level of each played step = the file's 400 ms momentary max (K-weighted not needed for a relative test) + the
    random LEVEL_VAR; variant pick as Sfx.play(): random, never the same index twice in a row."""
    files = sorted(f for f in os.listdir(d) if f.startswith(prefix) and f.endswith('.ogg'))
    lv = []
    for f in files:
        z = decode(os.path.join(d, f))
        w = int(0.4 * SR)
        z = np.concatenate([z, np.zeros(w)])
        c = np.concatenate([[0], np.cumsum(z ** 2)])
        lv.append(10 * np.log10(np.max(c[w:] - c[:-w]) / w + 1e-20))
    rng = np.random.default_rng(seed)
    last, seq = -1, []
    for _ in range(n):
        k = int(rng.integers(len(files)))
        if k == last:
            k = (k + 1) % len(files)
        last = k
        seq.append(lv[k] + rng.uniform(-LEVEL_VAR, LEVEL_VAR))
    seq = np.array(seq)
    d1 = np.abs(np.diff(seq))
    alt = np.diff(seq)
    alt_share = float(np.mean(np.sign(alt[1:]) != np.sign(alt[:-1])))  # 1.0 = strict loud/soft alternation
    print(json.dumps({'prefix': prefix, 'files': files, 'file_levels_db': [round(v, 1) for v in lv],
                      'consecutive_diff_median_db': round(float(np.median(d1)), 2),
                      'consecutive_diff_p90_db': round(float(np.percentile(d1, 90)), 2),
                      'sign_flip_share': round(alt_share, 2)}))


def main():
    if sys.argv[1] == 'build':
        build(sys.argv[2], sys.argv[3:] or list(STEPS))
    elif sys.argv[1] == 'sim':
        sim(sys.argv[2], sys.argv[3], int(sys.argv[4]) if len(sys.argv) > 4 else 400)


if __name__ == '__main__':
    main()
