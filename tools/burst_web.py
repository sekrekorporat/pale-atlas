#!/usr/bin/env python3
"""Capture CONSECUTIVE rendered frames of the web build around one input (a dodge, a swing).
Why: a Playwright screenshot takes 2-5 s on SwiftShader, which is longer than a dodge and its afterimages last, so
shot_web.py cannot catch them. This hooks requestAnimationFrame and copies the canvas right after each frame the
game renders (about 0.13 s of game time apart at ~2 fps), so short effects are visible frame by frame.
Usage: burst_web.py <url> <out_dir> [action] [frames]
  action: dodge (default; runs forward, then Shift), light (J), heavy (K), jump (Space)
Saves <out_dir>/<action>_00.jpg ... and <action>_sheet.jpg when ImageMagick is there."""
import base64, os, subprocess, sys, time
from playwright.sync_api import sync_playwright

url, out = sys.argv[1], sys.argv[2]
action = sys.argv[3] if len(sys.argv) > 3 else "dodge"
frames = int(sys.argv[4]) if len(sys.argv) > 4 else 8
KEYS = {"dodge": "Shift", "light": "j", "heavy": "k", "jump": "Space"}
os.makedirs(out, exist_ok=True)
HOOK = """() => {
  const c = document.querySelector('canvas');
  window.__frames = []; window.__cap = 0;
  const raf = window.requestAnimationFrame.bind(window);
  window.requestAnimationFrame = cb => raf(t => {
    cb(t);
    if (window.__cap > 0) { window.__frames.push(c.toDataURL('image/jpeg', 0.9)); window.__cap--; }
  });
}"""
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=os.environ.get("CHROMIUM"), headless=True,
                          args=["--no-sandbox", "--disable-dev-shm-usage", "--use-gl=angle",
                                "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
    pg = b.new_page(viewport={"width": 1280, "height": 720})
    pg.set_default_timeout(120000)
    logs = []
    pg.on("console", lambda m: logs.append(m.text))
    pg.goto(url, wait_until="load", timeout=120000)
    t0 = time.time()
    while time.time() - t0 < 120 and not any("Godot Engine v" in l for l in logs):
        pg.wait_for_timeout(1000)
    pg.wait_for_timeout(6000)
    pg.screenshot(path=f"{out}/{action}_before.png")  # returns once the first real frame is out
    pg.evaluate(HOOK)
    pg.mouse.click(640, 360)
    pg.wait_for_timeout(1500)
    if action == "dodge":
        pg.keyboard.down("w")
        pg.wait_for_timeout(2500)
    pg.evaluate(f"() => {{ window.__cap = {frames}; }}")
    pg.keyboard.down(KEYS[action])
    pg.wait_for_timeout(700)
    pg.keyboard.up(KEYS[action])
    t1 = time.time()
    while time.time() - t1 < 60 and pg.evaluate("() => window.__cap") > 0:
        pg.wait_for_timeout(500)
    if action == "dodge":
        pg.keyboard.up("w")
    got = pg.evaluate("() => window.__frames")
    names = []
    for i, d in enumerate(got):
        name = f"{out}/{action}_{i:02d}.jpg"
        open(name, "wb").write(base64.b64decode(d.split(",", 1)[1]))
        names.append(name)
    print("frames:", len(got), "in", round(time.time() - t1, 1), "s")
    b.close()
if names:
    try:
        subprocess.run(["montage", *names, "-tile", "4x", "-geometry", "640x360+2+2", f"{out}/{action}_sheet.jpg"],
                       check=True)
    except Exception as e:
        print("no sheet:", e)
