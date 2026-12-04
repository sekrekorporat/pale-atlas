#!/usr/bin/env python3
"""Stable Audio Open Small, CPU, ONNX Runtime (no torch). Written by MUSIC EVALUATOR 11 (5 Dec 2026); jobs mode added
by side builder 13b (same pipeline, one process for many prompts with their own seconds and seeds).
Weights: atauser001/stable-audio-open-small-onnx (fp32 export of stabilityai/stable-audio-open-small, unchanged weights),
Stability AI Community License (free < US$1M revenue; credit "Powered by Stability AI").
Usage:
  python3 -I sao_gen.py OUTDIR SECONDS SEED "prompt 1" ["prompt 2" ...]   prompt k uses seed SEED+k -> OUTDIR/sao_k.wav
  python3 -I sao_gen.py --jobs jobs.json OUTDIR
      jobs.json = [{"group": "g1", "name": "belfry", "seconds": 11, "seed": 211, "prompt": "..."}, ...]
      -> OUTDIR/<name>_s<seed>.wav. Groups run in order (cond, dit, decode per group), so the first group's takes are
      on disk before the next group starts; only one model stage is in RAM at a time.
Pipeline + schedule as in the export repo README: 8-step ping-pong, CFG 1, t = sigmoid(8.2*lin - 2), t0 = 1."""
import sys, os, time, wave, json, gc
import numpy as np
import onnxruntime as ort
from tokenizers import Tokenizer

M = "/work/pale-atlas-assets-src/sao_small_onnx"
L, STEPS = 256, 8
so = ort.SessionOptions(); so.intra_op_num_threads = 3
so.enable_cpu_mem_arena = False  # one stage in RAM at a time: peak ~ dit (1.3 GB) instead of ~3.8 GB


def S(n):
    return ort.InferenceSession(f"{M}/{n}.onnx", so, providers=["CPUExecutionProvider"])


lin = np.linspace(1, 0, STEPS + 1)
tt = 1 / (1 + np.exp(-(8.2 * lin - 2.0)))
tt[lin <= 0] = 0.0
tt[0] = 1.0


def run(jobs, t0):
    """jobs: list of dicts with seconds, seed, prompt, path."""
    tok = Tokenizer.from_file(f"{M}/tokenizer.json")
    tok.enable_truncation(64); tok.enable_padding(length=64, pad_id=0)
    cond = S("cond"); C = []
    for j in jobs:
        e = tok.encode(j["prompt"])
        C.append(cond.run(None, {"input_ids": np.array([e.ids], np.int64),
                                 "attention_mask": np.array([e.attention_mask], np.int64),
                                 "seconds_total": np.array([float(j["seconds"])], np.float32)}))
    del cond; gc.collect(); print(f"cond {time.time()-t0:.1f}s", flush=True)
    dit = S("dit"); X = []
    for k, ((cross, glob), j) in enumerate(zip(C, jobs)):
        rng = np.random.default_rng(int(j["seed"])); t1 = time.time()
        x = rng.standard_normal((1, 64, L)).astype(np.float32)
        for i in range(STEPS):
            v = dit.run(None, {"x": x, "t": np.array([tt[i]], np.float32), "cross": cross, "global": glob})[0]
            den = x - tt[i] * v
            x = ((1 - tt[i + 1]) * den + tt[i + 1] * rng.standard_normal(x.shape)).astype(np.float32)
        X.append(x); print(f"[{k}] dit {time.time()-t1:.1f}s", flush=True)
    del dit; gc.collect()
    dec = S("dec")
    for k, (x, j) in enumerate(zip(X, jobs)):
        t2 = time.time()
        secs = float(j["seconds"])
        latlen = min(L, int(np.ceil(secs * 44100 / 2048)) + 2)
        a = dec.run(None, {"z": x[:, :, :latlen]})[0][0][:, : int(secs * 44100)]
        peak = float(np.abs(a).max()) or 1.0
        a16 = (a / peak * 0.89 * 32767).astype(np.int16)
        fn = j["path"]
        with wave.open(fn + ".part", "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100)
            w.writeframes(np.ascontiguousarray(a16.T).tobytes())
        os.replace(fn + ".part", fn)
        print(f"[{k}] dec {time.time()-t2:.1f}s peak {peak:.3f} -> {fn} :: {j['prompt']}", flush=True)
    del dec; gc.collect()


def main():
    t0 = time.time()
    if sys.argv[1] == "--jobs":
        jobs, out = json.load(open(sys.argv[2])), sys.argv[3]
        os.makedirs(out, exist_ok=True)
        groups = []
        for j in jobs:
            j["path"] = os.path.join(out, f"{j['name']}_s{j['seed']}.wav")
            if not groups or groups[-1][0] != j.get("group", "g"):
                groups.append((j.get("group", "g"), []))
            groups[-1][1].append(j)
        for g, js in groups:
            todo = [j for j in js if not os.path.exists(j["path"])]  # resumable
            print(f"=== group {g}: {len(todo)} takes {time.strftime('%H:%M:%S')}", flush=True)
            if todo:
                run(todo, t0)
            print(f"=== group {g} done {time.strftime('%H:%M:%S')} ({time.time()-t0:.0f}s)", flush=True)
    else:
        out, secs, seed = sys.argv[1], float(sys.argv[2]), int(sys.argv[3])
        os.makedirs(out, exist_ok=True)
        run([{"seconds": secs, "seed": seed + k, "prompt": p, "path": os.path.join(out, f"sao_{k}.wav")}
             for k, p in enumerate(sys.argv[4:])], t0)
    print(f"total {time.time()-t0:.1f}s", flush=True)


if __name__ == "__main__":
    main()
