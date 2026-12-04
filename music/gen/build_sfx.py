#!/usr/bin/env python3
"""Build the shipped sound effects from Stable Audio Open Small takes (art loop 13, side b, spec 13 B2).

Takes are generated outside git (3 s / 2 s each, 44.1 kHz stereo WAV; prompts, seeds and the runner in README.md).
This script only finds ONE event in a take, cuts it, repairs clicks, levels and encodes it:

  build_sfx.py gate    <out.json> take.wav [...]               per take: events, the picked event span, melody (pitched
                                                               runs), clicks inside the event, 6-14 kHz swirl -> json
  build_sfx.py build   <out.ogg> <take.wav> <target> [max_s]   the picked event, declicked, 5 ms fade in, 20 ms fade out,
                                                               mono, short-term max = target LUFS (e.g. -26 / -20),
                                                               TP <= -2 dBTP, Ogg Vorbis q5 mono 44.1 kHz
  build_sfx.py measure <out.json> file.ogg [...]               LUFS short-term max, momentary max, TP, clicks, s, KB

Loudness of a short sound: ffmpeg ebur128 on the file followed by 3 s of digital silence, so the 3 s short-term
window sees the whole sound (for a 0.4 s swing the short-term max is ~9 dB under its momentary max). Measured on
the file as it is (mono); Godot plays a mono stream on both channels, which reads +3 dB as a stereo signal.

Gates (spec 13 B2): no pitched melody (the whole take: no 2 pitched runs of >= 100 ms more than a semitone apart; the
cut event: pitched for less than half its length), 0 clicks inside
the event after repair (the first 20 ms of the onset are the sound itself and are not counted), no metallic swirl
(6-14 kHz flicker over the event's body <= SWIRL_MAX dB, see hf_swirl in build_amb.py).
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
from build_amb import SR, click_events, declick, ebur  # noqa: E402

FR = 0.01            # 10 ms frames
SWIRL_MAX = 6.0      # dB, std of the 6-14 kHz band's frame-to-frame change over the event body
FADE_IN = 0.005
FADE_OUT = 0.020


def load_any(path):
    x, sr = sf.read(path, always_2d=True, dtype='float64')
    if sr != SR:
        raise SystemExit(f'{path}: {sr} Hz')
    return x


def fdb(m):
    n = int(FR * SR)
    k = len(m) // n
    e = np.sqrt((m[:k * n].reshape(k, n) ** 2).mean(1) + 1e-12)
    return 20 * np.log10(e)


def events(m):
    """Bursts: runs of 10 ms frames within 30 dB of the take's peak frame, merged across gaps < 80 ms."""
    db = fdb(m)
    on = db > db.max() - 30
    runs, i = [], 0
    while i < len(on):
        if on[i]:
            j = i
            while j < len(on) and on[j]:
                j += 1
            if runs and i - runs[-1][1] < 8:
                runs[-1][1] = j
            else:
                runs.append([i, j])
            i = j
        else:
            i += 1
    return db, runs


def pick(m, max_s):
    """The loudest burst with a clean onset; span = its onset - 10 ms .. where it falls 40 dB under its own peak
    (or the next burst, or max_s). Returns sample indices."""
    db, runs = events(m)
    best, bpk = None, -1e9
    for a, b in runs:
        pk = db[a:b].max()
        quiet_before = a == 0 or db[max(0, a - 3):a].max() < pk - 20
        score = pk + (6 if quiet_before else 0)
        if score > bpk:
            best, bpk = (a, b), score
    a, b = best
    pk = db[a:b].max()
    nxt = [r[0] for r in runs if r[0] > b]
    end = b
    stop = min(len(db), nxt[0] if nxt else len(db), a + int(max_s / FR))
    while end < stop and db[end] > pk - 40:
        end += 1
    n = int(FR * SR)
    s0 = max(0, (a - 1) * n)
    s1 = min(len(m), end * n)
    return s0, s1, len(runs)


def pitched_runs(m):
    """Frames (20 ms) whose strongest 100-5000 Hz peak stands >= 22 dB over the median spectrum: pitched. Returns the
    runs of >= 100 ms as (start_s, len_s, median_hz)."""
    f, t, Z = signal.stft(m, SR, nperseg=2048, noverlap=2048 - 882)
    P = np.abs(Z) ** 2
    band = (f > 100) & (f < 5000)
    Pb = P[band]
    fb = f[band]
    loud = 10 * np.log10(P.sum(0) + 1e-18)
    act = loud > loud.max() - 30
    pr = 10 * np.log10(Pb.max(0) / (np.median(Pb, 0) + 1e-18) + 1e-18)
    hz = fb[Pb.argmax(0)]
    tonal = (pr >= 22) & act
    out, i = [], 0
    while i < len(tonal):
        if tonal[i]:
            j = i
            while j < len(tonal) and tonal[j]:
                j += 1
            if (j - i) * 0.02 >= 0.1:
                out.append((round(float(t[i]), 2), round((j - i) * 0.02, 2), round(float(np.median(hz[i:j])))))
            i = j
        else:
            i += 1
    return out


def is_melody(runs):
    if len(runs) < 2:
        return False
    hz = [r[2] for r in runs]
    st = [12 * np.log2(h / hz[0]) for h in hz]
    return bool(max(st) - min(st) > 1.0)


