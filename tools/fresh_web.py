#!/usr/bin/env python3
"""art16 P1d: a fresh player on the LIVE web build (no ?qa=): title -> New game -> hub -> walk to Mirela -> her talk
plays at reading pace (the box advances by itself: type 45 chars/s + hold 1.4 s + 0.045 s/char, as a reader who
never presses F) -> the toasts -> M (map) -> E (Quests page) -> Escape -> walk to the west gate.
Started from QA 15's fresh_web.py / fresh2_web.py (iter_15/qa/tools/).

Game time comes from the game's own console lines "Clock <s> <what>" (art16: physics frames / 60, printed on every
dialogue line, toast, area card, map page, and Teo's position once a game-second on web), because SwiftShader runs
the hub at ~0.2 fps at 1280x720. To make game time move, the run plays at 640x360 and switches to 1280x720 only for
the frames (02b is the 640x360 minimap frame). Frames: 00_title 01_card 02_minimap 02b_minimap_640 03_mirela_what
03b_mirela_goal 04_toast 05_hint_m 06_map 07_quests 08_gate (.png) + fresh.txt (rows (a)-(f) of iter_15/qa_brief.md
lines 46-55: PASS / FAIL / CHECK, frame, game-time stamp) + log.txt (every step and every Clock line).
Usage: fresh_web.py <url> <out_dir> [wall_budget_s=1200]   (one heavyq hold <= 25 min; it stops at the budget and
writes what it has; if the route cannot finish it stops after the Quests page and says so in fresh.txt).
art17 P3 (round 16's live run died in the hub on `Page.screenshot: Timeout 300000ms` with no fresh.txt): every
screenshot has its own 150 s timeout and is retried once (at 640x360 the second time), then the frame is marked
"NO FRAME" and the route goes on; fresh.txt is rewritten after every row and once more at the end, also when the
run fails half-way; the default budget is 20 min."""
import os, re, sys, time
from playwright.sync_api import sync_playwright

url, out = sys.argv[1], sys.argv[2]
BUDGET = float(sys.argv[3]) if len(sys.argv) > 3 else 1200.0
os.makedirs(out, exist_ok=True)
for f in ("log.txt", "fresh.txt"):
    if os.path.exists(f"{out}/{f}"):
        os.remove(f"{out}/{f}")
T0 = time.time()
BIG, SMALL = (1280, 720), (640, 360)
RUN = 6.5  # Teo's run speed, m/s (game)

def note(s):
    line = "%7.1f  %s" % (time.time() - T0, s)
    print(line, flush=True)
    with open(f"{out}/log.txt", "a") as f:
        f.write(line + "\n")

clock = []      # (wall, game_s, what)
logs = []
shots = {}      # name -> game time when taken
CLK = re.compile(r"Clock ([\d.]+) (.*)")

def onlog(m):
    t = m.text
    logs.append(t)
    mm = CLK.search(t)
    if mm:
        clock.append((time.time(), float(mm.group(1)), mm.group(2)))
        note("console " + t[:160])
    elif any(k in t for k in ("Ambience:", "Music:", "rror", "Godot Engine")):
        note("console " + t[:160])

def left():
    return BUDGET - (time.time() - T0)

def now_game():
    """Best estimate of the game clock now: last Clock line + rate * wall since."""
    if not clock:
        return 0.0
    w, g, _ = clock[-1]
    return g + rate() * (time.time() - w)

def rate():
    """Game seconds per wall second over the last few Clock lines (floor 0.005)."""
    if len(clock) < 2:
        return 0.03
    a = clock[max(0, len(clock) - 8)]
    b = clock[-1]
    if b[0] - a[0] < 0.5:
        return 0.03
    return max(0.005, min(1.0, (b[1] - a[1]) / (b[0] - a[0])))

def find(pred, start=0):
    for i in range(start, len(clock)):
        if pred(clock[i][2]):
            return i
    return -1

def wait_for(pred, wall_max, start=0):
    t = time.time()
    while time.time() - t < wall_max and left() > 0:
        i = find(pred, start)
        if i >= 0:
            return i
        pg.wait_for_timeout(500)
    return find(pred, start)

