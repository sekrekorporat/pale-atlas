#!/usr/bin/env python3
"""Make character textures VRAM-compressed with mipmaps (Godot's glTF import leaves them lossless without mipmaps
until someone opens the editor). Run after the first `godot --import` has created the .import files, then import again.
Usage: fix_imports.py <dir> [<dir> ...]"""
import glob, os, re, sys

changed = 0
for d in sys.argv[1:]:
    for p in glob.glob(os.path.join(d, "**", "*.jpg.import"), recursive=True) + glob.glob(os.path.join(d, "**", "*.png.import"), recursive=True):
        s = open(p).read()
        n = s
        n = re.sub(r"compress/mode=\d", "compress/mode=2", n)
        n = re.sub(r"mipmaps/generate=\w+", "mipmaps/generate=true", n)
        if "_normal." in os.path.basename(p):
            n = re.sub(r"compress/normal_map=\d", "compress/normal_map=1", n)
        n = re.sub(r"detect_3d/compress_to=\d", "detect_3d/compress_to=0", n)
        if n != s:
            open(p, "w").write(n)
            changed += 1
print("fix_imports:", changed, "files changed")
