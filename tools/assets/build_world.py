#!/usr/bin/env python3
"""World kit assets (art05): Poly Haven CC0 sets -> game/assets/world/tex/<name>_ar.webp (albedo, roughness in alpha)
+ <name>_n.webp (OpenGL normal), the overcast sky panorama, our own leaf-card / grass-blade textures, and the
Quaternius CC0 kit models copied as they are. Raw downloads: /work/pale-atlas-assets-src (fetch_world.py).
Writes Godot .import files (lossy WebP, mipmaps, no VRAM formats) so the pck stays small."""
import os, random, shutil, sys, math
from PIL import Image, ImageDraw, ImageFilter
SRC = "/work/pale-atlas-assets-src"
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets", "world")
TEX = os.path.join(ROOT, "tex"); KIT = os.path.join(ROOT, "kit")
os.makedirs(TEX, exist_ok=True); os.makedirs(KIT, exist_ok=True)
# name -> (poly haven id, albedo size, normal size)
SETS = {
    "plaster": ("worn_plaster_wall", 1024, 512), "stone": ("rustic_stone_wall", 1024, 1024),
    "cobble": ("cobblestone_05", 1024, 1024), "slate": ("roof_slates_02", 1024, 1024),
    "thatch": ("thatch_roof_angled", 1024, 512), "beam": ("dark_wooden_planks", 512, 512),
    "planks": ("weathered_brown_planks", 1024, 512), "grass": ("leafy_grass", 1024, 512),
    "dirt": ("stony_dirt_path", 1024, 512), "bark": ("bark_brown_02", 512, 512), "linen": ("rough_linen", 512, 256),
}
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/world/tex/%s"

[params]

compress/mode=1
compress/high_quality=false
compress/lossy_quality=%s
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=%s
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=%s
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""
def save(img, name, q=90, lossy=0.6, mips=True, fix_alpha=False):
    p = os.path.join(TEX, name)
    img.save(p, "WEBP", quality=q, method=4, exact=True)
    if not os.path.exists(p + ".import"):
        open(p + ".import", "w").write(IMPORT % (name, lossy, "true" if mips else "false", "true" if fix_alpha else "false"))
    print(name, img.size, os.path.getsize(p) // 1024, "kB")
for name, (pid, asz, nsz) in SETS.items():
    d = os.path.join(SRC, "polyhaven", pid)
    a = Image.open(os.path.join(d, "albedo.jpg")).convert("RGB").resize((asz, asz), Image.LANCZOS)
    r = Image.open(os.path.join(d, "rough.jpg")).convert("L").resize((asz, asz), Image.LANCZOS)
    a.putalpha(r)
    save(a, name + "_ar.webp")
    n = Image.open(os.path.join(d, "normal.jpg")).convert("RGB").resize((nsz, nsz), Image.LANCZOS)
    save(n, name + "_n.webp", q=92, lossy=0.72)
sky = Image.open(os.path.join(SRC, "polyhaven", "overcast_soil_puresky", "tonemapped.jpg")).convert("RGB").resize((4096, 2048), Image.LANCZOS)
save(sky, "sky_overcast.webp", q=88, lossy=0.85, mips=False)
# --- our own: leaf cluster card (RGBA) and grass tuft card ---
random.seed(7)
S = 512
leaf = Image.new("RGBA", (S, S), (70, 92, 48, 0))
dr = ImageDraw.Draw(leaf)
for i in range(520):
    # leaves gather toward the middle of the card, darker ones first (behind), lighter on top
    t = i / 520.0
    ang = random.uniform(0, math.tau); rad = abs(random.gauss(0, 0.26)) * S
    x = S / 2 + math.cos(ang) * rad; y = S / 2 + math.sin(ang) * rad * 0.9
    ln = random.uniform(16, 30); wd = ln * random.uniform(0.38, 0.55); rot = random.uniform(0, 180)
    g = int(70 + 80 * t + random.uniform(-14, 14)); col = (int(g * 0.62), g, int(g * 0.36), 255)
    lf = Image.new("RGBA", (64, 64), (0, 0, 0, 0)); d2 = ImageDraw.Draw(lf)
    d2.ellipse([32 - ln, 32 - wd / 2, 32 + ln * 0.0 + ln * 0.9, 32 + wd / 2], fill=col)
    d2.line([32 - ln, 32, 32 + ln * 0.9, 32], fill=(int(col[0] * 0.8), int(col[1] * 0.8), int(col[2] * 0.8), 255), width=1)
    lf = lf.rotate(rot, resample=Image.BICUBIC)
    leaf.alpha_composite(lf, (int(x) - 32, int(y) - 32))
save(leaf, "leaf_card.webp", q=92, lossy=0.85, fix_alpha=True)
gr = Image.new("RGBA", (256, 256), (88, 104, 52, 0))
dr = ImageDraw.Draw(gr)
for i in range(46):
    x0 = random.uniform(40, 216); lean = random.uniform(-46, 46); h = random.uniform(120, 245); w = random.uniform(5, 10)
    g = int(random.uniform(95, 150)); top = (int(g * 0.80), g, int(g * 0.42), 255); bot = (int(g * 0.5), int(g * 0.68), int(g * 0.3), 255)
    steps = 14
    for k in range(steps):
        a0 = k / steps; a1 = (k + 1) / steps
        xa = x0 + lean * a0 * a0; xb = x0 + lean * a1 * a1
        ya = 256 - h * a0; yb = 256 - h * a1
        ww = w * (1 - a0) + 1
        c = tuple(int(bot[j] + (top[j] - bot[j]) * a0) for j in range(3)) + (255,)
        dr.polygon([(xa - ww / 2, ya), (xa + ww / 2, ya), (xb + ww / 2 * 0.8, yb), (xb - ww / 2 * 0.8, yb)], fill=c)
save(gr, "grass_card.webp", q=92, lossy=0.85, fix_alpha=True)
for pack, names in (("medieval_village_pack", ["House_1", "House_2", "House_3", "House_4", "Well", "MarketStand_1", "Cart", "Barrel", "Crate", "Fence", "Bench_1", "Hay", "Bell_Tower", "Mill", "Inn", "Blacksmith", "Stable", "MarketStand_2", "Bags", "Bonfire"]),
                    ("nature_pack", ["CommonTree_1", "CommonTree_3", "Bush_1", "Bush_2", "Rock_1", "Rock_4", "Rock_Moss_2"])):
    for n in names:
        shutil.copyfile(os.path.join(SRC, "quaternius_mirror", pack, n + ".glb"), os.path.join(KIT, n.lower() + ".glb"))
print("kit copied")