def pos():
    for w, g, what in reversed(clock):
        if what.startswith("pos "):
            p = what.split()
            return float(p[1]), float(p[2]), (p[3] if len(p) > 3 else "")
    return None

def wait_game(gs, wall_max=600):
    goal = now_game() + gs
    t = time.time()
    while now_game() < goal and time.time() - t < wall_max and left() > 0:
        pg.wait_for_timeout(500)

def size(wh):
    pg.set_viewport_size({"width": wh[0], "height": wh[1]})
    pg.wait_for_timeout(300)

noframe = {}  # art17 P3: frame name -> why it is missing (timed out twice / out of budget)

def shot(name, big=True):
    if left() < 30:
        note("no time for " + name)
        noframe[name] = "out of wall budget"
        return False
    g0 = now_game()
    for attempt in (1, 2):
        t = time.time()
        try:
            size(BIG if big and attempt == 1 else SMALL)
            pg.screenshot(path=f"{out}/{name}.png", timeout=150000)
            shots[name] = g0
            note("shot %s at game %.1f s (%.0f s wall%s)" % (name, g0, time.time() - t, ", retry at 640x360" if attempt == 2 else ""))
            break
        except Exception as e:
            note("shot %s attempt %d failed after %.0f s: %s" % (name, attempt, time.time() - t, str(e).splitlines()[0][:120]))
    else:
        noframe[name] = "screenshot timed out twice"
        note("NO FRAME " + name)
    try:
        size(SMALL)
    except Exception as e:
        note("resize failed: %s" % str(e).splitlines()[0][:120])
    return name in shots

def fresh_pos(after_wall, wall_max=120):
    t = time.time()
    while time.time() - t < wall_max and left() > 0:
        for w, g, what in reversed(clock):
            if w < after_wall:
                break
            if what.startswith("pos "):
                p = what.split()
                return float(p[1]), float(p[2])
        pg.wait_for_timeout(500)
    p = pos()
    return (p[0], p[1]) if p else None

def walk(key, axis, target, tol=1.2, tries=4):
    """Hold <key> until Teo's <axis> (0 = x, 1 = z) reaches <target>, by game-time-scaled holds checked on pos lines."""
    p = fresh_pos(0)
    for k in range(tries):
        if p is None or left() < 40:
            return p
        d = abs(target - p[axis])
        if d <= tol:
            return p
        hold_wall = min(240.0, d / (RUN * rate()))
        note("walk %s %.1f m (rate %.3f -> hold %.0f s wall) from %s" % (key, d, rate(), hold_wall, p))
        pg.keyboard.down(key)
        pg.wait_for_timeout(int(hold_wall * 1000))
        pg.keyboard.up(key)
        w = time.time()
        np_ = fresh_pos(w)
        if np_ is not None and p is not None and abs(np_[0] - p[0]) + abs(np_[1] - p[1]) < 0.3:
            note("stuck at %s" % (np_,))
            return np_
        p = np_
    return p

FPS_JS = """async () => await new Promise(r => { let n = 0; const t0 = performance.now();
  function f() { n++; if (performance.now() - t0 < 4000) requestAnimationFrame(f); else r(n * 1000 / (performance.now() - t0)); }
  requestAnimationFrame(f); })"""

rows = {}
NAMES = {"a": "minimap + ember goal + Teo's arrowhead in the first minute",
         "b": "the 'M: map' hint appears (when, how long)",
         "c": "M: map with the goal mark; Quests page with the Saltgrass line + detail",
         "d": "talking to Mirela gives the quest + a 'Quest updated' toast",
         "e": "a line a first-timer meets says WHAT a waystone is and WHY Teo lights it",
         "f": "New game -> west gate, following the minimap"}

