#!/usr/bin/env python3
"""Build the shipped ambience beds and stingers from Stable Audio Open Small takes (art loop 12, side b).

Takes are generated outside git (11 s each, 44.1 kHz stereo WAV, see README.md for prompts, seeds and the runner).
This script only cuts, crossfades, levels and encodes them:

  build_amb.py gate  <out.json> take.wav [...]          per-take gates (clicks/min, hard cuts, tonality) -> json
  build_amb.py bed   <out.ogg> <seconds|0> take.wav [...]  takes in order, 1.5 s equal-power crossfades, exact loop
                                                          seam (the last 1.5 s crossfaded into the start), -28 LUFS
  build_amb.py sting <out.ogg> take.wav [tail_s]          trim lead-in, natural tail fade, -20 LUFS short-term max
  build_amb.py measure <out.json> file.ogg [...]          LUFS-I, short-term max, true peak, clicks/min, seam jump
  build_amb.py eq    <out.ogg> <in> <downs|hub|belfry> [lufs]  per-bed EQ (BED_EQ, round 13 de-hiss) on a finished loop,
                                                          filtered with wrap-around padding so the loop seam stays exact,
                                                          then re-levelled (default -28 LUFS-I, TP <= -3)
  build_amb.py bed   ... takes the EQ too when env BED=<name> is set (applied before loudness)

Loudness targets (music_eval 11 section 6): bed -28 +-2 LUFS-I and TP <= -3 dBTP; stinger -20 +-2 LUFS short-term
max and TP <= -2 dBTP. Encoding: Ogg Vorbis q5, 44.1 kHz stereo (ffmpeg libvorbis).
"""
import json
import re
import subprocess
import sys
import tempfile

import numpy as np
import soundfile as sf
from scipy import signal

SR = 44100
XF = 1.5  # crossfade seconds
# Round 13 de-hiss (MUSIC EVALUATOR 12 section 2c/6): the SAO beds carry a flat broadband floor up to 16 kHz that real
# wind lacks. ffmpeg filter chains, applied before loudness. Downs: 0.57 % / 0.11 % energy >= 6 kHz after (was 10.3 / 2.2).
BED_EQ = {
    'downs': 'highshelf=f=2500:g=-10,lowpass=f=7000:p=2',
    'hub': 'highshelf=f=4000:g=-4,lowpass=f=9000',
    'belfry': 'highshelf=f=3000:g=-8,lowpass=f=7000:p=2',
}


def ebur(path):
    p = subprocess.run(['ffmpeg', '-nostats', '-i', path, '-af', 'ebur128=peak=true', '-f', 'null', '-'],
                       capture_output=True, text=True).stderr
    tail = p[p.rfind('Summary:'):]
    g = lambda k: float(re.search(k + r':\s+(-?[\d.]+|-inf)', tail).group(1).replace('-inf', '-99'))
    # short-term max: largest "S:" value over the run (3 s window)
    st = [float(v) for v in re.findall(r'S:\s*(-?[\d.]+)', p[:p.rfind('Summary:')]) if float(v) > -120]
    return {'lufs_i': g(r'I'), 'lra': g(r'LRA'), 'tp_dbtp': g(r'Peak'), 'st_max': max(st) if st else -99.0}


def load(path):
    x, sr = sf.read(path, always_2d=True, dtype='float64')
    assert sr == SR, f'{path}: {sr} Hz'
    if x.shape[1] == 1:
        x = np.repeat(x, 2, 1)
    return x


def clicks_per_min(x):
    mono = x.mean(1)
    hp = signal.sosfilt(signal.butter(4, 6000, 'hp', fs=SR, output='sos'), mono)
    d = np.abs(np.diff(hp))
    loc = np.sqrt(np.abs(signal.fftconvolve(hp ** 2, np.ones(2048) / 2048, 'same')))[1:] + 1e-6
    return float((d > 12 * loc).sum() / (len(mono) / SR / 60))


def frame_db(x, win=0.05):
    mono = x.mean(1)
    n = int(win * SR)
    k = len(mono) // n
    e = np.sqrt((mono[:k * n].reshape(k, n) ** 2).mean(1) + 1e-12)
    return 20 * np.log10(e)


def hard_cuts(x):
    """Jumps of > 12 dB between neighbouring 50 ms frames (outside the first/last 0.3 s)."""
    db = frame_db(x)
    j = np.abs(np.diff(db))[6:-6]
    return int((j > 12).sum())


def tonality(x):
    """How much of the spectrum sits in sustained narrow peaks (notes/hum) vs broadband noise.
    peak_share = energy within +-1 bin of the 8 strongest stationary peaks / total, on the long-term spectrum."""
    mono = x.mean(1)
    f, P = signal.welch(mono, SR, nperseg=16384)
    band = (f > 80) & (f < 8000)
    Pb = P[band]
    base = signal.medfilt(Pb, 101)
    prom = Pb / (base + 1e-18)
    pk, _ = signal.find_peaks(prom, height=6.0, distance=8)
    pk = pk[np.argsort(prom[pk])[::-1][:8]]
    share = sum(Pb[max(0, i - 1):i + 2].sum() for i in pk) / (Pb.sum() + 1e-18)
    flat = float(np.exp(np.mean(np.log(Pb + 1e-18))) / (np.mean(Pb) + 1e-18))
    return {'peak_share': round(float(share), 3), 'n_peaks': int(len(pk)),
            'peaks_hz': [round(float(f[band][i])) for i in pk], 'flatness': round(flat, 3)}


