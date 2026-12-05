#!/usr/bin/env python3
"""Web audio proof (QA 13 probe qa13_audio.py, kept in the repo since art14): web audio graph + level probe.
Run: python3 -I tools/web_audio_check.py https://sekrekorporat.github.io/pale-atlas/ <outdir>  (Chromium via $CHROMIUM).
Pass = every live source dest=True, title above -40 dBFS, hub bed above -60 dBFS; looping beds restart at their full
length (a web sample loops [play offset, end], QA13-09).
For every sample Godot starts (AudioBufferSourceNode): does a path reach ctx.destination, and the gains of ALL six
per-channel gain nodes behind its ChannelSplitter (L, R, ... in connect order). Level = RMS + peak at the inputs of
ctx.destination (max over several reads), plus AudioContext state.
usage: qa13_audio.py URL OUTDIR [stinger|sfx]   (stinger: also measure a 12 s window for the ?qastinger local test build;
sfx (art15, music_eval 14 §6 step 7): open URL with ?qa=arena, press J twice and check that the short samples it starts
(the SFX bus: swings, hits) reach ctx.destination, with the level at the speakers during the swings)"""
import json, os, sys, time
from playwright.sync_api import sync_playwright

url, out = sys.argv[1], sys.argv[2]
STING = len(sys.argv) > 3 and sys.argv[3] == "stinger"
SFX = len(sys.argv) > 3 and sys.argv[3] == "sfx"
os.makedirs(out, exist_ok=True)
T0 = time.time()
LOG = open(f"{out}/run.log", "w")
def ts():
    return time.time() - T0
def ev(s):
    line = f"[{ts():7.1f}] {s}"
    print(line, flush=True); LOG.write(line + "\n"); LOG.flush()

GRAPH = r"""(() => {
  let nid = 0; const ids = new WeakMap(); const info = new Map(); const out = new Map();
  window.__qaCtx = [];
  const OAC = window.AudioContext;
  window.AudioContext = function (...a) { const c = new OAC(...a); window.__qaCtx.push(c); return c; };
  window.AudioContext.prototype = OAC.prototype;
  function id(n) { if (!ids.has(n)) { ids.set(n, ++nid); info.set(nid, n); out.set(nid, []); } return ids.get(n); }
  const oc = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (d) { try { const a = id(this); if (d instanceof AudioNode) { const b = id(d); if (!out.get(a).includes(b)) out.get(a).push(b); } } catch (e) {} return oc.apply(this, arguments); };
  const od = AudioNode.prototype.disconnect;
  AudioNode.prototype.disconnect = function (d) { try { const a = id(this); if (d instanceof AudioNode) { const b = id(d); out.set(a, out.get(a).filter(x => x !== b)); } else if (d === undefined || typeof d === 'number') out.set(a, []); } catch (e) {} return od.apply(this, arguments); };
  const srcs = [];
  const os = AudioBufferSourceNode.prototype.start;
  AudioBufferSourceNode.prototype.start = function () { let me = null; try { me = {id: id(this), t: +this.context.currentTime.toFixed(2), dur: this.buffer ? +this.buffer.duration.toFixed(3) : 0, ended: false, dest_start: null, dest_50ms: null}; srcs.push(me); this.addEventListener('ended', () => { me.ended = true; }); } catch (e) {}
    const r = os.apply(this, arguments);
    // art15: Godot disconnects a web sample when it ends, so a short SFX sampled after its end shows no path; snapshot
    // the path at start (connections are made before start) and 50 ms later.
    try { if (me) { me.dest_start = reaches(me.id, new Set()); setTimeout(() => { try { me.dest_50ms = reaches(me.id, new Set()); } catch (e) {} }, 50); } } catch (e) {}
    return r; };
  function isDest(n) { return n === n.context.destination; }
  function reaches(i, seen) { if (seen.has(i)) return false; seen.add(i); const n = info.get(i); if (isDest(n)) return true;
    for (const x of out.get(i)) { if (info.get(x) instanceof AnalyserNode) continue; if (reaches(x, seen)) return true; } return false; }
  window.__qaSources = (k) => srcs.slice(-(k || 16)).map(s => {
    const n = info.get(s.id); let sp = null;
    for (const x of out.get(s.id)) if (info.get(x) instanceof ChannelSplitterNode) sp = x;
    const g = sp ? out.get(sp).map(x => info.get(x).gain ? +info.get(x).gain.value.toFixed(3) : null) : [];
    return {t: s.t, dur: s.dur, ended: s.ended, ct: +n.context.currentTime.toFixed(2), to_dest: reaches(s.id, new Set()), dest_start: s.dest_start, dest_50ms: s.dest_50ms, ch_gains: g};
  });
  window.__qaLevel = async (ms) => { const ans = []; let ctx = null;
    for (const [i, n] of info) if (out.get(i).some(x => isDest(info.get(x)))) { ctx = n.context; const an = n.context.createAnalyser(); an.fftSize = 4096; oc.call(n, an); ans.push(an); }
    let peak = 0, rmsMax = 0, reads = 0; const t0 = performance.now();
    while (performance.now() - t0 < (ms || 3000)) { await new Promise(r => setTimeout(r, 40)); reads++;
      for (const an of ans) { const a = new Float32Array(an.fftSize); an.getFloatTimeDomainData(a); let s = 0; for (const v of a) { s += v * v; peak = Math.max(peak, Math.abs(v)); } rmsMax = Math.max(rmsMax, Math.sqrt(s / a.length)); } }
    for (const an of ans) try { an.disconnect(); } catch (e) {}
    const db = v => v > 0 ? +(20 * Math.log10(v)).toFixed(1) : -180;
    return {feeds_to_dest: ans.length, rms_max_dbfs: db(rmsMax), peak_dbfs: db(peak), reads,
            ctx_state: ctx ? ctx.state : (window.__qaCtx[0] ? window.__qaCtx[0].state : 'none'), ctx_time: ctx ? +ctx.currentTime.toFixed(2) : null}; };
})();"""

