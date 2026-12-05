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

Landings (art loop 19, side b):
  build_steps.py land <sfx_dir> [out_dir]     -> land_stone/grass/wade_1..2.ogg from the shipped step files

Stone steps v2 (art loop 16, side b; spec 16 B1 step 2 = MUSIC EVALUATOR 15 package, music_eval 15 2c):
  build_steps.py stone <out_dir>              -> out_dir/step_stone_1..4.ogg + one JSON line per file
The round-15 stone steps were one wooden-floor thud cut three ways (83-92 % below 250 Hz, attack correlation 0.92-0.98,
lost 5-9 LU on small speakers). v2 = four single hard-floor steps from "Walking in sandals" (Gravity Sound, CC BY 4.0,
Wikimedia Commons; cuts at 2.52, 3.72, 14.26, 3.06 s, 0.27 s each), hp 60 Hz, 3 ms in / 40 ms out fades, ONE gain pass to
-32 LUFS short-term max, a 4x-oversampled limiter at -3.5 dBFS (ffmpeg alimiter at 192 kHz, attack 1 ms, release 30 ms;
the peak gain reduction is printed) = MEVAL 15's eval15/stone_try/lim_stone.py; then the round-15 Step Indoors body
(step_stone_1/2/3.ogg of 8a7476b, copies in SRC as body15_step_stone_N.ogg; _1 again for step 4) at -9 dB under the
click, and the sum peak-normalised to -3.5 dBFS. Ogg q5 mono 48 kHz.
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


# --- stone steps v2 (art16b) -------------------------------------------------------------------------------------------
STONE_SRC = SRC + '/ref_Walking_in_sandals.wav'
STONE_CUTS = [2.52, 3.72, 14.26, 3.06]
STONE_BODY = [SRC + '/body15_step_stone_%d.ogg' % k for k in (1, 2, 3, 1)]
STONE_TARGET = -32.0      # LUFS short-term max of the click before the limiter (ONE gain pass, no loop)
STONE_LIMIT_DB = -3.5     # limiter ceiling and the final peak of the layered step
STONE_BODY_DB = [-9.0, -9.0, -9.0, -10.0]  # the round-15 body under each click (step 4: body _1 again, 1 dB lower: at -9 its
#                                            low250 read 0.555 against the 0.55 bound, its click being capped by STONE_MAX_GR)
STONE_MAX_GR = 6.0        # dB, most peak gain reduction the limiter may apply
SR_STONE = 48000


def _ff_st(path):
    import re
    e = subprocess.run(['ffmpeg', '-v', 'info', '-i', path, '-af', 'apad=pad_dur=3,ebur128=peak=true', '-f', 'null', '-'],
                       capture_output=True).stderr.decode()
    return (max(float(m) for m in re.findall(r'S:\s*(-?[\d.]+)', e)),
            float(re.findall(r'Peak:\s*(-?[\d.inf]+)\s*dBFS', e)[-1]))


