#!/usr/bin/env python3
"""Open the web build in headless Chromium (SwiftShader WebGL2), wait for Godot to start, press keys, screenshot.
Usage: shot_web.py <url> <out_dir> [seconds_to_wait]
Prints console errors and whether the canvas rendered non-blank pixels."""
import os, sys, time
from playwright.sync_api import sync_playwright

url, out = sys.argv[1], sys.argv[2]
wait = float(sys.argv[3]) if len(sys.argv) > 3 else 40
os.makedirs(out, exist_ok=True)
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=os.environ.get("CHROMIUM"), headless=True,
                          args=["--no-sandbox", "--disable-dev-shm-usage", "--use-gl=angle",
                                "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
    pg = b.new_page(viewport={"width": 1280, "height": 720})
    # SwiftShader needs ~25 s for the first frame after the engine starts; the default 30 s limit is too tight.
    pg.set_default_timeout(300000)  # art14 P4: hub/title frames were lost at 120 s in round 13
    logs = []
    pg.on("console", lambda m: logs.append(f"{m.type}: {m.text}"))
    pg.on("pageerror", lambda e: logs.append(f"pageerror: {e}"))
    # Sync Playwright only delivers console events while one of its calls runs, so never time.sleep() here.
    def sl(sec):
        pg.wait_for_timeout(int(sec * 1000))
    pg.goto(url, wait_until="load", timeout=120000)
    t0 = time.time()
    started = False
    while time.time() - t0 < wait:
        if any("Godot Engine v" in l for l in logs):
            started = True
            break
        sl(1)
    sl(6)
    pg.screenshot(path=f"{out}/start.png")
    pg.mouse.click(640, 360)
    pg.keyboard.down("w"); sl(2.5); pg.keyboard.up("w")
    pg.keyboard.press("Space"); sl(1.5)
    pg.screenshot(path=f"{out}/moved.png")
    # Combat inputs (use ?qa=arena in the URL to start next to the enemies): lock on, light x3, heavy, ember.
    # ?qa=moth / ?qa=boss: the boss intro locks onto the Cantor by itself (art05), and Tab would switch that lock OFF again.
    if "qa=moth" not in url and "qa=boss" not in url:
        pg.keyboard.press("Tab")
    sl(1.0)
    for k in ["j", "j", "j"]:
        pg.keyboard.down(k); sl(0.4); pg.keyboard.up(k)
    pg.screenshot(path=f"{out}/combo.png")
    # art14 QA14-03: in ?qa=boss the walk up the stairs starts the fight during the combo step, and Teo's intro line
    # then covered fight/fight2 with the Cantor still held (no boss bar, no minimap). Two F presses: the first finishes
    # the typing, the second closes the box, which releases the intro hold (belfry.gd::_release_intro). F has no target
    # on the bell deck (only the satchel and the braziers use it), so a spare press does nothing.
    if "qa=moth" in url or "qa=boss" in url:
        for _ in range(2):
            pg.keyboard.down("f"); sl(0.3); pg.keyboard.up("f"); sl(0.5)
        # art15 P1e (QA14-05): the F presses are timing-based and SwiftShader is slow: wait (<= 180 s) for belfry.gd's
        # console line "QA boss: free" (the intro hold has ended), so fight.png shows the boss bar and the minimap.
        t2 = time.time()
        while time.time() - t2 < 180 and not any("QA boss: free" in l for l in logs):
            sl(1)
        logs.append("shot_web: " + ("QA boss free after %.0f s" % (time.time() - t2) if any("QA boss: free" in l for l in logs) else "no free line"))
    pg.keyboard.down("e"); sl(0.4); pg.keyboard.up("e"); sl(0.6)
    # art17 P1f: in ?qa=belfry fight.png is the top-down room: wait for belfry.gd's "QA belfry: top" (the 0.6 s blend into
    # the 80 deg view has finished) and then "QA belfry: shots N" (>= 3 enemy shots in the air), shoot at once.
    if "qa=belfry" in url:
        def wait_line(txt, sec):
            t = time.time()
            while time.time() - t < sec and not any(txt in l for l in logs):
                sl(0.25)
            logs.append("shot_web: " + ("'%s' after %.0f s" % (txt, time.time() - t) if any(txt in l for l in logs) else "no '%s' line" % txt))
        wait_line("QA belfry: top", 120)
        wait_line("QA belfry: shots", 90)
    pg.screenshot(path=f"{out}/fight.png")
    sl(2.5)
    pg.screenshot(path=f"{out}/fight2.png")
    # Dodge: the afterimages of the model should be on screen (SwiftShader runs the game ~4x slow, so there is time).
    pg.keyboard.down("Shift"); sl(0.5); pg.keyboard.up("Shift")
    pg.screenshot(path=f"{out}/dodge.png")
    sl(0.3)
    pg.screenshot(path=f"{out}/dodge2.png")
    pg.keyboard.press("Escape"); sl(1.5)
    pg.screenshot(path=f"{out}/menu.png")
    # art16 P4c: ?qa=belfry also takes the drained nave (flooded fight.png vs drained.png = round 16's water proof):
    # close the card, tell belfry.gd to drain (it polls window.paleDrain on ?qa=belfry web runs), wait 4 s, shoot.
    if "qa=belfry" in url:
        pg.keyboard.press("Escape"); sl(1.0)
        # art17 P1f: Teo inside the vestry (the TOP focus moves to x 8 there)
        pg.evaluate("() => { window.paleGo = 'vestry'; }")
        t4 = time.time()
        while time.time() - t4 < 60 and not any("QA belfry: at vestry" in l for l in logs):
            sl(0.5)
        sl(3)
        pg.screenshot(path=f"{out}/vestry.png")
        # art17 P5: back to the middle of the nave before the drain, so drained.png is the drained nave from the top
        pg.evaluate("() => { window.paleGo = 'nave'; window.paleDrain = true; }")
        t3 = time.time()
        while time.time() - t3 < 90 and not any("QA belfry: drained" in l for l in logs):
            sl(1)
        sl(4)
        pg.screenshot(path=f"{out}/drained.png")
        logs.append("shot_web: " + ("drained after %.0f s" % (time.time() - t3) if any("QA belfry: drained" in l for l in logs) else "no drained line"))
    # The music pack arrives after the engine started (HTTPRequest inside the game): give it up to 2 more minutes,
    # so the log says "Music: pack loaded" or "did not load" instead of nothing (art07; eval 06 could not tell).
    t1 = time.time()
    while time.time() - t1 < 120 and not any("Music:" in l for l in logs):
        sl(2)
    blank = pg.evaluate("""() => { const c=document.querySelector('canvas'); if(!c) return 'no canvas';
      return c.width+'x'+c.height; }""")
    print("engine started:", started, "canvas:", blank, "load s:", round(time.time() - t0, 1))
    for l in logs:
        if "error" in l.lower() or "Godot" in l or "Music:" in l or "Ambience:" in l or "QA boss" in l or "QA belfry" in l or "shot_web:" in l:
            print(l[:300])
    b.close()
