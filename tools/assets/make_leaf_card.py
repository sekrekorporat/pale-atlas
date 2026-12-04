#!/usr/bin/env python3
"""Our own leaf-cluster card for tree crowns and bushes (par-hub, 4 Dec): broad leaves packed into one solid clump
with a scalloped edge and almost no stray leaves, so a crown reads as soft masses instead of pixel dither when the
card is small on screen. Writes game/assets/world/tex/leaf_card.webp (RGBA).   usage: make_leaf_card.py [out.webp]"""
import math, os, random, sys
from PIL import Image, ImageDraw

def leaf_card(S=512, seed=11):
    random.seed(seed)
    card = Image.new("RGBA", (S, S), (74, 92, 52, 0))
    d = ImageDraw.Draw(card)
    # dark heart of the clump, so the middle never shows holes
    for k in range(28):
        a = random.uniform(0, math.tau); r = random.uniform(0, 0.17) * S; rr = random.uniform(0.11, 0.17) * S
        x = S / 2 + math.cos(a) * r; y = S / 2 + math.sin(a) * r
        d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=(46, 62, 34, 255))
    n = 250
    for i in range(n):
        t = i / n  # darker leaves first (behind), lighter on top
        a = random.uniform(0, math.tau)
        r = min(abs(random.gauss(0, 0.19)), 0.36) * S
        x = S / 2 + math.cos(a) * r; y = S / 2 + math.sin(a) * r * 0.94
        ln = random.uniform(30, 52); wd = ln * random.uniform(0.5, 0.66)
        # leaves near the rim point outward (scalloped edge), inner ones any way
        rot = math.degrees(-a) + random.uniform(-40, 40) if r > 0.2 * S else random.uniform(0, 360)
        g = int(74 + 66 * t + random.uniform(-12, 12))
        col = (int(g * 0.7), g, int(g * 0.46), 255)
        lf = Image.new("RGBA", (128, 128), (col[0], col[1], col[2], 0)); d2 = ImageDraw.Draw(lf)
        pts = []
        for k in range(24):  # pointed oval
            u = k / 24 * math.tau
            px = math.cos(u) * ln; py = math.sin(u) * wd * (0.55 + 0.45 * (1 - abs(math.cos(u))) ** 0.6)
            pts.append((64 + px, 64 + py))
        d2.polygon(pts, fill=col)
        dark = (int(col[0] * 0.78), int(col[1] * 0.78), int(col[2] * 0.78), 255)
        d2.line([64 - ln * 0.9, 64, 64 + ln * 0.9, 64], fill=dark, width=2)
        lf = lf.rotate(rot, resample=Image.BICUBIC)
        card.alpha_composite(lf, (int(x) - 64, int(y) - 64))
    return card

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets", "world", "tex", "leaf_card.webp")
    leaf_card().save(out, "WEBP", quality=92, method=4, exact=True)
    print(out, os.path.getsize(out) // 1024, "kB")