def _dec48(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(SR_STONE), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def build_stone(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    lim = 10 ** (STONE_LIMIT_DB / 20)
    with tempfile.TemporaryDirectory() as td:
        for n, t in enumerate(STONE_CUTS, 1):
            raw, clk = f'{td}/r{n}.wav', f'{td}/c{n}.wav'
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', str(t), '-t', '0.27', '-i', STONE_SRC, '-ac', '1', '-ar',
                            str(SR_STONE), '-af', 'highpass=f=60,afade=t=in:d=0.003,afade=t=out:st=0.23:d=0.04', raw], check=True)
            s0, p0 = _ff_st(raw)
            # ONE gain pass to the target, capped so the limiter takes at most STONE_MAX_GR dB off the peak (the spec's
            # bound; cut 4's raw peak is high for its loudness and would take 7 dB at the full -32 target)
            g = min(STONE_TARGET - s0, STONE_LIMIT_DB + STONE_MAX_GR - p0)
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', raw, '-af',
                            f'volume={g:.2f}dB,aresample=192000,alimiter=limit={lim:.3f}:attack=1:release=30:level=disabled:asc=1,'
                            f'aresample={SR_STONE}', '-c:a', 'pcm_f32le', clk], check=True)
            c = _dec48(clk)
            b = _dec48(STONE_BODY[n - 1]) * 10 ** (STONE_BODY_DB[n - 1] / 20)
            y = np.zeros(max(len(c), len(b)))
            y[:len(c)] += c
            y[:len(b)] += b
            y *= lim / (np.max(np.abs(y)) + 1e-12)
            o = os.path.join(out_dir, f'step_stone_{n}.ogg')
            w = f'{td}/y{n}.wav'
            sf.write(w, y, SR_STONE, subtype='PCM_24')
            subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', w, '-ac', '1', '-c:a', 'libvorbis', '-q:a', '5', o], check=True)
            st, tp = _ff_st(o)
            print(json.dumps({'id': f'step_stone_{n}', 'cut_s': t, 'gain_db': round(g, 1), 'raw_peak_dbfs': p0,
                              'peak_gr_db': round(max(0.0, p0 + g - STONE_LIMIT_DB), 1), 'st_max': st, 'peak_dbfs': tp,
                              's': round(len(_dec48(o)) / SR_STONE, 3), 'kb': round(os.path.getsize(o) / 1024, 1)}), flush=True)


def _m_max(path, af=''):
    """EBU momentary max (LUFS) of a file + 3 s of silence, optionally through a filter chain first."""
    import re
    chain = (af + ',' if af else '') + 'apad=pad_dur=3,ebur128'
    e = subprocess.run(['ffmpeg', '-nostats', '-i', path, '-af', chain, '-f', 'null', '-'],
                       capture_output=True, text=True).stderr
    body = e[:e.rfind('Summary:')]
    mv = [float(v) for v in re.findall(r' M:\s*(-?[\d.]+)', body) if float(v) > -120]
    return max(mv)


WADE_SRC = '/work/pale-atlas-assets-src/sfx_water'
# art17b (spec 17 B3 step 1 = MUSIC EVALUATOR 16 package, music_eval 16 6, prototype eval16/wade_v2.py): four cuts of
# "Water Step Splashes (Yo Frankie!)", Blender Foundation, CC-BY 3.0,
# https://opengameart.org/content/water-step-splashes-yo-frankie (copies outside git in WADE_SRC).
# id -> (file, start_s, end_s)
WADE_CUTS = {
    'step_wade_1': ('sfx_step_water_l.flac', 0.00, 0.40),
    'step_wade_2': ('sfx_step_water_r.flac', 0.00, 0.40),
    'step_wade_3': ('sfx_step_water_l.flac', 0.46, 0.79),
    'step_wade_4': ('sfx_step_water_r.flac', 0.54, 0.797),
}
WADE_SR = 48000
WADE_TARGET = -24.5   # momentary max, LUFS (K-weighted 400 ms window, as the prototype)
WADE_PEAK = -3.0      # dBFS sample-peak ceiling after levelling (wade_4 reads -1.0 before it)


def _kw48(x):
    """ITU-R BS.1770 K-weighting at 48 kHz (same coefficients as the prototype's bounce14.kw)."""
    b1 = [1.53512485958697, -2.69169618940638, 1.19839281085285]
    a1 = [1.0, -1.69065929318241, 0.73248077421585]
    b2 = [1.0, -2.0, 1.0]
    a2 = [1.0, -1.99004745483398, 0.99007225036621]
    return signal.lfilter(b2, a2, signal.lfilter(b1, a1, x))


def _mom_max48(y, weighted=True):
    """Max 400 ms mean-square level, LUFS-style. weighted=False = the prototype's levelling ruler: eval16/wade_v2.py calls
    bounce14.mom_max (which expects a K-weighted input) on the raw cut, so its "-24.5" is unweighted; copied exactly."""
    w, h = int(0.4 * WADE_SR), int(0.1 * WADE_SR)
    z = np.concatenate([y, np.zeros(max(0, w - len(y)))])
    z = _kw48(z) if weighted else z
    v = [np.mean(z[i:i + w] ** 2) for i in range(0, len(z) - w + 1, h)]
    return -0.691 + 10 * np.log10(max(v) + 1e-20)


