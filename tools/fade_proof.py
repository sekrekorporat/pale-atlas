#!/usr/bin/env python3
"""art12 (spec 12 P2): pixel proof of the camera fade. Reads fp_<subject>_0.png / _8.png + fp_rects.json written by
`tools/assets/look.sh <dir> fade` (dev/look_fade.gd), prints the mean absolute luma difference (0..1, Rec.709) inside
each subject's screen rectangle (the bounding box of the pixels the subject covers: fade 0 vs the subject hidden, when
fp_<subject>_hidden.png exists; else the projected AABB from fp_rects.json) and writes a side-by-side sheet (rows = subjects, fade 0 | fade 0.8, rectangle drawn).
Acceptance: every subject >= 0.08.   usage: python3 tools/fade_proof.py <dir> <out.png>"""
import json, sys
from PIL import Image, ImageDraw, ImageChops

d, out = sys.argv[1], sys.argv[2]
rects = json.load(open(f"{d}/fp_rects.json"))
rows, ok = [], True
for name, r in rects.items():
    a = Image.open(f"{d}/fp_{name}_0.png").convert("RGB")
    b = Image.open(f"{d}/fp_{name}_8.png").convert("RGB")
    x0, y0, x1, y1 = r
    try:
        hid = Image.open(f"{d}/fp_{name}_hidden.png").convert("RGB")
        cover = ImageChops.difference(a.convert("L"), hid.convert("L")).point(lambda v: 1 if v > 12 else 0)
        # robust box: columns/rows holding >= 5 % of the busiest column/row (shadow-edge flicker and single pixels
        # elsewhere do not stretch it)
        w0, h0 = cover.size
        px = cover.load()
        cols = [sum(px[x, y] for y in range(0, h0, 2)) for x in range(w0)]
        rws = [sum(px[x, y] for x in range(0, w0, 2)) for y in range(h0)]
        if max(cols) > 0:
            cx = [i for i, c in enumerate(cols) if c >= 0.05 * max(cols)]
            ry = [i for i, c in enumerate(rws) if c >= 0.05 * max(rws)]
            x0, x1, y0, y1 = cx[0], cx[-1] + 1, ry[0], ry[-1] + 1
            r = [x0, y0, x1, y1]
    except FileNotFoundError:
        pass
    la = a.crop((x0, y0, x1, y1)).convert("L")  # PIL L = Rec.601 luma; fine for a difference
    lb = b.crop((x0, y0, x1, y1)).convert("L")
    diff = ImageChops.difference(la, lb)
    px = list(diff.tobytes())
    mad = sum(px) / max(len(px), 1) / 255.0
    good = mad >= 0.08
    ok &= good
    print(f"{name}: rect {r} ({x1-x0}x{y1-y0} px) mean |dLuma| {mad:.3f} {'PASS' if good else 'FAIL'} (>= 0.08)")
    w, h = a.size
    row = Image.new("RGB", (w * 2 + 10, h + 40), (20, 20, 20))
    for k, im in enumerate((a, b)):
        im = im.copy()
        dr = ImageDraw.Draw(im)
        dr.rectangle((x0, y0, x1 - 1, y1 - 1), outline=(255, 40, 40), width=3)
        row.paste(im, (k * (w + 10), 40))
    dr = ImageDraw.Draw(row)
    dr.text((10, 10), f"{name}: CamFade 0 (left) vs 0.8 (right), same camera; mean |dLuma| in red box = {mad:.3f} ({'PASS' if good else 'FAIL'} >= 0.08)", fill=(255, 255, 255))
    rows.append(row)
sheet = Image.new("RGB", (rows[0].width, sum(r.height for r in rows)), (0, 0, 0))
y = 0
for r in rows:
    sheet.paste(r, (0, y)); y += r.height
sheet = sheet.resize((sheet.width // 2, sheet.height // 2))
sheet.save(out)
print("ALL PASS" if ok else "SOME FAIL")