def swirl(m):
    """6-14 kHz flicker over the event body (after the first 60 ms, frames within 30 dB of the peak)."""
    f, t, Z = signal.stft(m, SR, nperseg=1024, noverlap=512)
    b = (f > 6000) & (f < 14000)
    e = 10 * np.log10((np.abs(Z[b]) ** 2).sum(0) + 1e-18)
    tot = 10 * np.log10((np.abs(Z) ** 2).sum(0) + 1e-18)
    keep = (t > 0.06) & (tot > tot.max() - 30)
    e = e[keep]
    if len(e) < 4:
        return 0.0, 0.0
    hi = float((np.abs(Z[b][:, keep]) ** 2).sum() / ((np.abs(Z[:, keep]) ** 2).sum() + 1e-18))
    return round(float(np.std(np.diff(e))), 2), round(100 * hi, 2)


def clicks_in(y):
    """Click events after the first 20 ms (the onset is the sound)."""
    st = np.repeat(y[:, None], 2, 1) if y.ndim == 1 else y
    ev = [i for i in click_events(st) if i > int(0.02 * SR)]
    return len(ev)


def cut(x, max_s):
    m = x.mean(1)
    s0, s1, n_ev = pick(m, max_s)
    y = declick(x[s0:s1]).mean(1)
    fi, fo = int(FADE_IN * SR), int(FADE_OUT * SR)
    y[:fi] *= np.linspace(0, 1, fi)
    y[-fo:] *= np.linspace(1, 0, fo)
    return y, s0 / SR, (s1 - s0) / SR, n_ev


def meas(y):
    """Loudness of a mono signal as a file + 3 s of silence."""
    with tempfile.TemporaryDirectory() as td:
        p = f'{td}/m.wav'
        sf.write(p, np.concatenate([y, np.zeros(3 * SR)]), SR, subtype='FLOAT')
        m = ebur(p)
        mm = subprocess.run(['ffmpeg', '-nostats', '-i', p, '-af', 'ebur128', '-f', 'null', '-'], capture_output=True,
                            text=True).stderr
        import re
        mv = [float(v) for v in re.findall(r' M:\s*(-?[\d.]+)', mm[:mm.rfind('Summary:')]) if float(v) > -120]
        m['m_max'] = max(mv) if mv else -99.0
    return m


def main():
    cmd = sys.argv[1]
    if cmd == 'gate':
        res = []
        for p in sys.argv[3:]:
            x = load_any(p)
            name = os.path.basename(p)
            max_s = 3.0
            y, t0, dur, n_ev = cut(x, max_s)
            pr = pitched_runs(y)
            take_runs = pitched_runs(x.mean(1))
            sw, hi = swirl(y)
            tonal_s = sum(r[1] for r in pr)
            r = {'file': name, 'events': n_ev, 'event_start_s': round(t0, 2), 'event_s': round(dur, 2),
                 'pitched_runs_take': take_runs, 'melody': is_melody(take_runs), 'pitched_share_event':
                 round(tonal_s / max(dur, 1e-3), 2), 'clicks': clicks_in(y), 'swirl_db': sw, 'hf_6k_14k_pct': hi}
            r['pass'] = bool(not r['melody']) and r['pitched_share_event'] < 0.5 and r['clicks'] == 0 and \
                sw <= SWIRL_MAX and dur >= 0.08
            res.append(r)
            print(json.dumps(r))
        json.dump(res, open(sys.argv[2], 'w'), indent=1)
    elif cmd == 'build':
        out, take, target = sys.argv[2], sys.argv[3], float(sys.argv[4])
        max_s = float(sys.argv[5]) if len(sys.argv) > 5 else 3.0
        y, t0, dur, _ = cut(load_any(take), max_s)
        m = meas(y)
        y = y * 10 ** ((target - m['st_max']) / 20)
        m = meas(y)
        if m['tp_dbtp'] > -2.0:
            y = y * 10 ** ((-2.3 - m['tp_dbtp']) / 20)
        with tempfile.TemporaryDirectory() as td:
            w = f'{td}/x.wav'
            sf.write(w, np.clip(y, -1, 1), SR, subtype='PCM_24')
            subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', w, '-ac', '1', '-ar', str(SR), '-c:a', 'libvorbis',
                            '-q:a', '5', out], check=True)
        print(out, f'from {t0:.2f} s, {dur:.2f} s')
    elif cmd == 'measure':
        res = []
        for p in sys.argv[3:]:
            with tempfile.TemporaryDirectory() as td:
                w = f'{td}/d.wav'
                subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', p, '-ac', '1', '-c:a', 'pcm_f32le', w], check=True)
                y = load_any(w).mean(1)
            m = meas(y)
            r = {'file': os.path.basename(p), 'st_max': m['st_max'], 'm_max': m['m_max'], 'tp_dbtp': m['tp_dbtp'],
                 'clicks': clicks_in(y), 'seconds': round(len(y) / SR, 2), 'kb': round(os.path.getsize(p) / 1024, 1)}
            res.append(r)
            print(json.dumps(r))
        json.dump(res, open(sys.argv[2], 'w'), indent=1)


if __name__ == '__main__':
    main()
