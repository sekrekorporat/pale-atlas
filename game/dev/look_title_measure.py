#!/usr/bin/env python3
"""Acceptance numbers of spec 12 PARALLEL A (title at dusk) on one 1280x720 title frame (native or web shot).

usage: python3 game/dev/look_title_measure.py <png> [--flame X,Y] [--json]
Crops are WxH+X+Y as in the spec. Luma = Rec.709 on sRGB values 0..1 (the same simple mean the LEAD uses).
  sky        300x150+950+30   luma 0.40-0.50
  grass      300x100+950+560  HSL saturation <= 0.13, luma 0.34-0.44
  stone      110x200+705+290  luma >= 0.40, mean R - B >= 0.05
  ring       30 px ring round the flame (r 22..52 px from its centre) >= sky + 0.08
  title box  470x70+115+185   <= 0.62, its surround (20 px frame round the box) >= 0.80
  paper      380x720+0+0      >= 0.80
  sky gap    px of sky between the lantern's right edge and the crown's left edge on the lantern's row (>= 60)
"""
import json
import sys

import numpy as np
from PIL import Image


def crop(a, spec):
    wh, x, y = spec.split("+")
    w, h = wh.split("x")
    x, y, w, h = int(x), int(y), int(w), int(h)
    return a[y:y + h, x:x + w]


def luma(c):
    return float((0.2126 * c[..., 0] + 0.7152 * c[..., 1] + 0.0722 * c[..., 2]).mean())


def hsl_sat(c):
    mx = c.max(axis=-1)
    mn = c.min(axis=-1)
    l = (mx + mn) / 2
    d = mx - mn
    den = 1 - np.abs(2 * l - 1)
    s = np.where(den > 1e-6, d / np.maximum(den, 1e-6), 0.0)
    return float(s.mean())


def find_flame(a):
    """Brightest warm blob in the lantern area (x 650-870, y 100-260): centre of pixels within 3 % of the max luma."""
    reg = a[100:260, 650:870]
    lu = 0.2126 * reg[..., 0] + 0.7152 * reg[..., 1] + 0.0722 * reg[..., 2]
    warm = reg[..., 0] - reg[..., 2]
    score = lu + 0.3 * warm
    thr = score.max() - 0.03
    ys, xs = np.nonzero(score >= thr)
    return int(xs.mean()) + 650, int(ys.mean()) + 100


def ring(a, cx, cy, r0=22, r1=52):
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.hypot(xx - cx, yy - cy)
    m = (d >= r0) & (d < r1)
    c = a[m]
    return float((0.2126 * c[:, 0] + 0.7152 * c[:, 1] + 0.0722 * c[:, 2]).mean())


def sky_gap(a, cy, x0=780, x1=1000):
    """On rows cy-25..cy+5: from the lantern's cage (first dark col right of x0... ) scan right for the widest run of
    sky-like pixels (low saturation, luma within 0.10 of the sky crop's) before the crown starts (a saturated/dark
    run). Returns the median over the rows of the gap in px."""
    sky = luma(crop(a, "300x150+950+30"))
    gaps = []
    for y in range(max(0, cy - 25), min(a.shape[0], cy + 6), 3):
        row = a[y, x0:x1]
        lu = 0.2126 * row[:, 0] + 0.7152 * row[:, 1] + 0.0722 * row[:, 2]
        sat = row.max(axis=-1) - row.min(axis=-1)
        skyish = (np.abs(lu - sky) < 0.12) & (sat < 0.10)
        best = run = 0
        for v in skyish:
            run = run + 1 if v else 0
            best = max(best, run)
        gaps.append(best)
    return int(np.median(gaps)) if gaps else 0


def main():
    path = sys.argv[1]
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float64) / 255.0
    flame = None
    if "--flame" in sys.argv:
        fx, fy = sys.argv[sys.argv.index("--flame") + 1].split(",")
        flame = (int(fx), int(fy))
    else:
        flame = find_flame(a)
    r = {}
    sky = crop(a, "300x150+950+30")
    r["sky_luma"] = luma(sky)
    g = crop(a, "300x100+950+560")
    r["grass_luma"] = luma(g)
    r["grass_sat"] = hsl_sat(g)
    s = crop(a, "110x200+705+290")
    r["stone_luma"] = luma(s)
    r["stone_r_minus_b"] = float((s[..., 0] - s[..., 2]).mean())
    r["lantern_luma"] = luma(crop(a, "80x70+720+170"))
    r["flame_xy"] = list(flame)
    r["ring_luma"] = ring(a, *flame)
    r["ring_minus_sky"] = r["ring_luma"] - r["sky_luma"]
    tb = crop(a, "470x70+115+185")
    r["title_box_luma"] = luma(tb)
    big = crop(a, "510x110+95+165")
    n_big = big.shape[0] * big.shape[1]
    n_tb = tb.shape[0] * tb.shape[1]
    big_l = luma(big) * n_big
    r["title_surround_luma"] = (big_l - r["title_box_luma"] * n_tb) / (n_big - n_tb)
    r["paper_luma"] = luma(crop(a, "380x720+0+0"))
    r["sky_gap_px"] = sky_gap(a, flame[1])
    checks = {
        "sky 0.40-0.50": 0.40 <= r["sky_luma"] <= 0.50,
        "grass sat <= 0.13": r["grass_sat"] <= 0.13,
        "grass luma 0.34-0.44": 0.34 <= r["grass_luma"] <= 0.44,
        "stone >= 0.40": r["stone_luma"] >= 0.40,
        "stone R-B >= 0.05": r["stone_r_minus_b"] >= 0.05,
        "ring >= sky + 0.08": r["ring_minus_sky"] >= 0.08,
        "title box <= 0.62": r["title_box_luma"] <= 0.62,
        "title surround >= 0.80": r["title_surround_luma"] >= 0.80,
        "paper >= 0.80": r["paper_luma"] >= 0.80,
        "sky gap >= 60 px": r["sky_gap_px"] >= 60,
    }
    if "--json" in sys.argv:
        print(json.dumps({"values": r, "checks": checks}, indent=1))
        return
    for k, v in r.items():
        print(f"{k:22s} {v if isinstance(v, list) else round(v, 3)}")
    for k, ok in checks.items():
        print(("PASS " if ok else "MISS ") + k)


if __name__ == "__main__":
    main()
