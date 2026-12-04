#!/usr/bin/env python3
"""Fetch the CC0 Poly Haven sets used by the world kit (raw files stay outside git).
Usage: fetch_world.py [dest=/work/pale-atlas-assets-src/polyhaven]"""
import json, os, sys, urllib.request
DEST = sys.argv[1] if len(sys.argv) > 1 else "/work/pale-atlas-assets-src/polyhaven"
TEX = ["worn_plaster_wall", "white_plaster_rough_01", "dark_wooden_planks", "weathered_brown_planks", "roof_slates_02",
       "thatch_roof_angled", "medieval_blocks_02", "rustic_stone_wall", "cobblestone_floor_08", "cobblestone_05",
       "leafy_grass", "sparse_grass", "stony_dirt_path", "bark_brown_02", "rough_linen", "clay_roof_tiles_02"]
HDRI = ["kloofendal_overcast_puresky", "overcast_soil_puresky"]
def get(url, path):
    if os.path.exists(path) and os.path.getsize(path) > 1000:
        return
    req = urllib.request.Request(url, headers={"User-Agent": "pale-atlas-dev"})
    with urllib.request.urlopen(req, timeout=120) as r, open(path + ".part", "wb") as f:
        f.write(r.read())
    os.rename(path + ".part", path)
def files(aid):
    req = urllib.request.Request("https://api.polyhaven.com/files/" + aid, headers={"User-Agent": "pale-atlas-dev"})
    return json.load(urllib.request.urlopen(req, timeout=60))
os.makedirs(DEST, exist_ok=True)
for t in TEX:
    try:
        f = files(t)
        d = os.path.join(DEST, t); os.makedirs(d, exist_ok=True)
        for key, out in (("Diffuse", "albedo"), ("nor_gl", "normal"), ("Rough", "rough")):
            if key in f:
                get(f[key]["1k"]["jpg"]["url"], os.path.join(d, out + ".jpg"))
        print("ok", t, sorted(os.listdir(d)), flush=True)
    except Exception as e:
        print("FAIL", t, e, flush=True)
for h in HDRI:
    try:
        f = files(h)
        d = os.path.join(DEST, h); os.makedirs(d, exist_ok=True)
        if "tonemapped" in f:
            get(f["tonemapped"]["url"], os.path.join(d, "tonemapped.jpg"))
        get(f["hdri"]["1k"]["hdr"]["url"], os.path.join(d, "sky_1k.hdr"))
        print("ok", h, sorted(os.listdir(d)), flush=True)
    except Exception as e:
        print("FAIL", h, e, flush=True)
print("DONE")