def _hp48(x, fc):
    """2nd-order RBJ high-pass applied twice (= the prototype's bounce14.hp)."""
    w0 = 2 * np.pi * fc / WADE_SR
    q = 0.7071
    al, c = np.sin(w0) / (2 * q), np.cos(w0)
    b = np.array([(1 + c) / 2, -(1 + c), (1 + c) / 2]) / (1 + al)
    a = np.array([1, -2 * c / (1 + al), (1 - al) / (1 + al)])
    return signal.lfilter(b, a, signal.lfilter(b, a, x))


def build_wade(sfx_dir):
    """Wading v2: hp 80 Hz, 3 ms in / 60 ms out, each cut to momentary max -24.5 LUFS, then a look-ahead peak limiter
    at -3 dBFS (only wade_4 needs it), Vorbis q4 mono 48 kHz -> sfx_dir/step_wade_1..4.ogg + one JSON line per file.
    Replaces the round-16 recipe (grass steps low-passed at 1.2 kHz: a muffled thud, music_eval 16 2c)."""
    import json as _json
    from build_hits import limit as _limit, true_peak_db as _tp
    import build_hits as _bh
    for sid, (fn, a, b) in WADE_CUTS.items():
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', f'{WADE_SRC}/{fn}', '-ac', '1', '-ar', str(WADE_SR), '-f',
                              'f32le', '-'], capture_output=True, check=True).stdout
        x = np.frombuffer(raw, np.float32).astype(np.float64)
        y = _hp48(x[int(a * WADE_SR):int(b * WADE_SR)], 80.0)
        f = np.ones(len(y))
        n, m = int(0.003 * WADE_SR), int(0.06 * WADE_SR)
        f[:n] = np.linspace(0, 1, n)
        f[-m:] = np.linspace(1, 0, m)
        y = y * f
        y = y * 10 ** ((WADE_TARGET - _mom_max48(y, weighted=False)) / 20)
        pk0 = 20 * np.log10(np.max(np.abs(y)) + 1e-12)
        gr = 0.0
        if pk0 > WADE_PEAK:
            sr0 = _bh.SR
            _bh.SR = WADE_SR  # the limiter's look-ahead/release are in samples of build_hits.SR
            try:
                y, gr = _limit(y, ceil_db=WADE_PEAK - 0.3)
            finally:
                _bh.SR = sr0
        out = f'{sfx_dir}/{sid}.ogg'
        with tempfile.TemporaryDirectory() as td:
            w = f'{td}/w.wav'
            sf.write(w, np.clip(y, -1, 1), WADE_SR, subtype='PCM_24')
            subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', w, '-ac', '1', '-c:a', 'libvorbis', '-q:a', '4',
                            out], check=True)
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', out, '-ac', '1', '-ar', str(WADE_SR), '-f', 'f32le', '-'],
                             capture_output=True, check=True).stdout
        z = np.frombuffer(raw, np.float32).astype(np.float64)
        X = np.abs(np.fft.rfft(z)) ** 2
        fr = np.fft.rfftfreq(len(z), 1 / WADE_SR)
        t = X.sum()
        print(_json.dumps({'id': sid, 'src': fn, 'cut_s': [a, b], 'peak_before_dbfs': round(float(pk0), 1),
                           'limiter_gr_db': round(gr, 1), 'mom_max_kw': round(float(_mom_max48(z)), 1),
                           'peak_dbfs': round(float(20 * np.log10(np.max(np.abs(z)) + 1e-12)), 2),
                           'tp_dbtp': round(float(_tp(z)), 2), 'low250': round(float(X[fr < 250].sum() / t), 3),
                           'hi4k': round(float(X[fr > 4000].sum() / t), 3), 'centroid': int((fr * X).sum() / t),
                           'bytes': os.path.getsize(out)}), flush=True)


