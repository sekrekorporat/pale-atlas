#!/usr/bin/env python3
"""Pixel checks for the wayfinding look frames (spec 13, PARALLEL A acceptance).
usage: python3 game/dev/look_wayfinder_measure.py <dir with wf_edge.png wf_front.png wf_map.png>
ember pixel = R > 200, 120 < G < 195, B < 120 (8-bit). Crops are WxH+X+Y on the 1280x720 frame."""
import sys
from PIL import Image
import numpy as np

def load(p):
    return np.asarray(Image.open(p).convert("RGB")).astype(np.int32)

def crop(a, spec):
    wh, x, y = spec.split("+")
    w, h = wh.split("x")
    x, y, w, h = int(x), int(y), int(w), int(h)
    return a[y:y + h, x:x + w]

def ember(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return int(((r > 200) & (g > 120) & (g < 195) & (b < 120)).sum())

def luma(a):
    f = a / 255.0
    return float((0.2126 * f[..., 0] + 0.7152 * f[..., 1] + 0.0722 * f[..., 2]).mean())

d = sys.argv[1] if len(sys.argv) > 1 else "/tmp/look_wayfinder"
rows = []
ok_all = True
def row(name, val, ok, need):
    global ok_all
    ok_all = ok_all and ok
    rows.append("%s %-46s %s  (need %s)" % ("ok  " if ok else "FAIL", name, val, need))

import os
def frame(n):
    p = "%s/%s.png" % (d, n)
    if os.path.exists(p):
        return load(p)
    row("%s.png" % n, "MISSING", False, "the frame")
    return None
front = frame("wf_front")
edge = frame("wf_edge")
mp = frame("wf_map")
if front is not None:
    v = ember(crop(front, "560x200+360+40")); row("wf_front ember px in 560x200+360+40", v, v >= 150, ">= 150")
    v = ember(crop(front, "400x30+440+10")); row("wf_front ember px in 400x30+440+10 (compass)", v, v >= 40, ">= 40")
if edge is not None:
    v = ember(crop(edge, "120x720+0+0")); row("wf_edge ember px in 120x720+0+0", v, v >= 60, ">= 60")
if mp is not None:
    v = luma(mp); row("wf_map mean luma", "%.3f" % v, v >= 0.80, ">= 0.80")
    v = ember(mp); row("wf_map ember px", v, v >= 60, ">= 60")
print("\n".join(rows))
print("ALL OK" if ok_all else "SOME FAIL")