def write_fresh(final=False):
    """art17 P3: rewritten after every row, so a run that dies later still leaves its rows."""
    with open(f"{out}/fresh.txt.tmp", "w") as f:
        f.write("fresh player, LIVE web build, no ?qa= (%s); game time from the console clock, 0 = area card after New game\n" % url)
        f.write("wall %.0f s; game-time rate at 640x360 ~%.3f; %s\n" % (time.time() - T0, rate(), "final" if final else "in progress (written after each row)"))
        for k in "abcdef":
            st, fr, g = rows.get(k, ("FAIL", "not reached", -1))
            miss = sorted(n for n in noframe if n + ".png" in fr)
            if miss:
                fr = "NO FRAME (%s) | %s" % ("; ".join("%s: %s" % (n, noframe[n]) for n in miss), fr)
            f.write("(%s) %s | %s | %s | game %s\n" % (k, st, NAMES[k], fr, ("%.1f s" % g) if g is not None and g >= 0 else "-"))
    os.replace(f"{out}/fresh.txt.tmp", f"{out}/fresh.txt")

def row(k, v):
    rows[k] = v
    write_fresh()

b = None
try:
  with sync_playwright() as p:
      b = p.chromium.launch(executable_path=os.environ.get("CHROMIUM"), headless=True,
                            args=["--no-sandbox", "--disable-dev-shm-usage", "--use-gl=angle",
                                  "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist",
                                  "--autoplay-policy=no-user-gesture-required"])
      pg = b.new_page(viewport={"width": SMALL[0], "height": SMALL[1]})  # art17 P3: walk at 640x360 from the start
      pg.set_default_timeout(300000)
      pg.on("console", onlog)
      pg.on("pageerror", lambda e: note(f"pageerror: {e}"))
      pg.goto(url, wait_until="load", timeout=120000)
      note("page loaded " + url)
      while left() > 0 and time.time() - T0 < 200 and not any("Godot Engine v" in l for l in logs):
          pg.wait_for_timeout(1000)
      pg.wait_for_timeout(10000)
      shot("00_title", big=False)
      pg.mouse.click(SMALL[0] - 20, 15)
      pg.wait_for_timeout(1000)
      pg.keyboard.press("Enter")
      note("Enter (New game)")
      i_card = wait_for(lambda s: s.startswith("card "), 300)
      g_new = clock[i_card][1] if i_card >= 0 else (clock[-1][1] if clock else 0.0)
      note("area card at game %.1f s (taken as New game)" % g_new)
      shot("01_card", big=False)
      size(SMALL)
      note("fps at 640x360: %.2f" % pg.evaluate(FPS_JS))
      wait_game(5.0)  # the card goes (~4 s), the minimap comes in
      shot("02_minimap")
      shot("02b_minimap_640", big=False)
      # (a) pixel check of the minimap corner on 02: ember-orange pixels (the goal) and dark ink (Teo's arrow)
      try:
          from PIL import Image
          im = Image.open(f"{out}/02_minimap.png").convert("RGB")
          W, H = im.size
          box = im.crop((int(W * 0.80), int(H * 0.62), W, H))
          px = list(box.getdata())
          ember = sum(1 for r, g, bb in px if r > 200 and 90 < g < 200 and bb < 120)
          ink = sum(1 for r, g, bb in px if r < 70 and g < 70 and bb < 70)
          row("a", ("PASS" if ember >= 20 and ink >= 20 else "CHECK",
                       "02_minimap.png + 02b_minimap_640.png (minimap corner: %d ember px, %d ink px)" % (ember, ink),
                       shots.get("02_minimap", 0) - g_new))
      except Exception as e:
          row("a", ("CHECK", "02_minimap.png (pixel check failed: %s)" % e, shots.get("02_minimap", 0) - g_new))
      # to Mirela: spawn (0,1,4) -> east to x 6 -> north to z -5 (she stands at (6,0,-7), talk range 2.6 m)
      walk("d", 0, 6.0)
      walk("w", 1, -5.0, tol=0.8)
      i0 = len(clock)
      for k in range(3):
          pg.keyboard.press("f")
          if wait_for(lambda s: s.startswith("line Mirela"), 90, i0) >= 0:
              break
          note("no talk yet; one more step north")
          pg.keyboard.down("w"); pg.wait_for_timeout(int(0.6 / rate() * 1000)); pg.keyboard.up("w")
      i_talk = find(lambda s: s.startswith("line Mirela"), i0)
      g_talk = clock[i_talk][1] if i_talk >= 0 else None
      note("talk started at game %s" % g_talk)
      # her line 3 (the WHAT) and line 5 (the goal + WHY): shoot once the text has typed out (~2 s game)
      i3 = wait_for(lambda s: "A waystone holds" in s, 600, i0)
      if i3 >= 0:
          wait_game(2.2)
          shot("03_mirela_what")
      i5 = wait_for(lambda s: "So is the Saltgrass waystone" in s, 600, i0)
      if i5 >= 0:
          wait_game(3.4)
          shot("03b_mirela_goal")
      t_why = [s for _, _, s in clock if "going white" in s or "goes white" in s]
      row("e", ("PASS" if i3 >= 0 and i5 >= 0 and t_why else "FAIL",
                   "03_mirela_what.png (line 3: what a waystone is) + 03b_mirela_goal.png (line 5: goal + why)",
                   (clock[i3][1] - g_new) if i3 >= 0 else -1))
      iq = wait_for(lambda s: s.startswith("toast Quest updated"), 900, i0)
      if iq >= 0:
          wait_game(0.6)
          shot("04_toast")
      row("d", ("PASS" if iq >= 0 else "FAIL", "04_toast.png (%s)" % (clock[iq][2] if iq >= 0 else "no 'Quest updated' toast"),
                   (clock[iq][1] - g_new) if iq >= 0 else -1))
      im_ = wait_for(lambda s: s == "toast M: map", 600, i0)
      if im_ >= 0:
          wait_game(0.6)
          shot("05_hint_m")
      end_talk = [g for _, g, s in clock[i0:] if s.startswith("toast Quest")]
      row("b", ("PASS" if im_ >= 0 else "FAIL", "05_hint_m.png ('M: map' %s)" % (
          "at game +%.1f s after the first quest toast" % (clock[im_][1] - end_talk[0]) if im_ >= 0 and end_talk else "never shown"),
          (clock[im_][1] - g_new) if im_ >= 0 else -1))
      i1 = len(clock)
      pg.keyboard.press("m")
      imap = wait_for(lambda s: s == "map page map", 180, i1)
      if imap >= 0:
          pg.wait_for_timeout(int(min(20.0, 0.5 / rate()) * 1000))
          shot("06_map")
      pg.keyboard.press("e")
      iqs = wait_for(lambda s: s == "map page quests", 180, i1)
      if iqs >= 0:
          pg.wait_for_timeout(int(min(20.0, 0.5 / rate()) * 1000))
          shot("07_quests")
      row("c", ("PASS" if imap >= 0 and iqs >= 0 else "FAIL",
                   "06_map.png (goal mark + legend) + 07_quests.png (Saltgrass line + detail with the WHY: read the frame)",
                   (clock[iqs][1] - g_new) if iqs >= 0 else -1))
      pg.keyboard.press("Escape")
      pg.wait_for_timeout(int(min(30.0, 0.6 / rate()) * 1000))
      # to the west gate (-30, 0, 0): south to z 0, then west; the frame at x ~ -26, the time when x < -29
      gate = None
      if left() > 120:
          walk("s", 1, 0.0)
          pp = walk("a", 0, -26.0, tol=1.5)
          if pp is not None and pp[0] < -20:
              shot("08_gate")
              w = time.time()
              pg.keyboard.down("a"); pg.wait_for_timeout(int(min(120.0, 1.2 / rate()) * 1000)); pg.keyboard.up("a")
              q = fresh_pos(w, 90)
              for _, g, s in clock:
                  if s.startswith("pos ") and float(s.split()[1]) < -29.0:
                      gate = g
                      break
              note("after the gate: %s" % (q,))
          row("f", ("PASS" if gate is not None else "FAIL",
                       "08_gate.png (Teo at the west gate; time includes the game time that ran during the frames)" if gate is not None
                       else "did not reach x < -29 (last pos %s)" % (pp,),
                       (gate - g_new) if gate is not None else -1))
      else:
          row("f", ("CHECK", "out of wall time after the Quests page (route stopped there, as the spec allows)", -1))
      note("music: %s" % [l for l in logs if "Music" in l][:3])
      b.close()
except Exception as e:
    note("run failed: %s" % str(e).splitlines()[0][:200])
finally:
    try:
        if b is not None:
            b.close()
    except Exception:
        pass

write_fresh(final=True)
note("fresh.txt written")
print(open(f"{out}/fresh.txt").read())
