#!/usr/bin/env python3
"""Open the web build in headless Chromium (SwiftShader WebGL2), wait for Godot to start, press keys, screenshot.
Usage: shot_web.py <url> <out_dir> [seconds_to_wait] [--size WxH] [--budget S] [--only a,b]
Prints console errors and whether the canvas rendered non-blank pixels.
art18 P0 (spec 18; round 17 lost the boss frames to ONE 300 s screenshot wait): every screenshot has its own limit
(SHOT_LIMIT 110 s) and the route goes on without that frame ("shot_web: NO FRAME x"); the whole run has a budget
(--budget, default 470 s, so a chain step of 8 min ends by itself); --size 640x360 for the chain's one retry
(the page is drawn at that size; the frames are still written under the same names)."""
import os, sys, time, signal, threading
from playwright.sync_api import sync_playwright

args = [a for a in sys.argv[1:]]
def opt(name, default):
    if name in args:
        i = args.index(name); v = args[i + 1]; del args[i:i + 2]; return v
    return default
size = opt("--size", "1280x720"); budget = float(opt("--budget", "470"))
VW, VH = (int(x) for x in size.lower().split("x"))
url, out = args[0], args[1]
wait = float(args[2]) if len(args) > 2 else 40
SHOT_LIMIT = 110.0
T0 = time.time()
def left():
    return budget - (time.time() - T0)
# QA18 (P0 follow-up): the budget only guarded the waits; Playwright input/evaluate/close calls on a busy SwiftShader
# page can block past it, and the log was printed only at the very end, so `timeout 480` killed the run with an EMPTY
# shot.log (all five LEAD 18 chain steps ended at exactly 8:00). Now: every log line is printed as it happens, and a
# watchdog kills chromium + the playwright driver and exits (rc 3) at budget + 3 s, after one last line.
def _say(line):
    print(line[:300], flush=True)
def _kids(pid):
    out = []
    try:
        with open("/proc/%d/task/%d/children" % (pid, pid)) as fh:
            for c in fh.read().split():
                out += [int(c)] + _kids(int(c))
    except OSError:
        pass
    return out
def _hard_stop():
    _say("shot_web: HARD STOP at %.0f s (budget %.0f s): a Playwright call blocked past the budget" % (time.time() - T0, budget))
    for k in reversed(_kids(os.getpid())):  # chromium + the playwright driver, deepest first (we stay in timeout's group)
        try:
            os.kill(k, signal.SIGKILL)
        except OSError:
            pass
    os._exit(3)
_wd = threading.Timer(budget + 3.0, _hard_stop); _wd.daemon = True; _wd.start()
class _Log(list):
    def append(self, l):
        super().append(l)
        if "error" in l.lower() or "Godot" in l or "Music:" in l or "Ambience:" in l or "QA boss" in l or "QA belfry" in l or "shot_web:" in l:
            _say(l)
