#!/usr/bin/env python3
"""Does the web build fetch and mount music.pck? Opens the page small (higher frame rate under SwiftShader),
waits for the game's own console line "Music: pack loaded" / "did not load". Usage: pack_proof.py <url> [max_s]"""
import os, sys, time
from playwright.sync_api import sync_playwright
url = sys.argv[1]; max_s = float(sys.argv[2]) if len(sys.argv) > 2 else 420
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=os.environ.get("CHROMIUM"), headless=True,
                          args=["--no-sandbox", "--disable-dev-shm-usage", "--use-gl=angle",
                                "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
    pg = b.new_page(viewport={"width": 320, "height": 180})
    logs = []; reqs = []
    pg.on("console", lambda m: logs.append(f"{m.type}: {m.text}"))
    pg.on("response", lambda r: reqs.append(f"{r.status} {r.url.split('/')[-1][:60]}") if ("music.pck" in r.url or "version.txt" in r.url) else None)
    pg.goto(url, wait_until="load", timeout=120000)
    t0 = time.time(); seen = None
    while time.time() - t0 < max_s:
        seen = next((l for l in logs if "Music:" in l), None)
        if seen: break
        pg.wait_for_timeout(2000)
    print("after s:", round(time.time() - t0, 1), "| engine:", any("Godot Engine v" in l for l in logs), "|", seen)
    print("responses:", reqs)
    for l in logs:
        if "error" in l.lower() or "perf" in l: print(l[:200])
    b.close()
