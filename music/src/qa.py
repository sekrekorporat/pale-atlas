"""Listen-check by numbers: python3 music/src/qa.py <music_dir> [png_dir]
Per stem: integrated loudness (ebur128), loudness range, true peak, share of energy in 100-250 Hz (mud) and
above 6 kHz (harshness), loop-seam jump. Writes one spectrogram PNG per cue (full stem) to png_dir if given."""
import glob, json, os, re, subprocess, sys

import numpy as np


def pcm(path, sr=22050):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(sr), "-f", "f32le", "-"],
                       capture_output=True)
    return np.frombuffer(r.stdout, dtype=np.float32), sr


def ebur(path):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"],
                       capture_output=True, text=True).stderr
    tail = r[r.rfind("Summary:"):]
    g = lambda k: float(re.search(k + r":\s+(-?[\d.]+|-inf)", tail).group(1).replace("-inf", "-99"))
    return g("I"), g("LRA"), g("Peak")


def bands(x, sr):
    spec = np.abs(np.fft.rfft(x * np.hanning(len(x)))) ** 2
    f = np.fft.rfftfreq(len(x), 1 / sr)
    tot = spec.sum() + 1e-12
    return spec[(f >= 100) & (f < 250)].sum() / tot, spec[f >= 6000].sum() / tot


def main():
    d = sys.argv[1]
    png = sys.argv[2] if len(sys.argv) > 2 else None
    rows = []
    for ogg in sorted(glob.glob(os.path.join(d, "*_*.ogg"))):
        name = os.path.basename(ogg)[:-4]
        I, lra, tp = ebur(ogg)
        x, sr = pcm(ogg)
        mud, hi = bands(x, sr)
        seam = abs(float(x[-1]) - float(x[0]))
        rows.append((name, I, lra, tp, mud, hi, seam, os.path.getsize(ogg) // 1024))
        if png and (name.endswith("_full") or name.startswith("song_")):
            os.makedirs(png, exist_ok=True)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", ogg, "-lavfi",
                            "showspectrumpic=s=1000x400:legend=1:scale=log:fscale=lin", os.path.join(png, name + ".png")])
    print(f"{'stem':16} {'LUFS':>6} {'LRA':>5} {'TPk':>6} {'mud%':>5} {'hi%':>5} {'seam':>6} {'KB':>5}")
    for r in rows:
        print(f"{r[0]:16} {r[1]:6.1f} {r[2]:5.1f} {r[3]:6.1f} {100*r[4]:5.1f} {100*r[5]:5.2f} {r[6]:6.3f} {r[7]:5d}")
    print("total KB", sum(r[7] for r in rows))


if __name__ == "__main__":
    main()