os.makedirs(out, exist_ok=True)
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=os.environ.get("CHROMIUM"), headless=True,
                          args=["--no-sandbox", "--disable-dev-shm-usage", "--use-gl=angle",
                                "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
    pg = b.new_page(viewport={"width": VW, "height": VH})
    # SwiftShader needs ~25 s for the first frame after the engine starts; the default 30 s limit is too tight.
    pg.set_default_timeout(int(SHOT_LIMIT * 1000))  # art18 P0: no single call may hold the route longer than this
    logs = _Log()
    pg.on("console", lambda m: logs.append(f"{m.type}: {m.text}"))
    pg.on("pageerror", lambda e: logs.append(f"pageerror: {e}"))
    # Sync Playwright only delivers console events while one of its calls runs, so never time.sleep() here.
    def sl(sec):
        pg.wait_for_timeout(int(max(min(sec, left()), 0.05) * 1000))
    frames = []
    def shot(name):
        """One frame with its own limit; the route goes on without it (art18 P0)."""
        if left() < 8:
            logs.append("shot_web: NO FRAME %s (budget spent)" % name); return False
        t = time.time()
        try:
            pg.screenshot(path=f"{out}/{name}.png", timeout=int(min(SHOT_LIMIT, max(left() - 3, 5)) * 1000))
            frames.append(name); logs.append("shot_web: frame %s in %.0f s (t %.0f)" % (name, time.time() - t, time.time() - T0)); return True
        except Exception as e:
            logs.append("shot_web: NO FRAME %s after %.0f s (%s)" % (name, time.time() - t, str(e).split(chr(10))[0][:80])); return False
    def ev(js):
        if left() < 8:
            logs.append("shot_web: evaluate skipped (budget spent)"); return None
        try:
            return pg.evaluate(js)
        except Exception as e:
            logs.append("shot_web: evaluate failed (%s)" % str(e).split(chr(10))[0][:60]); return None
    def key(k, hold=0.0):
        if left() < 8:
            logs.append("shot_web: key %s skipped (budget spent)" % k); return
        try:
            if hold > 0:
                pg.keyboard.down(k); sl(hold); pg.keyboard.up(k)
            else:
                pg.keyboard.press(k)
        except Exception as e:
            logs.append("shot_web: key %s failed (%s)" % (k, str(e).split(chr(10))[0][:60]))
    pg.goto(url, wait_until="load", timeout=120000)
    t0 = time.time()
    started = False
    while time.time() - t0 < wait and left() > 60:
        if any("Godot Engine v" in l for l in logs):
            started = True
            break
        sl(1)
    sl(6)
    shot("start")
    try:
        pg.mouse.click(VW // 2, VH // 2)
    except Exception as e:
        logs.append("shot_web: click failed (%s)" % str(e).split(chr(10))[0][:60])
    key("w", 2.5)
    key("Space"); sl(1.5)
    shot("moved")
    # Combat inputs (use ?qa=arena in the URL to start next to the enemies): lock on, light x3, heavy, ember.
    # ?qa=moth / ?qa=boss: the boss intro locks onto the Cantor by itself (art05), and Tab would switch that lock OFF again.
    if "qa=moth" not in url and "qa=boss" not in url:
        key("Tab")
    sl(1.0)
    for k in ["j", "j", "j"]:
        key(k, 0.4)
    shot("combo")
    # art14 QA14-03: in ?qa=boss the walk up the stairs starts the fight during the combo step, and Teo's intro line
    # then covered fight/fight2 with the Cantor still held (no boss bar, no minimap). Two F presses: the first finishes
    # the typing, the second closes the box, which releases the intro hold (belfry.gd::_release_intro). F has no target
    # on the bell deck (only the satchel and the braziers use it), so a spare press does nothing.
    if "qa=moth" in url or "qa=boss" in url:
        for _ in range(2):
            key("f", 0.3); sl(0.5)
        # art15 P1e (QA14-05): the F presses are timing-based and SwiftShader is slow: wait (<= 180 s) for belfry.gd's
        # console line "QA boss: free" (the intro hold has ended), so fight.png shows the boss bar and the minimap.
        t2 = time.time()
        while time.time() - t2 < 180 and left() > 90 and not any("QA boss: free" in l for l in logs):
            sl(1)
        logs.append("shot_web: " + ("QA boss free after %.0f s" % (time.time() - t2) if any("QA boss: free" in l for l in logs) else "no free line"))
    key("e", 0.4); sl(0.6)
    # art17 P1f: in ?qa=belfry fight.png is the top-down room: wait for belfry.gd's "QA belfry: top" (the 0.6 s blend into
    # the 80 deg view has finished) and then "QA belfry: shots N" (>= 3 enemy shots in the air), shoot at once.
    if "qa=belfry" in url:
        def wait_line(txt, sec):
            t = time.time()
            while time.time() - t < sec and left() > 60 and not any(txt in l for l in logs):
                sl(0.25)
            logs.append("shot_web: " + ("'%s' after %.0f s" % (txt, time.time() - t) if any(txt in l for l in logs) else "no '%s' line" % txt))
        wait_line("QA belfry: top", 120)
        wait_line("QA belfry: shots", 90)
    shot("fight")
    sl(2.5)
    shot("fight2")
    # Dodge: the afterimages of the model should be on screen (SwiftShader runs the game ~4x slow, so there is time).
    key("Shift", 0.5)
    shot("dodge")
    sl(0.3)
    shot("dodge2")
    key("Escape"); sl(1.5)
    shot("menu")
    # art16 P4c: ?qa=belfry also takes the drained nave (flooded fight.png vs drained.png = round 16's water proof):
    # close the card, tell belfry.gd to drain (it polls window.paleDrain on ?qa=belfry web runs), wait 4 s, shoot.
    if "qa=belfry" in url:
        key("Escape"); sl(1.0)
        # art17 P1f: Teo inside the vestry (the TOP focus moves to x 8 there)
        ev("() => { window.paleGo = 'vestry'; }")
        t4 = time.time()
        while time.time() - t4 < 60 and left() > 40 and not any("QA belfry: at vestry" in l for l in logs):
            sl(0.5)
        sl(3)
        shot("vestry")
        # art17 P5: back to the middle of the nave before the drain, so drained.png is the drained nave from the top
        ev("() => { window.paleGo = 'nave'; window.paleDrain = true; }")
        t3 = time.time()
        while time.time() - t3 < 90 and left() > 20 and not any("QA belfry: drained" in l for l in logs):
            sl(1)
        sl(4)
        shot("drained")
        logs.append("shot_web: " + ("drained after %.0f s" % (time.time() - t3) if any("QA belfry: drained" in l for l in logs) else "no drained line"))
    # The music pack arrives after the engine started (HTTPRequest inside the game): give it up to 2 more minutes,
    # so the log says "Music: pack loaded" or "did not load" instead of nothing (art07; eval 06 could not tell).
    t1 = time.time()
    while time.time() - t1 < 120 and left() > 5 and not any("Music:" in l for l in logs):
        sl(2)
    blank = ev("""() => { const c=document.querySelector('canvas'); if(!c) return 'no canvas';
      return c.width+'x'+c.height; }""")
    print("engine started:", started, "canvas:", blank, "load s:", round(time.time() - t0, 1), "size:", size, "frames:", ",".join(frames))
    # (the log lines were already printed as they came: QA18)
    _wd.cancel(); _wd = threading.Timer(15.0, _hard_stop); _wd.daemon = True; _wd.start()  # close() may hang too
    b.close()
    _wd.cancel()