def hf_swirl(x):
    """Metallic swirl/phasing proxy: frame-to-frame spectral flux in 6-14 kHz relative to its mean level (std of
    the band's log energy over 50 ms frames, dB). Natural wind/room tone moves slowly; codec-like swirl flickers."""
    mono = x.mean(1)
    f, t, Z = signal.stft(mono, SR, nperseg=2048, noverlap=1024)
    b = (f > 6000) & (f < 14000)
    e = 10 * np.log10((np.abs(Z[b]) ** 2).sum(0) + 1e-18)
    return round(float(np.std(np.diff(e))), 2)


def click_events(x, thr=12.0):
    """Sample indices of impulsive clicks: HP 6 kHz derivative spikes > thr x local RMS (same detector as the
    evaluator's measure.py), grouped within 5 ms."""
    mono = x.mean(1)
    hp = signal.sosfilt(signal.butter(4, 6000, 'hp', fs=SR, output='sos'), mono)
    d = np.abs(np.diff(hp))
    loc = np.sqrt(np.abs(signal.fftconvolve(hp ** 2, np.ones(2048) / 2048, 'same')))[1:] + 1e-6
    ev = []
    for i in np.where(d > thr * loc)[0]:
        if not ev or i - ev[-1] > 220:
            ev.append(int(i))
    return ev


def declick(x, passes=3):
    """Repair isolated clicks: inside +-3 ms of each click the signal is replaced by its 3.5 kHz low-passed self
    (zero phase), with 1 ms ramps. Keeps the body of the sound, removes the spike. Re-detects up to `passes` times."""
    sos = signal.butter(4, 3500, 'lp', fs=SR, output='sos')
    y = x.copy()
    w, r = int(0.003 * SR), int(0.001 * SR)
    for _ in range(passes):
        ev = click_events(y)
        if not ev:
            break
        for i in ev:
            a, b = max(0, i - w - 512), min(len(y), i + w + 512)
            lp = signal.sosfiltfilt(sos, y[a:b], axis=0)
            m = np.zeros(b - a)
            c0, c1 = max(0, i - w - a), min(b - a, i + w - a)
            m[c0:c1] = 1.0
            ramp = np.linspace(0, 1, r)
            m[max(0, c0 - r):c0] = ramp[-(c0 - max(0, c0 - r)):] if c0 > 0 else m[max(0, c0 - r):c0]
            m[c1:min(b - a, c1 + r)] = ramp[::-1][:min(b - a, c1 + r) - c1]
            y[a:b] = y[a:b] * (1 - m[:, None]) + lp * m[:, None]
    return y


def trim_take(x):
    """Drop a fade-in / tail-off: keep the span whose 50 ms level stays within 9 dB of the take's median level."""
    db = frame_db(x)
    med = np.median(db)
    ok = np.where(db > med - 9)[0]
    a, b = (ok[0], ok[-1] + 1) if len(ok) else (0, len(db))
    n = int(0.05 * SR)
    return x[a * n: min(len(x), b * n)]


def eqp(n):
    t = np.linspace(0, 1, n)[:, None]
    return np.sin(t * np.pi / 2), np.cos(t * np.pi / 2)


def join(parts):
    n = int(XF * SR)
    y = parts[0]
    fi, fo = eqp(n)
    for p in parts[1:]:
        y = np.concatenate([y[:-n], y[-n:] * fo + p[:n] * fi, p[n:]])
    return y


def loop_seam(y):
    n = int(XF * SR)
    fi, fo = eqp(n)
    out = y[:-n].copy()
    out[:n] = y[:n] * fi + y[-n:] * fo
    return out


def gain_to(x, target, key, tp_max, tmpdir):
    """Linear gain so that ebur key (lufs_i or st_max) hits target; then make sure the true peak <= tp_max."""
    p = f'{tmpdir}/m.wav'
    sf.write(p, x, SR, subtype='FLOAT')
    m = ebur(p)
    g = 10 ** ((target - m[key]) / 20)
    y = x * g
    sf.write(p, y, SR, subtype='FLOAT')
    m2 = ebur(p)
    if m2['tp_dbtp'] > tp_max:  # rare for beds; a stinger's strike may need it: lower the whole file to pass TP
        y = y * 10 ** ((tp_max - 0.3 - m2['tp_dbtp']) / 20)
    return y


def apply_eq(x, chain, pad_s=2.0):
    """Run an ffmpeg filter chain over a LOOP: wrap-pad both ends (end before, start after), filter, cut the middle,
    so the IIR start-up never lands on the loop point."""
    n = min(len(x) - 1, int(pad_s * SR))
    z = np.concatenate([x[-n:], x, x[:n]])
    with tempfile.TemporaryDirectory() as td:
        a, b = f'{td}/a.wav', f'{td}/b.wav'
        sf.write(a, z, SR, subtype='FLOAT')
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', a, '-af', chain, '-c:a', 'pcm_f32le', b], check=True)
        y = load(b)
    return y[n:n + len(x)]


