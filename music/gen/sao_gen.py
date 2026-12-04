#!/usr/bin/env python3
"""Stable Audio Open Small, CPU, ONNX Runtime (no torch). Smoke test written by MUSIC EVALUATOR 11 (5 Dec 2026).
Weights: atauser001/stable-audio-open-small-onnx (fp32 export of stabilityai/stable-audio-open-small, unchanged weights),
Stability AI Community License (free < US$1M revenue; credit "Powered by Stability AI"). Analysis/test tool, not game code.
Usage: python3 -I gen.py OUTDIR SECONDS SEED "prompt 1" ["prompt 2" ...]
Pipeline + schedule as in the export repo README: 8-step ping-pong, CFG 1, t = sigmoid(8.2*lin - 2), t0 = 1."""
import sys, os, time, wave
import numpy as np
import onnxruntime as ort
from tokenizers import Tokenizer

M = "/work/pale-atlas-assets-src/sao_small_onnx"
out, secs, seed = sys.argv[1], float(sys.argv[2]), int(sys.argv[3])
prompts = sys.argv[4:]
os.makedirs(out, exist_ok=True)
so = ort.SessionOptions(); so.intra_op_num_threads = 3
so.enable_cpu_mem_arena = False  # one stage in RAM at a time: peak ~ dit (1.3 GB) instead of ~3.8 GB
def S(n): return ort.InferenceSession(f"{M}/{n}.onnx", so, providers=["CPUExecutionProvider"])
t0 = time.time()
tok = Tokenizer.from_file(f"{M}/tokenizer.json")
tok.enable_truncation(64); tok.enable_padding(length=64, pad_id=0)

L, STEPS = 256, 8
lin = np.linspace(1, 0, STEPS + 1)
tt = 1 / (1 + np.exp(-(8.2 * lin - 2.0)))
tt[lin <= 0] = 0.0; tt[0] = 1.0
latlen = min(L, int(np.ceil(secs * 44100 / 2048)) + 2)
import gc
cond = S("cond"); C = []
for k, p in enumerate(prompts):
    e = tok.encode(p)
    C.append(cond.run(None, {"input_ids": np.array([e.ids], np.int64), "attention_mask": np.array([e.attention_mask], np.int64),
                             "seconds_total": np.array([secs], np.float32)}))
del cond; gc.collect(); print(f"cond {time.time()-t0:.1f}s", flush=True)
dit = S("dit"); X = []
for k, (cross, glob) in enumerate(C):
    rng = np.random.default_rng(seed + k); t1 = time.time()
    x = rng.standard_normal((1, 64, L)).astype(np.float32)
    for i in range(STEPS):
        v = dit.run(None, {"x": x, "t": np.array([tt[i]], np.float32), "cross": cross, "global": glob})[0]
        den = x - tt[i] * v
        x = ((1 - tt[i + 1]) * den + tt[i + 1] * rng.standard_normal(x.shape)).astype(np.float32)
    X.append(x); print(f"[{k}] dit {time.time()-t1:.1f}s", flush=True)
del dit; gc.collect()
dec = S("dec")
for k, x in enumerate(X):
    t2 = time.time()
    a = dec.run(None, {"z": x[:, :, :latlen]})[0][0][:, : int(secs * 44100)]
    peak = float(np.abs(a).max()) or 1.0
    a16 = (a / peak * 0.89 * 32767).astype(np.int16)
    fn = os.path.join(out, f"sao_{k}.wav")
    with wave.open(fn, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100)
        w.writeframes(np.ascontiguousarray(a16.T).tobytes())
    print(f"[{k}] dec {time.time()-t2:.1f}s peak {peak:.3f} -> {fn} :: {prompts[k]}", flush=True)
print(f"total {time.time()-t0:.1f}s", flush=True)