# --- landings (art19b, spec 19 B2 step 2 = MUSIC EVALUATOR 18 package, music_eval 18 §5.2) -----------------------------
# Teo lands from a jump/drop: per surface two takes, each = step take A + step take B 22 ms later at -3 dB + take A at
# varispeed 0.8 under both at -6 dB (a heavier, lower heel), re-levelled to the surface's step momentary max +4 dB with
# a look-ahead limiter at <= -3 dBTP. The takes are the shipped step files (same sources, same credits: Gravity Sound
# "Walking on grass" / "Walking in sandals" / "Step Indoors", CC BY 4.0; Yo Frankie! water steps, CC BY 3.0).
LAND_SR = 48000
LAND_TAKES = {  # id -> [(take A, take B), ...] (shipped step files)
    'land_stone': [('step_stone_1', 'step_stone_2'), ('step_stone_3', 'step_stone_4')],
    'land_grass': [('step_grass_2', 'step_grass_3'), ('step_grass_4', 'step_grass_1')],
    'land_wade': [('step_wade_1', 'step_wade_2'), ('step_wade_3', 'step_wade_4')],
}
LAND_OVER_STEP = 4.0   # dB over the surface's step momentary max (median of its step files)
LAND_TP = -3.0         # dBTP ceiling
# art20a (spec 20 A1 step 1 = MUSIC EVALUATOR 19 package): the grass landing read soft (less low end than a plain grass
# step; MEVAL 19 sound.md). Grass only: a low body under take A = the round-15 "Step Indoors" body cuts already under the
# stone steps (STONE_BODY files, Gravity Sound, CC BY 4.0), low-passed at LAND_BODY_LP Hz, LAND_BODY_DB under take A,
# starting with it; and the 0.8 varispeed layer down to LAND_SLOW_DB (its 1.25x-longer heel slowed the attack).
LAND_BODY = {'land_grass': [SRC + '/body15_step_stone_1.ogg', SRC + '/body15_step_stone_3.ogg']}
LAND_BODY_DB = float(os.environ.get('LAND_BODY_DB', '-8'))
LAND_BODY_LP = float(os.environ.get('LAND_BODY_LP', '400'))
LAND_BODY_OFS = float(os.environ.get('LAND_BODY_OFS', '0'))   # s after take A's start
LAND_SLOW_DB = {'land_grass': float(os.environ.get('LAND_SLOW_DB', '-9'))}


def _dec(path, sr):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(sr), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def _mom_kw(y, sr=48000):
    """EBU momentary max (K-weighted 400 ms, 100 ms hop) of y + silence, LUFS."""
    w, h = int(0.4 * sr), int(0.1 * sr)
    z = _kw48(np.concatenate([y, np.zeros(w)]))
    c = np.concatenate([[0], np.cumsum(z ** 2)])
    v = [(c[i + w] - c[i]) / w for i in range(0, len(z) - w + 1, h)]
    return -0.691 + 10 * np.log10(max(v) + 1e-20)


