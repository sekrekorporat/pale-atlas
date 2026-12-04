#!/usr/bin/env python3
"""Generate one ACE-Step 1.5 take through the official free HF Space ACE-Music/Ace-Step-v1.5.

Usage: acestep_take.py <name> <seed> "<caption>" [--lyrics "[instrumental]"] [--batch N] [--out DIR]
Writes <out>/<name>_s<k>.<ext> (k = 1..batch) and <out>/<name>.json (prompt, seed, params, space revision, status).
Endpoint /generation_wrapper; its parameters are anonymous (param_N) in view_api(), mapping in docs/MUSIC.md.
Licence: ACE-Step 1.5 is MIT (github.com/ACE-Step/ACE-Step-1.5); outputs may be used commercially.
No torch, no local GPU: the Space runs on HF ZeroGPU. If it refuses for quota, an HF token is needed
(env HF_TOKEN, sent by William/Parvez with /secret HF_TOKEN <token>).
"""
import argparse, json, os, shutil, sys, time

SPACE = "ACE-Music/Ace-Step-v1.5"

ap = argparse.ArgumentParser()
ap.add_argument("name"); ap.add_argument("seed", type=int); ap.add_argument("caption")
ap.add_argument("--lyrics", default="[instrumental]")
ap.add_argument("--duration", type=float, default=120)
ap.add_argument("--bpm", type=float, default=72)
ap.add_argument("--key", default="D minor")
ap.add_argument("--model", default="acestep-v15-xl-turbo")
ap.add_argument("--fmt", default="flac")
ap.add_argument("--batch", type=int, default=4, help="takes per call (1-8); every returned sample is saved as <name>_s<k>")
ap.add_argument("--out", default="/work/pale-atlas-assets-src/music/gen/iter09")
a = ap.parse_args()
a.batch = max(1, min(8, a.batch))

from gradio_client import Client
os.makedirs(a.out, exist_ok=True)
kw = {}
if os.environ.get("HF_TOKEN"):
    kw["token"] = os.environ["HF_TOKEN"]
c = Client(SPACE, verbose=False, **kw)

params = dict(
    selected_model=a.model, generation_mode="custom", simple_query_input="", simple_vocal_language="unknown",
    param_4=a.caption,          # caption / style prompt
    param_5=a.lyrics,           # lyrics ("[instrumental]" = no vocals)
    param_6=a.bpm,              # bpm
    param_7=a.key,              # key/scale
    param_8="",                 # time signature ('' = auto)
    param_9="unknown",          # vocal language
    param_10=8, param_11=7.0,   # inference steps, guidance scale
    param_12=False,             # random seed off
    param_13=str(a.seed),       # seed
    param_14=None,              # reference audio
    param_15=a.duration,        # duration s
    param_16=a.batch,           # batch size (--batch)
    param_17=None, param_18="", # source audio, audio codes
    param_19=0.0, param_20=-1, param_21="Fill the audio semantic mask based on the given conditions:",
    param_22=1.0, param_23="text2music", param_24=False, param_25=0.0, param_26=1.0, param_27=3.0,
    param_28="ode", param_29="", param_30=a.fmt,
    param_31=0.85, param_32=True, param_33=2.0, param_34=0, param_35=0.9, param_36="NO USER INPUT",
    param_37=True, param_38=True, param_39=True, param_41=False, param_42=True, param_43=False,
    param_44=False, param_45=0.5, param_46=8, param_47="keyboard", param_48=[], param_49=False,
)
rec = {"space": SPACE, "name": a.name, "seed": a.seed, "caption": a.caption, "lyrics": a.lyrics,
       "params": {k: v for k, v in params.items()}, "started": time.strftime("%Y-%m-%dT%H:%M:%S%z")}
try:
    info = c.view_api(return_format="dict", print_info=False)
    rec["space_revision"] = getattr(c, "space_id", SPACE) + "@" + str(getattr(c, "app_version", "") or "")
except Exception:
    pass
t0 = time.time()
try:
    res = c.predict(**params, api_name="/generation_wrapper")
except Exception as e:
    rec["error"] = repr(e)[:2000]; rec["secs"] = round(time.time() - t0, 1)
    json.dump(rec, open(os.path.join(a.out, a.name + ".json"), "w"), indent=1, default=str)
    print("ERROR", rec["error"][:500]); sys.exit(2)
rec["secs"] = round(time.time() - t0, 1)
rec["generation_details"] = res[9]; rec["status"] = res[10]; rec["seed_returned"] = res[11]
seeds = [x.strip() for x in str(res[11] or "").replace(";", ",").split(",") if x.strip()]
rec["samples"] = []
for k in range(8):
    audio = res[k]
    if not audio:
        continue
    if isinstance(audio, dict):
        audio = audio.get("path") or audio.get("value")
    ext = os.path.splitext(str(audio))[1] or "." + a.fmt
    dst = os.path.join(a.out, f"{a.name}_s{k+1}{ext}")
    shutil.copy(audio, dst)
    rec["samples"].append({"k": k + 1, "file": dst, "seed": seeds[k] if k < len(seeds) else None,
                           "quality_score": res[12 + k] if len(res) > 12 + k else None})
if not rec["samples"]:
    rec["error"] = "no audio returned"
    json.dump(rec, open(os.path.join(a.out, a.name + ".json"), "w"), indent=1, default=str)
    print("ERROR no audio", res[10]); sys.exit(3)
json.dump(rec, open(os.path.join(a.out, a.name + ".json"), "w"), indent=1, default=str)
print("OK", len(rec["samples"]), "samples", rec["secs"], "s")
