#!/usr/bin/env python3
"""Measured numbers for docs/MINSPEC.md (art20a, spec 20 A3). Every mode prints one JSON object with its date and command.

  minspec.py sizes [base_url]   download sizes of the web build: raw bytes, the bytes the server actually sends with
                                Accept-Encoding: gzip (the wire), and gzip -6 of the body (deploy_web.sh's own number).
                                Light: plain HTTP, no browser. Default base: https://sekrekorporat.github.io/pale-atlas/
  minspec.py heap [base_url]    one headless Chromium page load of the title: JS heap (performance.memory) and the size of
                                the wasm memory (every WebAssembly.Memory the page creates) once Godot has started.
                                HEAVY (a browser): run it through heavyq only.
                                e.g. heavyq <who> -- python3 tools/minspec.py heap > minspec_heap.json
  minspec.py native <log>...    draw calls / primitives / video memory from look-style native runs that print
                                "PERF <scene> draw=<n> prims=<n> vmem_mb=<x>" lines (Performance.RENDER_*); parses
                                and tabulates them. HEAVY runs themselves go through heavyq.
First load = index.html + index.js + index.wasm + index.pck (+ the audio worklet files if present); lazy = music.pck,
amb.pck (fetched after the game has started). MB = 1,000,000 bytes."""
import datetime
import gzip
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

BASE = "https://sekrekorporat.github.io/pale-atlas/"
FIRST = ["index.html", "index.js", "index.wasm", "index.pck", "index.audio.worklet.js", "index.audio.position.worklet.js"]
LAZY = ["music.pck", "amb.pck"]
MB = 1000 * 1000  # SI megabytes (QA 19 and spec 20 count this way; deploy_web.sh prints MiB)


def now():
    return datetime.datetime.now().astimezone().isoformat(timespec="seconds")


def get(url, gz):
    req = urllib.request.Request(url, headers={"Accept-Encoding": "gzip" if gz else "identity",
                                               "User-Agent": "pale-atlas-minspec/1", "Cache-Control": "no-cache"})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return r.status, r.headers.get("Content-Encoding", ""), r.read()
    except urllib.error.HTTPError as e:
        return e.code, "", b""


def sizes(base):
    base = base if base.endswith("/") else base + "/"
    out = {"date": now(), "command": "python3 tools/minspec.py sizes " + base, "base": base, "files": {}}
    tot = {"first": [0, 0, 0], "lazy": [0, 0, 0]}
    for group, names in (("first", FIRST), ("lazy", LAZY)):
        for n in names:
            st, _, raw = get(base + n, False)
            if st != 200:
                out["files"][n] = {"http": st}
                continue
            st2, enc, wire = get(base + n, True)
            row = {"raw_bytes": len(raw), "wire_bytes": len(wire) if st2 == 200 else None, "wire_encoding": enc or "identity",
                   "gzip6_bytes": len(gzip.compress(raw, 6))}
            out["files"][n] = row
            t = tot[group]
            t[0] += row["raw_bytes"]; t[1] += row["wire_bytes"] or row["raw_bytes"]; t[2] += row["gzip6_bytes"]
    for g, (r, w, z) in tot.items():
        out[g + "_load_mb"] = {"raw": round(r / MB, 2), "wire": round(w / MB, 2), "gzip6": round(z / MB, 2)}
    out["total_on_disk_mb"] = round((tot["first"][0] + tot["lazy"][0]) / MB, 2)
    return out


def heap(base):
    from playwright.sync_api import sync_playwright
    base = base if base.endswith("/") else base + "/"
    out = {"date": now(), "command": "heavyq <who> -- python3 tools/minspec.py heap " + base, "base": base}
    hook = """(() => { window.__pa_mems = []; const M = WebAssembly.Memory;
      WebAssembly.Memory = function (d) { const m = new M(d); window.__pa_mems.push(m); return m; };
      WebAssembly.Memory.prototype = M.prototype; })();"""
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path=os.environ.get("CHROMIUM") or None,
                              args=["--no-sandbox", "--disable-dev-shm-usage", "--enable-precise-memory-info",
                                    "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        pg = b.new_page(viewport={"width": 1280, "height": 720})
        pg.add_init_script(hook)
        logs = []
        pg.on("console", lambda m: logs.append(m.text))
        t0 = time.time()
        pg.goto(base, wait_until="load", timeout=180000)
        started = None
        while time.time() - t0 < 240:
            if any("Godot Engine" in s or "Music:" in s or "Ambience:" in s for s in logs):
                started = round(time.time() - t0, 1)
                break
            time.sleep(1)
        time.sleep(15)  # let the title settle and the lazy packs start
        m = pg.evaluate("""() => ({js_used: performance.memory ? performance.memory.usedJSHeapSize : null,
          js_total: performance.memory ? performance.memory.totalJSHeapSize : null,
          wasm: (window.__pa_mems || []).map(x => x.buffer.byteLength),
          webgl2: !!document.createElement('canvas').getContext('webgl2')})""")
        b.close()
    out.update({"godot_started_s": started, "js_heap_used_mb": round((m["js_used"] or 0) / MB, 1),
                "js_heap_total_mb": round((m["js_total"] or 0) / MB, 1),
                "wasm_memory_mb": [round(x / MB, 1) for x in m["wasm"]], "webgl2": m["webgl2"],
                "note": "headless Chromium with SwiftShader (software WebGL2): memory is real, frame rate is NOT a GPU number"})
    return out


def native(logs):
    pat = re.compile(r"PERF (\S+) draw=(\d+) prims=(\d+) vmem_mb=([\d.]+)")
    out = {"date": now(), "command": "python3 tools/minspec.py native " + " ".join(logs), "scenes": {}}
    for f in logs:
        for line in open(f, errors="replace"):
            m = pat.search(line)
            if m:
                out["scenes"][m.group(1)] = {"draw_calls": int(m.group(2)), "primitives": int(m.group(3)),
                                             "video_mem_mb": float(m.group(4)), "log": f}
    return out


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in ("sizes", "heap", "native"):
        print(__doc__)
        sys.exit(2)
    mode = sys.argv[1]
    if mode == "native":
        res = native(sys.argv[2:])
    else:
        res = (sizes if mode == "sizes" else heap)(sys.argv[2] if len(sys.argv) > 2 else BASE)
    print(json.dumps(res, indent=1))