def build_land(sfx_dir, out_dir=None):
    from build_hits import limit as _limit, true_peak_db as _tp
    import build_hits as _bh
    out_dir = out_dir or sfx_dir
    os.makedirs(out_dir, exist_ok=True)
    for lid, pairs in LAND_TAKES.items():
        surf = lid.split('_')[1]
        steps = sorted(f for f in os.listdir(sfx_dir) if f.startswith('step_' + surf + '_') and f.endswith('.ogg'))
        step_m = float(np.median([_mom_kw(_dec(os.path.join(sfx_dir, f), LAND_SR)) for f in steps]))
        target = step_m + LAND_OVER_STEP
        for n, (ta, tb) in enumerate(pairs, 1):
            a = _dec(os.path.join(sfx_dir, ta + '.ogg'), LAND_SR)
            b = _dec(os.path.join(sfx_dir, tb + '.ogg'), LAND_SR)
            slow = signal.resample_poly(a, 5, 4)  # varispeed 0.8: 1.25x longer, pitch down by the same ratio
            d = int(0.022 * LAND_SR)
            body = None
            if lid in LAND_BODY:
                bs, ba = signal.butter(4, LAND_BODY_LP / (LAND_SR / 2), 'low')
                body = signal.lfilter(bs, ba, _dec(LAND_BODY[lid][n - 1], LAND_SR))
                # level relative to take A: body peak sits LAND_BODY_DB under take A's peak
                body *= np.max(np.abs(a)) / (np.max(np.abs(body)) + 1e-12) * 10 ** (LAND_BODY_DB / 20)
            bo = int(LAND_BODY_OFS * LAND_SR)
            y = np.zeros(max(len(a), d + len(b), len(slow), bo + (len(body) if body is not None else 0)))
            y[:len(slow)] += slow * 10 ** (LAND_SLOW_DB.get(lid, -6.0) / 20)
            if body is not None:
                y[bo:bo + len(body)] += body
            y[:len(a)] += a
            y[d:d + len(b)] += b * 10 ** (-3 / 20)
            k = np.nonzero(np.abs(y) > np.max(np.abs(y)) * 10 ** (-40 / 20))[0]
            y = y[:min(len(y), int(k[-1]) + int(0.03 * LAND_SR))]  # the tail under -40 dB of the peak goes (size)
            fo = int(0.05 * LAND_SR)
            y[-fo:] *= np.linspace(1, 0, fo) ** 2
            o = os.path.join(out_dir, f'{lid}_{n}.ogg')
            g, gr, ceil = 0.0, 0.0, LAND_TP - 0.4
            for _ in range(6):  # level and ceiling measured on the ENCODED file (Vorbis moves both a little)
                yl, gr = _limit_at(y * 10 ** (g / 20), _limit, _bh, ceil)
                _enc_land(yl, o)
                z = _dec(o, LAND_SR)
                m, tp = _mom_kw(z), _tp(z)
                if abs(m - target) < 0.15 and tp <= LAND_TP:
                    break
                g += target - m
                if tp > LAND_TP:
                    ceil -= tp - LAND_TP + 0.1
            print(json.dumps({'id': f'{lid}_{n}', 'takes': [ta, tb, ta + '@0.8'] + ([os.path.basename(LAND_BODY[lid][n - 1])] if lid in LAND_BODY else []), 'step_mom_max': round(step_m, 1),
                              'target': round(target, 1), 'mom_max': round(float(_mom_kw(z)), 1),
                              'over_step_db': round(float(_mom_kw(z)) - step_m, 1), 'limiter_gr_db': round(gr, 1),
                              'tp_dbtp': round(float(_tp(z)), 2), 's': round(len(z) / LAND_SR, 3),
                              'bytes': os.path.getsize(o)}), flush=True)


def _limit_at(y, _limit, _bh, ceil):
    sr0 = _bh.SR
    _bh.SR = LAND_SR
    try:
        return _limit(y, ceil_db=ceil)
    finally:
        _bh.SR = sr0


LAND_OGG = ['-ar', '24000', '-c:a', 'libvorbis', '-q:a', '0', '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact']  # 6 files <= 30 KB (Vorbis headers are ~3 KB of each)


def _enc_land(y, o):
    with tempfile.TemporaryDirectory() as td:
        w = f'{td}/w.wav'
        sf.write(w, np.clip(y, -1, 1), LAND_SR, subtype='PCM_24')
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', w, '-ac', '1'] + LAND_OGG + [o], check=True)


def main():
    if sys.argv[1] == 'land':
        build_land(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
        return
    if sys.argv[1] == 'wade':
        build_wade(sys.argv[2])
        return
    if sys.argv[1] == 'build':
        build(sys.argv[2], sys.argv[3:] or list(STEPS))
    elif sys.argv[1] == 'stone':
        build_stone(sys.argv[2])
    elif sys.argv[1] == 'sim':
        sim(sys.argv[2], sys.argv[3], int(sys.argv[4]) if len(sys.argv) > 4 else 400)


if __name__ == '__main__':
    main()
