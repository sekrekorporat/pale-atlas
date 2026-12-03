#!/usr/bin/env python3
"""Own tileable detail textures for generated clothes (no external source, nothing to credit).
usage: make_details.py <out_dir>   -> detail_weave_{albedo,normal}.png, detail_leather_{albedo,normal}.png (512 px)
They are tiled over the body UVs with KHR_texture_transform (see "detail" in the character recipes)."""
import os, subprocess, sys, tempfile
import numpy as np

S = 512
rng = np.random.default_rng(7)


def band_noise(lo, hi, seed):
    """Tileable noise: white noise band-passed in the frequency domain."""
    r = np.random.default_rng(seed).standard_normal((S, S))
    f = np.fft.fft2(r)
    ky = np.fft.fftfreq(S)[:, None] * S; kx = np.fft.fftfreq(S)[None, :] * S
    k = np.sqrt(kx * kx + ky * ky)
    f *= (k >= lo) & (k <= hi)
    n = np.real(np.fft.ifft2(f))
    return n / (np.abs(n).max() + 1e-9)


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    n = np.dstack([-dx, dy, np.ones_like(h)])     # image y runs down, glTF normal maps are +Y up
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return ((n * 0.5 + 0.5) * 255).round().astype(np.uint8)


def save(arr, path):
    with tempfile.NamedTemporaryFile(suffix=".ppm" if arr.ndim == 3 else ".pgm", delete=False) as f:
        if arr.ndim == 3:
            f.write(b"P6\n%d %d\n255\n" % (S, S))
        else:
            f.write(b"P5\n%d %d\n255\n" % (S, S))
        f.write(arr.tobytes())
    subprocess.run(["convert", f.name, "-strip", "-define", "png:exclude-chunks=date,time", path], check=True)   # no timestamps: same bytes every run
    os.unlink(f.name)


def weave():
    n = 32                                           # threads per tile, each way
    v, u = np.mgrid[0:S, 0:S] / S
    fu, fv = (u * n) % 1.0, (v * n) % 1.0
    # 2/1 twill: the warp goes over two wefts, shifted one thread per row -> diagonal rib like worn wool
    over = ((np.floor(u * n) + np.floor(v * n)) % 3) < 2
    a, b = np.sin(np.pi * fu), np.sin(np.pi * fv)
    h = np.where(over, a ** 0.6 * (0.75 + 0.25 * b), 0.8 * b ** 0.6 * (0.75 + 0.25 * a))
    h = h + 0.10 * band_noise(60, 200, 1)            # fibres
    slub = band_noise(2, 9, 2)                       # uneven yarn / wear, low frequency
    alb = 0.90 + 0.10 * (h - h.mean()) / (h.std() * 3) + 0.06 * slub
    return np.clip(alb, 0, 1), normal_from_height(h + 0.5 * slub, 2.2)


def leather():
    g = np.abs(band_noise(10, 40, 3))                # creases
    h = 1.0 - g ** 0.6 + 0.25 * band_noise(40, 160, 4) + 0.5 * band_noise(2, 6, 5)
    alb = 0.90 + 0.07 * band_noise(2, 8, 6) - 0.10 * (g < 0.06)
    return np.clip(alb, 0, 1), normal_from_height(h, 3.0)


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for name, fn in (("weave", weave), ("leather", leather)):
        alb, nrm = fn()
        save((alb * 255).round().astype(np.uint8), os.path.join(out, f"detail_{name}_albedo.png"))
        save(nrm, os.path.join(out, f"detail_{name}_normal.png"))
        print("detail", name, "albedo mean %.3f" % alb.mean())


if __name__ == "__main__":
    main()
