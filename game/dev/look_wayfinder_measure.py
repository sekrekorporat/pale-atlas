#!/usr/bin/env python3
"""Pixel checks for the HUD look frames (spec 14, PARALLEL A acceptance).
usage: python3 game/dev/look_wayfinder_measure.py <dir with hud_*.png from look_wayfinder.sh>
ember pixel = R > 200, 120 < G < 195, B < 120 (8-bit). Crops are WxH+X+Y on the 1280x720 frame.
HUD pixels in the round-13 crops = pixels that change by > 40 in any channel between hud_<view>.png and
hud_<view>_nohud.png (the same view one tick later with every HUD layer hidden), after a 5x5 opening (foliage wind),
with the toast plate (a new element at (24, 20) that may reach into the old compass crop) counted apart."""
import os
import sys
from PIL import Image
import numpy as np

MINIMAP = "170x170+1090+530"
COMPASS = "400x30+440+10"    # round 13 compass strip
QUESTBOX = "334x60+930+16"   # round 13 quest box
BAR_ROW = "600x8+340+46"     # boss bar row (fill + lag + back plate)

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

def _shift_all(m, k, op):
    o = m.copy()
    for dy in range(-k, k + 1):
        for dx in range(-k, k + 1):
            s = np.roll(np.roll(m, dy, 0), dx, 1)
            o = (o & s) if op == "and" else (o | s)
    return o

def hud_mask(a, b):
    """Pixels the HUD changed: > 40 in any channel, then a 5x5 opening (wind in the foliage moves single pixels
    between the two frames; a HUD plate or glyph is solid)."""
    m = np.abs(a - b).max(axis=2) > 40
    return _shift_all(_shift_all(m, 2, "and"), 2, "or")

def toast_rect(view):
    """The toast plate's rect from look_wayfinder.log (x0, y0, x1, y1) or None."""
    for lp in ("%s/look_wayfinder.log" % d,):
        if not os.path.exists(lp):
            continue
        for line in open(lp, errors="replace"):
            if line.startswith("look_wayfinder %s:" % view) and "toast_rect " in line:
                v = line.rsplit("toast_rect ", 1)[1].strip()
                if v != "none":
                    return tuple(int(t) for t in v.split(","))
    return None

def changed(mask, spec, skip=None):
    wh, x, y = spec.split("+")
    w, h = wh.split("x")
    x, y, w, h = int(x), int(y), int(w), int(h)
    m = mask.copy()
    if skip:
        m[skip[1]:skip[3], skip[0]:skip[2]] = False
    return int(m[y:y + h, x:x + w].sum())

def bar_width(a, y):
    """Ash (fill, full or 55 % while guarded) and ember (lag) columns on the bar's middle row, from x 340 to 940.
    Back plate ~ (48,49,52); guarded fill ~ (149,147,143); fill ~ (232,228,218)."""
    row = a[y, 340:940]
    r, g, b = row[:, 0], row[:, 1], row[:, 2]
    ash = (r > 110) & (g > 105) & (b > 100) & (np.abs(r - b) < 45)
    emb = (r > 200) & (g > 110) & (g < 195) & (b < 120)
    def run(mask):
        idx = np.nonzero(mask)[0]
        return (int(idx.min()) + 340, int(idx.max()) + 340, int(mask.sum())) if idx.size else (0, 0, 0)
    return run(ash), run(emb)

d = sys.argv[1] if len(sys.argv) > 1 else "/tmp/look_wayfinder"
rows = []
ok_all = True
def row(name, val, ok, need):
    global ok_all
    ok_all = ok_all and ok
    rows.append("%s %-52s %s  (need %s)" % ("ok  " if ok else "FAIL", name, val, need))

def frame(n, need=True):
    p = "%s/%s.png" % (d, n)
    if os.path.exists(p):
        return load(p)
    if need:
        row("%s.png" % n, "MISSING", False, "the frame")
    return None

for v in ("hud_hub", "hud_downs", "hud_belfry", "hud_boss"):
    a = frame(v)
    if a is None:
        continue
    m = crop(a, MINIMAP)
    lu = luma(m)
    if v == "hud_boss":
        row("%s minimap mean luma (paper 12 %% darker)" % v, "%.3f" % lu, 0.55 <= lu <= 0.85, "0.55-0.85")
    else:
        row("%s minimap mean luma" % v, "%.3f" % lu, 0.70 <= lu <= 0.90, "0.70-0.90")
    if v != "hud_boss":
        e = ember(m)
        row("%s minimap ember px" % v, e, e >= 60, ">= 60")
    n = frame(v + "_nohud", need=False)
    if n is not None:
        hm = hud_mask(a, n)
        tr = toast_rect(v)
        for nm, spec in (("compass", COMPASS), ("quest-box", QUESTBOX)):
            c_all = changed(hm, spec)
            c = changed(hm, spec, tr)
            extra = "" if tr is None else "  [incl. the toast plate %s: %d]" % (tr, c_all)
            row("%s HUD px in the old %s crop %s (toast excl.)" % (v, nm, spec), "%d%s" % (c, extra), c == 0, "0")

boss = frame("hud_boss")
if boss is not None:
    (a0, a1, an), (e0, e1, en) = bar_width(boss, 50)
    full = 520
    row("hud_boss bar fill (ash) x %d-%d" % (a0, a1), "%d px = %.0f %%" % (an, 100.0 * an / full), 330 <= an <= 400, "~364 px = 70 % of 520")
    row("hud_boss bar ember lag x %d-%d" % (e0, e1), "%d px" % en, en >= 8, ">= 8 px while the lag drains")
    rows.append("     bar maths: 520 px at 100 % hp, 260 px at 50 % (BossBar.BAR.x * frac); the frame is at 70 % after a hit from 80 %")

mp = frame("hud_map_quests")
if mp is not None:
    lu = luma(mp)
    row("hud_map_quests mean luma", "%.3f" % lu, lu >= 0.75, ">= 0.75")
mp = frame("hud_map", need=False)
if mp is not None:
    e = ember(mp)
    row("hud_map ember px (goal cross + you)", e, e >= 60, ">= 60")
print("\n".join(rows))
print("ALL OK" if ok_all else "SOME FAIL")