def decode(path):
    with tempfile.TemporaryDirectory() as td:
        w = f'{td}/d.wav'
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', path, '-ar', str(SR), '-ac', '2', '-c:a', 'pcm_f32le', w],
                       check=True)
        return load(w)


def encode(y, out):
    with tempfile.TemporaryDirectory() as td:
        w = f'{td}/x.wav'
        sf.write(w, np.clip(y, -1, 1), SR, subtype='PCM_24')
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', w, '-ac', '2', '-ar', str(SR), '-c:a', 'libvorbis',
                        '-q:a', '5', out], check=True)


def seam_jump(path):
    """|step across the loop point| / median |step| inside the file (1 = as smooth as anywhere else)."""
    with tempfile.TemporaryDirectory() as td:
        w = f'{td}/d.wav'
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', path, w], check=True)
        x = load(w)
    d = np.abs(np.diff(x.mean(1)))
    wrap = abs(x[0].mean() - x[-1].mean())
    return round(float(wrap / (np.median(d) + 1e-12)), 2), round(len(x) / SR, 2)


def main():
    cmd = sys.argv[1]
    if cmd == 'gate':
        res = []
        for p in sys.argv[3:]:
            x = load(p)
            r = {'file': p.split('/')[-2] + '/' + p.split('/')[-1], 'clicks_per_min': round(clicks_per_min(x), 1),
                 'hard_cuts': hard_cuts(x), 'hf_swirl': hf_swirl(x), 'len_trim': round(len(trim_take(x)) / SR, 2)}
            r.update(tonality(x))
            res.append(r)
            print(json.dumps(r))
        json.dump(res, open(sys.argv[2], 'w'), indent=1)
    elif cmd == 'bed':
        out, secs, takes = sys.argv[2], float(sys.argv[3]), sys.argv[4:]
        y = loop_seam(join([declick(trim_take(load(t))) for t in takes]))
        if secs > 0:  # cut to length, then re-seam the cut (keeps the loop exact)
            y = y[: int((secs + XF) * SR)]
            y = loop_seam(y)
        import os
        if os.environ.get('BED') in BED_EQ:
            y = apply_eq(y, BED_EQ[os.environ['BED']])
        with tempfile.TemporaryDirectory() as td:
            y = gain_to(y, float(os.environ.get('BED_LUFS', -28.0)), 'lufs_i', -3.0, td)
        encode(y, out)
        print(out, round(len(y) / SR, 2), 's')
    elif cmd == 'eq':
        out, src, bed = sys.argv[2], sys.argv[3], sys.argv[4]
        target = float(sys.argv[5]) if len(sys.argv) > 5 else -28.0
        y = apply_eq(decode(src), BED_EQ[bed])
        with tempfile.TemporaryDirectory() as td:
            y = gain_to(y, target, 'lufs_i', -3.0, td)
        encode(y, out)
        print(out, round(len(y) / SR, 2), 's', bed, BED_EQ[bed])
    elif cmd == 'sting':
        out, take = sys.argv[2], sys.argv[3]
        tail = float(sys.argv[4]) if len(sys.argv) > 4 else 0.0
        x = declick(load(take))
        db = frame_db(x, 0.01)
        live = np.where(db > -100)[0]  # SAO small takes end in digital silence after ~10 s: cut there first
        x = x[: (live[-1] + 1) * int(0.01 * SR)]
        db = frame_db(x, 0.01)
        on = int(np.argmax(db > db.max() - 30))  # first 10 ms frame within 30 dB of the peak
        x = x[max(0, on * int(0.01 * SR) - int(0.01 * SR)):]
        if tail > 0:
            x = x[: int(tail * SR)]
        n = min(len(x) // 3, int(1.5 * SR))  # natural tail: cosine fade over the last 1.5 s
        x[-n:] *= np.cos(np.linspace(0, 1, n) * np.pi / 2)[:, None] ** 2
        x[: int(0.004 * SR)] *= np.linspace(0, 1, int(0.004 * SR))[:, None]  # 4 ms de-click at the start
        with tempfile.TemporaryDirectory() as td:
            x = gain_to(x, -20.0, 'st_max', -2.0, td)
        encode(x, out)
        print(out, round(len(x) / SR, 2), 's')
    elif cmd == 'measure':
        res = []
        for p in sys.argv[3:]:
            m = ebur(p)
            with tempfile.TemporaryDirectory() as td:
                w = f'{td}/d.wav'
                subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', p, w], check=True)
                x = load(w)
            m['clicks_per_min'] = round(clicks_per_min(x), 1)
            m['seam_jump'], m['seconds'] = seam_jump(p)
            import os
            m['kb'] = round(os.path.getsize(p) / 1024)
            m['file'] = p.split('/')[-1]
            res.append(m)
            print(json.dumps(m))
        json.dump(res, open(sys.argv[2], 'w'), indent=1)


if __name__ == '__main__':
    main()
