#!/usr/bin/env python3
"""Belfry interior bed from a shipped outdoor bed, no generation (art loop 15, side b, spec 15 B4b).
Recipe by MUSIC EVALUATOR 14 (music_ref/eval14/belfry_try/make_belfry.py), copied here as ours; `build` added:
  python3 -I music/gen/make_belfry.py build <in.ogg> <out.ogg> [seconds=42] [seed=3]
      recipe -> loop-safe seam (build_amb.loop_seam, 1.5 s equal-power crossfade of the end into the start)
      -> -30 LUFS-I, TP <= -6 dBTP (build_amb.gain_to) -> Ogg Vorbis q5 stereo 44.1 kHz (build_amb.encode)
The source beds are SAO Small renders (Stability AI Community License, "Powered by Stability AI"): credit as those.
Original description (MEVAL 14):
Wind heard from inside a tall stone tower = band-limited outdoor bed, gusts smeared (slow gain riding toward the median
level), then an own synthetic stone-room impulse response (decaying low-passed noise, RT60 3.4 s), 35/65 dry/wet.
usage: python3 -I make_belfry.py <in.ogg> <out.wav> [seconds=40] [seed=3]
Then: ffmpeg -i out.wav -af loudnorm=I=-30:TP=-6:LRA=7 -ar 44100 out_n.wav (and a loop-safe seam for the game).
Measured on amb_downs_a (MEVAL 14): gate_amb13 tonal 0/20, clicks 0/min, >=6 kHz 0.0 %, CLAP amb_p2 0.986,
LRA 3.4 LU, tilt -11 dB/oct (indicative: no real interior recording in the panel)."""
import subprocess, sys
import numpy as np
import soundfile as sf
from scipy import signal

SR = 44100


def load(p):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(float)


def build(src, dst, secs=42.0, seed=3):
    import os, tempfile
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from build_amb import encode, gain_to, loop_seam
    with tempfile.TemporaryDirectory() as td:
        w = f"{td}/b.wav"
        make(src, w, secs, seed)
        y, _ = sf.read(w, always_2d=True, dtype="float64")
        y = loop_seam(y)
        y = gain_to(y, -30.0, "lufs_i", -6.0, td)
        encode(y, dst)


def main():
    if sys.argv[1] == "build":
        build(sys.argv[2], sys.argv[3], float(sys.argv[4]) if len(sys.argv) > 4 else 42.0,
              int(sys.argv[5]) if len(sys.argv) > 5 else 3)
        return
    make(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 40.0,
         int(sys.argv[4]) if len(sys.argv) > 4 else 3)


def make(src, dst, secs=40.0, seed=3):
    x = load(src)
    need = int((secs + 6) * SR)
    if len(x) < need:
        x = np.resize(x, (need, 2))
    x = x[:need]
    b, a = signal.butter(1, 90 / (SR / 2), btype="high"); y = signal.lfilter(b, a, x, axis=0)
    b, a = signal.butter(1, 2600 / (SR / 2)); y = signal.lfilter(b, a, y, axis=0)
    k = int(0.4 * SR)
    ms = np.convolve((y ** 2).mean(1), np.ones(k) / k, mode="same") + 1e-12
    lev = 10 * np.log10(ms); g_db = -(lev - np.median(lev)) * 0.6
    bs, as_ = signal.butter(1, 0.6 / (SR / 2)); g_db = signal.filtfilt(bs, as_, g_db)
    y = y * (10 ** (g_db / 20))[:, None]
    rng = np.random.default_rng(seed); n = int(3.8 * SR); t = np.arange(n) / SR
    ir = np.zeros((n, 2))
    for c in range(2):
        nz = rng.standard_normal(n); bl, al = signal.butter(1, 3000 / (SR / 2)); nz = signal.lfilter(bl, al, nz)
        ir[:, c] = nz * np.exp(-6.91 * t / 3.4)
    ir[: int(0.012 * SR)] = 0; ir /= np.sqrt((ir ** 2).sum(0))
    wet = np.stack([signal.fftconvolve(y[:, c], ir[:, c])[: len(y)] for c in range(2)], 1)
    out = 0.35 * y / np.sqrt(np.mean(y ** 2)) + 0.65 * wet / np.sqrt(np.mean(wet ** 2))
    out = out[int(3 * SR): int((3 + secs) * SR)]
    out = out / np.abs(out).max() * 0.3
    sf.write(dst, out.astype(np.float32), SR)


if __name__ == "__main__":
    main()