with sync_playwright() as p:
    b = p.chromium.launch(executable_path=os.environ.get("CHROMIUM"), headless=True,
                          ignore_default_args=["--mute-audio"],
                          args=["--no-sandbox", "--disable-dev-shm-usage", "--use-gl=angle", "--use-angle=swiftshader",
                                "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist",
                                "--autoplay-policy=no-user-gesture-required"])
    ctx = b.new_context(viewport={"width": 640, "height": 360})
    ctx.add_init_script(GRAPH)
    pg = ctx.new_page()
    pg.set_default_timeout(240000)
    logs = []
    pg.on("console", lambda m: logs.append((ts(), f"{m.type}: {m.text}")))
    pg.on("pageerror", lambda e: logs.append((ts(), f"pageerror: {e}")))
    def sl(sec):
        pg.wait_for_timeout(int(sec * 1000))
    def wait_log(substr, limit):
        t0 = time.time()
        while time.time() - t0 < limit:
            if any(substr in l for _, l in logs):
                return True
            sl(1)
        return False
    def probe(tag, ms=3000, k=16):
        try:
            src = pg.evaluate(f"() => window.__qaSources({k})")
            lv = pg.evaluate(f"() => window.__qaLevel({ms})")
        except Exception as e:
            ev(f"probe {tag} failed: {e}"); return None
        json.dump({"sources": src, "level": lv}, open(f"{out}/{tag}.json", "w"), indent=1)
        live = [s for s in src if not s["ended"]]
        ev(f"PROBE {tag}: LEVEL {lv} | sources live {len(live)}/{len(src)}, live reaching DEST {sum(s['to_dest'] for s in live)}")
        for s in live:
            ev(f"   src t={s['t']} dur={s['dur']} dest={s['to_dest']} ch_gains={s['ch_gains']}")
        return lv
    pg.goto(url, wait_until="load")
    ev("page load event")
    got = wait_log("Music: pack loaded", 420)
    ev(f"music pack loaded: {got}")
    pg.mouse.click(600, 30); sl(6.0)
    if SFX:
        probe("A_arena_before_J")
        t_ctx = pg.evaluate("() => (window.__qaCtx[0] ? window.__qaCtx[0].currentTime : 0)")
        pg.evaluate("() => { window.__lv = window.__qaLevel(3000); }")
        for _ in range(2):
            pg.keyboard.down("j"); sl(0.15); pg.keyboard.up("j"); sl(0.5)
        lv = pg.evaluate("() => window.__lv")
        src = pg.evaluate("() => window.__qaSources(400)")
        new = [x for x in src if x["t"] >= t_ctx - 0.05 and 0 < x["dur"] < 3.0]
        json.dump({"t_press": t_ctx, "new_short_sources": new, "level_during": lv}, open(f"{out}/sfx_drive.json", "w"), indent=1)
        reach = lambda x: bool(x["to_dest"] or x.get("dest_start") or x.get("dest_50ms"))
        ok = len(new) > 0 and all(reach(x) for x in new)
        ev(f"SFX DRIVE: J x2 at ctx t={t_ctx:.2f}: {len(new)} short samples started (dur {[x['dur'] for x in new]}), "
           f"reaching DEST {sum(reach(x) for x in new)} (at start {[x.get('dest_start') for x in new]}, +50 ms "
           f"{[x.get('dest_50ms') for x in new]}, when read {[x['to_dest'] for x in new]}); level during {lv} -> "
           f"{'PASS' if ok else 'FAIL'}")
        with open(f"{out}/console.log", "w") as f:
            for t, l in logs:
                f.write(f"[{t:7.1f}] {l}\n")
        b.close()
        sys.exit(0 if ok else 1)
    probe("A_title_after_pack")
    S = 360 / 720
    pg.mouse.click(int(180 * S), int(393 * S)); ev("clicked New game")
    for wait, tag in ((12, "B_hub_+12s"), (13, "C_hub_+25s"), (20, "D_hub_+45s")):
        sl(wait); probe(tag)
    if STING:
        probe("E_hub_stinger_window_12s", ms=12000)
    with open(f"{out}/console.log", "w") as f:
        for t, l in logs:
            f.write(f"[{t:7.1f}] {l}\n")
    ev("done")
    b.close()
