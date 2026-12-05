#!/usr/bin/env python3
# art15a (round 15 A1): crown numbers on the look_world crown close-ups.
# usage: python3 game/dev/look_crown_measure.py <look.sh world out_dir>  [OVDIR=<dir> also writes ov_<name>.jpg mask overlays]
"""Reads <dir>/wd_crowns.json + wd_crown_*.png. Per crown: box = the leaf-pixel component nearest the frame centre
(central 60 % of its columns, rows down to where it is >= 25 % of its widest). Reports, on the box crop:
  all   : thirds luma (top/mid/bot), top/bot ratio, sd
  crown : same over leaf pixels only (pixels away from the sky colour)
  edges : straight edges >= 40 px (Canny + probabilistic Hough) inside the leaf mask's outline
"""
import json, sys, os
import numpy as np
from PIL import Image
import cv2

d = sys.argv[1]
boxes = json.load(open(os.path.join(d, "wd_crowns.json")))


def luma(a):
    return 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]


for name, b in sorted(boxes.items()):
    p = os.path.join(d, "wd_%s.png" % name)
    if not os.path.exists(p):
        print(name, "missing", p); continue
    img = np.asarray(Image.open(p).convert("RGB")).astype(np.float32) / 255.0
    H, W = img.shape[:2]
    # leaf pixels: green over blue, not darker-red (bark), away from the sky colour; the crown = the connected
    # component (after a 15 px closing) nearest the frame centre; box = its rows where it is >= 25 % of its widest
    sky = np.median(img[:6].reshape(-1, 3), axis=0)
    full = ((img[..., 1] - img[..., 2]) > 0.03) & ((img[..., 1] - img[..., 0]) > 0.015) & (np.abs(img - sky).sum(axis=2) > 0.1)
    Lf = luma(img)
    dark = (Lf < 0.32) & (img[..., 1] >= img[..., 0]) & (img[..., 1] >= img[..., 2])  # deep-shade leaves
    full = full | dark
    full[H - 60:] = False  # HUD strip / ground
    cl = cv2.morphologyEx(full.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((15, 15), np.uint8))
    n, lab, st, cen = cv2.connectedComponentsWithStats(cl)
    best, bd = 0, 1e9
    for i in range(1, n):
        if st[i, 4] < 2000: continue
        dd = np.hypot(cen[i][0] - W / 2, cen[i][1] - H / 2)
        if dd < bd: best, bd = i, dd
    comp = lab == best
    wid = comp.sum(axis=1)
    rows = np.where(wid >= 0.25 * wid.max())[0]
    cols = np.where(comp.any(axis=0))[0]
    x0, x1, y0, y1 = int(cols.min()), int(cols.max()) + 1, int(np.where(wid > 0)[0].min()), int(rows.max()) + 1
    # central 60 % of the columns only: a neighbouring crown that touches on screen stays out of the numbers
    bw = x1 - x0; x0, x1 = x0 + int(0.2 * bw), x1 - int(0.2 * bw)
    wid2 = comp[:, x0:x1].sum(axis=1); rr = np.where(wid2 >= 0.25 * wid2.max())[0]
    y0, y1 = int(np.where(wid2 > 0)[0].min()), int(rr.max()) + 1
    crop = img[y0:y1, x0:x1]
    L = luma(crop)
    mask = (comp & full)[y0:y1, x0:x1]
    ov = (img * 255).astype(np.uint8).copy(); ov[comp & full] = (ov[comp & full] * 0.5 + np.array([255, 0, 255]) * 0.5).astype(np.uint8)
    cv2.rectangle(ov, (x0, y0), (x1, y1), (255, 255, 0), 2)
    Image.fromarray(ov).resize((W // 2, H // 2)).save(os.path.join(os.environ.get("OVDIR", "/tmp"), "ov_%s.jpg" % name))
    t = L.shape[0] // 3
    def thirds(Lm, m=None):
        out = []
        for a, bb in ((0, t), (t, 2 * t), (2 * t, L.shape[0])):
            seg = Lm[a:bb]
            if m is not None:
                mm = m[a:bb]
                out.append(float(seg[mm].mean()) if mm.sum() > 20 else float("nan"))
            else:
                out.append(float(seg.mean()))
        return out
    ta = thirds(L)
    tc = thirds(L, mask)
    sd_all = float(L.std())
    sd_c = float(L[mask].std()) if mask.sum() > 20 else float("nan")
    # straight edges along the leaf mask outline
    m8 = (mask * 255).astype(np.uint8)
    edges = cv2.Canny(m8, 50, 150)
    lines = cv2.HoughLinesP(edges, 1, np.pi / 180, threshold=30, minLineLength=40, maxLineGap=2)
    nl = 0 if lines is None else len(lines.reshape(-1, 4))
    longest = 0.0
    if lines is not None:
        for l in lines.reshape(-1, 4):
            longest = max(longest, float(np.hypot(l[2] - l[0], l[3] - l[1])))
    print("%s box=%d,%d,%d,%d dist=%.1fm sky=%.3f cover=%.2f" % (name, x0, y0, x1 - x0, y1 - y0, b[4] if len(b) > 4 else -1, float(luma(sky[None])[0]), float(mask.mean())))
    print("  all   thirds %.3f/%.3f/%.3f  top/bot %.3f  sd %.3f" % (ta[0], ta[1], ta[2], ta[0] / ta[2], sd_all))
    print("  crown thirds %.3f/%.3f/%.3f  top/bot %.3f  sd %.3f" % (tc[0], tc[1], tc[2], tc[0] / tc[2], sd_c))
    print("  straight mask edges >=40px: %d (longest %.0f px)" % (nl, longest))
